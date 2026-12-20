import { onRequest } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import { defineSecret } from "firebase-functions/params";

if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

const API_KEY = defineSecret("IYZICO_API_KEY");
const SECRET_KEY = defineSecret("IYZICO_SECRET_KEY");

export const callback = onRequest(
  { region: "europe-west3", secrets: [API_KEY, SECRET_KEY], timeoutSeconds: 60 },
  async (req, res) => {
    try {
      const token = (req.body?.token || req.query?.token || "") as string;
      const platformFromQuery = (req.query?.platform as string) || "";
      console.log("CALLBACK GELDI TOKEN:", token, "PLATFORM_Q:", platformFromQuery);

      if (!token) {
        const failUrl = platformFromQuery === "web"
          ? "https://hemenustamgelsin.com/odeme-basarisiz?reason=no_token"
          : "hemenustam://payment-fail?reason=no_token";
        res.redirect(302, failUrl);
        return;
      }

      const pendingSnap = await db.collection("pending_payments").doc(token).get();
      if (!pendingSnap.exists) {
        console.error("PENDING BULUNAMADI:", token);
        const failUrl = platformFromQuery === "web"
          ? "https://hemenustamgelsin.com/odeme-basarisiz?reason=no_pending"
          : "hemenustam://payment-fail?reason=no_pending";
        res.redirect(302, failUrl);
        return;
      }

      const pendingData = pendingSnap.data()!;
      const uid = pendingData.uid as string;
      const platform = (pendingData.platform as string) || platformFromQuery || "mobile";
      const isSiparis = pendingData.tip === "siparis";
      const yasalOnayId = (pendingData.yasalOnayId || "") as string;
      const onayKoleksiyon = (pendingData.alici?.userCollection || "users") as string;

      if (!uid) {
        const failUrl = platform === "web"
          ? "https://hemenustamgelsin.com/odeme-basarisiz?reason=no_uid"
          : "hemenustam://payment-fail?reason=no_uid";
        res.redirect(302, failUrl);
        return;
      }

      const apiKey = API_KEY.value()?.trim() || "";
      const secretKey = SECRET_KEY.value()?.trim() || "";
      if (!apiKey || !secretKey) throw new Error("API Key missing");

      const IyzipayModule: any = await import("iyzipay");
      const Iyzipay = IyzipayModule.default || IyzipayModule;

      const iyzipay = new Iyzipay({
        apiKey,
        secretKey,
        uri: "https://api.iyzipay.com",
      });

      const requestData = {
        locale: Iyzipay.LOCALE.TR,
        conversationId: pendingData.conversationId || `cb_${Date.now()}`,
        token: token,
      };

      iyzipay.checkoutForm.retrieve(requestData, async (err: any, result: any) => {
        console.log("IYZICO DETAIL SDK:", JSON.stringify(result));

        if (err || result.status !== "success" || result.paymentStatus !== "SUCCESS") {
          console.error("IYZICO BASARISIZ:", result?.errorMessage, result?.errorCode, err);
          await db.collection("pending_payments").doc(token).update({
            status: "failed",
            error: result?.errorMessage || err,
            errorCode: result?.errorCode,
            fullResult: result,
            failedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          // YENI: onay kaydini basarisiz diye isaretle
          if (isSiparis && yasalOnayId) {
            try {
              await db.collection(onayKoleksiyon).doc(uid).collection("yasal_onaylar").doc(yasalOnayId).set({
                durum: "odeme_basarisiz",
                odemeBasarisizTarihi: admin.firestore.FieldValue.serverTimestamp(),
              }, { merge: true });
            } catch (e) { console.error("ONAY GUNCELLEME HATA:", e); }
          }
          const failUrl = platform === "web"
            ? `https://hemenustamgelsin.com/odeme-basarisiz?reason=${result?.errorCode || "fail"}`
            : `hemenustam://payment-fail?reason=${result?.errorCode || "fail"}`;
          res.redirect(302, failUrl);
          return;
        }

        const paidPrice = parseFloat(result.paidPrice || pendingData.amount?.toString() || "0");
        const paymentId = result.paymentId?.toString();

        if (!paymentId) {
          const failUrl = platform === "web"
            ? "https://hemenustamgelsin.com/odeme-basarisiz?reason=missing_paymentId"
            : "hemenustam://payment-fail?reason=missing_paymentId";
          res.redirect(302, failUrl);
          return;
        }

        if (Math.abs(paidPrice - Number(pendingData.amount || 0)) > 0.01) {
          console.error("TUTAR UYUSMUYOR:", paidPrice, pendingData.amount);
          await db.collection("pending_payments").doc(token).update({
            status: "amount_mismatch", paidPrice, paymentId,
            failedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          const failUrl = platform === "web"
            ? "https://hemenustamgelsin.com/odeme-basarisiz?reason=amount_mismatch"
            : "hemenustam://payment-fail?reason=amount_mismatch";
          res.redirect(302, failUrl);
          return;
        }

        const paymentRef = db.collection("payments").doc(paymentId);
        const walletRef = db.collection("wallets").doc(uid);
        const existing = await paymentRef.get();

        if (!existing.exists) {
          await db.runTransaction(async (t) => {
            if (isSiparis) {
              const kirilimMap: Record<string, any> = {};
              (pendingData.urunler || []).forEach((u: any) => {
                const firma = (u.cozumOrtagi || "HUG Market").toString().trim() || "HUG Market";
                const adet = Number(u.adet || 1);
                const tutar = Number(u.fiyat || 0) * adet;
                const komisyon = Number(u.komisyon || 0) * adet;
                if (!kirilimMap[firma]) {
                  kirilimMap[firma] = { firma, tutar: 0, komisyon: 0, firmayaYatacak: 0, urunler: [] };
                }
                kirilimMap[firma].tutar += tutar;
                kirilimMap[firma].komisyon += komisyon;
                kirilimMap[firma].firmayaYatacak += tutar - komisyon;
                kirilimMap[firma].urunler.push({
                  ad: u.ad || "Ürün",
                  adet,
                  fiyat: Number(u.fiyat || 0),
                  komisyon: Number(u.komisyon || 0),
                });
              });
              const firmaKirilim = Object.values(kirilimMap);
              const toplamKomisyon = firmaKirilim.reduce((s: number, f: any) => s + f.komisyon, 0);
              const kirilimMetni = firmaKirilim.map((f: any) =>
                `${f.firma}: ${f.tutar} TL - Komisyonumuz: ${f.komisyon} TL - Firmaya yatacak: ${f.firmayaYatacak} TL (${f.urunler.map((u: any) => `${u.ad} x${u.adet}`).join(", ")})`
              ).join("\n");
              const adminMesaj = `${pendingData.alici?.adSoyad || uid} - ${paidPrice} TL\n${kirilimMetni}`;

              const siparisRef = db.collection("hug_market_siparisler").doc(paymentId);
              t.set(siparisRef, {
                userId: uid,
                uid,
                tip: "siparis",
                durum: "hazirlaniyor",
                odemeDurumu: "odendi",
                toplam: paidPrice,
                amount: paidPrice,
                urunler: pendingData.urunler || [],
                firmaKirilim,
                toplamKomisyon,
                firmaOdemeDurumu: "bekliyor",
                yasalOnayId,
                alici: pendingData.alici || {},
                teslimatKonumu: [pendingData.alici?.district, pendingData.alici?.city].filter(Boolean).join(" / "),
                paymentId,
                token,
                conversationId: result.conversationId,
                basketId: result.basketId,
                platform,
                olusturmaTarihi: admin.firestore.FieldValue.serverTimestamp(),
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
              });
              (pendingData.urunler || []).forEach((u: any, i: number) => {
                t.set(siparisRef.collection("urunler").doc(`urun_${i}`), {
                  urunId: u.id || "",
                  urunAdi: u.ad || "Ürün",
                  fiyat: u.fiyat || 0,
                  komisyon: u.komisyon || 0,
                  adet: u.adet || 1,
                  kategori: u.kategori || "",
                  sponsor: u.cozumOrtagi || "",
                });
              });
              // YENI: onay kaydina siparis bagini vur
              if (yasalOnayId) {
                t.set(db.collection(onayKoleksiyon).doc(uid).collection("yasal_onaylar").doc(yasalOnayId), {
                  durum: "odendi",
                  siparisId: paymentId,
                  paymentId,
                  odemeTarihi: admin.firestore.FieldValue.serverTimestamp(),
                }, { merge: true });
              }
              t.set(db.collection("admin_messages").doc(`siparis_${paymentId}`), {
                type: "siparis",
                tip: "siparis",
                title: "Yeni Siparis",
                baslik: "Yeni Siparis",
                msg: adminMesaj,
                message: adminMesaj,
                uid,
                alici: pendingData.alici || {},
                urunler: pendingData.urunler || [],
                firmaKirilim,
                toplamKomisyon,
                yasalOnayId,
                amount: paidPrice,
                paymentId,
                siparisId: paymentId,
                read: false,
                okundu: false,
                status: "yeni",
                isNotificationNeeded: true,
                time: admin.firestore.FieldValue.serverTimestamp(),
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
              });
            } else {
              const walletDoc = await t.get(walletRef);
              if (!walletDoc.exists) {
                t.set(walletRef, {
                  balance: paidPrice,
                  createdAt: admin.firestore.FieldValue.serverTimestamp(),
                  lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
                });
              } else {
                t.set(walletRef, {
                  balance: admin.firestore.FieldValue.increment(paidPrice),
                  lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
                }, { merge: true });
              }

              t.set(walletRef.collection("transactions").doc(paymentId), {
                type: "topup",
                amount: paidPrice,
                paymentId,
                token,
                provider: "iyzico",
                status: "SUCCESS",
                platform,
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
              });
            }

            t.set(paymentRef, {
              uid,
              tip: isSiparis ? "siparis" : "bakiye",
              amount: paidPrice,
              price: result.price,
              paidPrice: result.paidPrice,
              currency: result.currency || "TRY",
              paymentId,
              token,
              conversationId: result.conversationId,
              basketId: result.basketId,
              platform,
              status: "SUCCESS",
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            t.update(db.collection("pending_payments").doc(token), {
              status: "completed",
              paidPrice,
              paymentId,
              completedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          });
        }

        try {
          const paketTipi = (pendingData as any).paketTipi as string | undefined;
          if (paketTipi && !isSiparis) {
            let ayEkle = 1;
            if (paketTipi === "MONTHLY") ayEkle = 1;
            if (paketTipi === "THREE_MONTH") ayEkle = 3;
            if (paketTipi === "SIX_MONTH") ayEkle = 6;
            if (paketTipi === "YEARLY") ayEkle = 12;

            const simdi = new Date();
            const proSnap = await db.collection("users_pro").doc(uid).get();
            let baslangicTarihi = simdi;
            if (proSnap.exists) {
              const proData = proSnap.data() as any;
              const mevcutBitis = proData.subscriptionExpiry?.toDate?.() as Date | undefined;
              if (mevcutBitis && mevcutBitis > simdi) {
                baslangicTarihi = mevcutBitis;
              }
            }
            const bitisTarihi = new Date(baslangicTarihi);
            bitisTarihi.setMonth(bitisTarihi.getMonth() + ayEkle);

            await db.collection("users_pro").doc(uid).set({
              isActive: true,
              subscriptionType: paketTipi,
              subscriptionExpiry: admin.firestore.Timestamp.fromDate(bitisTarihi),
              lastPaymentId: paymentId,
              lastPaymentAmount: paidPrice,
              lastPaymentDate: admin.firestore.FieldValue.serverTimestamp(),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            }, { merge: true });

            console.log(`HUG PRO ABONELIK AKTIF: uid=${uid} paket=${paketTipi} bitis=${bitisTarihi.toISOString()}`);
          }
        } catch (e: any) {
          console.error("HUG PRO ABONELIK GUNCELLEME HATASI:", e?.message, e?.stack);
        }

        if (platform === "web") {
          res.redirect(302, `https://hemenustamgelsin.com/odeme-basarili?amount=${paidPrice}&paymentId=${paymentId}`);
        } else {
          res.redirect(302, `hemenustam://payment-success?amount=${paidPrice}&paymentId=${paymentId}`);
        }
      });
    } catch (e: any) {
      console.error("CALLBACK HATA:", e?.message, e?.stack);
      const platformFallback = (req.query?.platform as string) || "mobile";
      const failUrl = platformFallback === "web"
        ? "https://hemenustamgelsin.com/odeme-basarisiz?reason=exception"
        : "hemenustam://payment-fail?reason=exception";
      res.redirect(302, failUrl);
    }
  }
);