import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import * as fs from "fs";
import * as path from "path";

if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

const API_KEY = defineSecret("IYZICO_API_KEY");
const SECRET_KEY = defineSecret("IYZICO_SECRET_KEY");

let cachedSehirler: any[] | null = null;
let cachedIlceler: any[] | null = null;

function loadSehirler(): any[] {
  if (cachedSehirler) return cachedSehirler;
  const p = path.join(__dirname, "data", "sehirler.json");
  const raw = fs.readFileSync(p, "utf8");
  cachedSehirler = JSON.parse(raw);
  return cachedSehirler!;
}
function loadIlceler(): any[] {
  if (cachedIlceler) return cachedIlceler;
  const p = path.join(__dirname, "data", "ilceler.json");
  const raw = fs.readFileSync(p, "utf8");
  cachedIlceler = JSON.parse(raw);
  return cachedIlceler!;
}
function getSehirIsim(sehir_id: any): string {
  if (!sehir_id) return "Istanbul";
  try {
    const sehirler = loadSehirler();
    const s = sehirler.find((x) => x.sehir_id.toString().trim() === sehir_id.toString().trim());
    return s ? s.sehir_adi : "Istanbul";
  } catch { return "Istanbul"; }
}
function getIlceIsim(ilce_id: any): string {
  if (!ilce_id) return "";
  try {
    const ilceler = loadIlceler();
    const i = ilceler.find((x) => x.ilce_id.toString().trim() === ilce_id.toString().trim());
    return i ? i.ilce_adi : "";
  } catch { return ""; }
}
function formatPhone(phone: string): string {
  if (!phone) return "+905000000000";
  let p = phone.replace(/\D/g, "");
  if (p.startsWith("0")) p = p.substring(1);
  if (!p.startsWith("90")) p = "90" + p;
  if (p.length < 12) return "+905000000000";
  return `+${p}`;
}

export const checkout = onCall(
  { region: "europe-west3", secrets: [API_KEY, SECRET_KEY], enforceAppCheck: false },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Giris gerekli");
    const uid = request.auth.uid;
    const { amount, platform, tip, urunler, yasalOnayId } = request.data as {
      amount: number; platform?: string; tip?: string; yasalOnayId?: string;
      urunler?: Array<{ id: string; ad: string; fiyat: number; adet?: number; kategori?: string; cozumOrtagi?: string; komisyon?: number }>;
    };
    if (typeof amount !== "number" || amount < 10) throw new HttpsError("invalid-argument", "Gecersiz tutar");

    const isSiparis = tip === "siparis";
    // YENI: sipariste yasal onay zorunlu
    if (isSiparis && !yasalOnayId) throw new HttpsError("invalid-argument", "Yasal onay eksik");
    let basketItems: any[] = [];
    if (isSiparis) {
      if (!Array.isArray(urunler) || urunler.length === 0) throw new HttpsError("invalid-argument", "Sepet bos");
      let toplam = 0;
      for (const u of urunler) {
        const adet = Math.max(1, Math.floor(Number(u.adet || 1)));
        const fiyat = Number(u.fiyat);
        if (!u.id || !u.ad || !(fiyat > 0)) throw new HttpsError("invalid-argument", "Gecersiz urun");
        toplam += fiyat * adet;
        basketItems.push({
          id: String(u.id).substring(0, 50),
          name: `${String(u.ad).substring(0, 80)} x${adet}`,
          category1: String(u.kategori || "HUG Market").substring(0, 50),
          itemType: "PHYSICAL",
          price: (fiyat * adet).toFixed(2),
        });
      }
      if (Math.abs(toplam - amount) > 0.01) throw new HttpsError("invalid-argument", "Tutar sepetle uyusmuyor");
    }

    const apiKey = API_KEY.value()?.trim();
    const secretKey = SECRET_KEY.value()?.trim();
    if (!apiKey || !secretKey) throw new HttpsError("failed-precondition", "API anahtari yok");

    let userSnap = await db.collection("users").doc(uid).get();
    let userData: any;
    let userCollection = "users";
    if (userSnap.exists) {
      userData = userSnap.data()!;
    } else {
      const proSnap = await db.collection("users_pro").doc(uid).get();
      if (!proSnap.exists) throw new HttpsError("not-found", "Kullanici bulunamadi");
      userData = proSnap.data()!;
      userCollection = "users_pro";
    }

    // YENI: onay dokumani bu kullaniciya mi ait
    if (isSiparis) {
      const onaySnap = await db.collection(userCollection).doc(uid).collection("yasal_onaylar").doc(yasalOnayId!).get();
      if (!onaySnap.exists) throw new HttpsError("failed-precondition", "Yasal onay bulunamadi");
    }

    const firstName = (userData.firstName || userData.adSoyad?.split(" ")[0] || userData.yetkiliAdSoyad?.split(" ")[0] || userData.name?.split(" ")[0] || "Usta").substring(0, 50);
    const lastName = (userData.lastName || userData.adSoyad?.split(" ").slice(1).join(" ") || userData.yetkiliAdSoyad?.split(" ").slice(1).join(" ") || userData.name?.split(" ").slice(1).join(" ") || "Kullanici").substring(0, 50);
    const email = userData.email || request.auth.token.email || `user_${uid}@example.com`;
    const phone = formatPhone(userData.phone || userData.gsm || userData.telefon || "");
    let adresRaw = (userData.faturaAdresi || userData.adres || userData.address || "").trim();
    if (!adresRaw) adresRaw = "Manisa Salihli Merkez Mah. Ataturk Cad. No:1";
    const adres = adresRaw.substring(0, 200);
    const identityNumberRaw = (userData.vergiNo || userData.tcVergiNo || userData.mernisNo || userData.tcKimlikNo || userData.tcNo || userData.tc || userData.vkn || userData.vergiKimlikNo || "").toString().trim();
    const cleanId = identityNumberRaw.replace(/\D/g, "");
    const city = getSehirIsim(userData.sehir_id);
    const district = getIlceIsim(userData.ilce_id);
    if (!/^\d{10,11}$/.test(cleanId)) throw new HttpsError("failed-precondition", `Gecerli TCKN/VKN bulunamadi (Gelen: ${identityNumberRaw})`);

    let realIp = (request.rawRequest as any)?.headers?.["x-forwarded-for"]?.toString().split(",")[0]?.trim() || (request.rawRequest as any)?.ip || "85.34.78.112";
    if (!realIp || realIp.includes(":") || realIp.length < 7 || realIp === "::1") realIp = "85.34.78.112";

    const IyzipayModule: any = await import("iyzipay");
    const Iyzipay = IyzipayModule.default || IyzipayModule;
    const iyzipay = new Iyzipay({ apiKey, secretKey, uri: "https://api.iyzipay.com" });

    const conversationId = `${uid.substring(0, 8)}_${Date.now()}`.substring(0, 30);
    const basketId = isSiparis ? `SIPARIS_${uid.substring(0, 5)}_${Date.now()}` : `WALLET_${uid.substring(0, 5)}_${Date.now()}`;
    const priceStr = amount.toFixed(2);
    const incomingPlatform = (platform || "mobile").toString();
    const callbackUrl = `https://europe-west3-device-streaming-6f29b03c.cloudfunctions.net/callback?platform=${incomingPlatform}`;
    const createdAt = userData.createdAt?.toDate ? userData.createdAt.toDate() : new Date("2023-01-01");
    const formatDate = (d: Date) => d.toISOString().slice(0, 19).replace("T", " ");

    if (!isSiparis) {
      basketItems = [{ id: "WALLET_TOPUP", name: "Cuzdan Bakiye Yukleme", category1: "Cuzdan", itemType: Iyzipay.BASKET_ITEM_TYPE.VIRTUAL, price: priceStr }];
    } else {
      basketItems = basketItems.map((b) => ({ ...b, itemType: Iyzipay.BASKET_ITEM_TYPE.PHYSICAL }));
    }

    const requestData = {
      locale: Iyzipay.LOCALE.TR,
      conversationId,
      price: priceStr,
      paidPrice: priceStr,
      currency: Iyzipay.CURRENCY.TRY,
      basketId,
      paymentGroup: Iyzipay.PAYMENT_GROUP.PRODUCT,
      callbackUrl,
      enabledInstallments: [1],
      buyer: {
        id: uid.substring(0, 30),
        name: firstName,
        surname: lastName,
        gsmNumber: phone,
        email: email,
        identityNumber: cleanId,
        lastLoginDate: formatDate(new Date()),
        registrationDate: formatDate(createdAt),
        registrationAddress: adres,
        ip: realIp,
        city: city,
        country: "Turkey",
        zipCode: "34000",
      },
      shippingAddress: {
        contactName: `${firstName} ${lastName}`.substring(0, 100),
        city: city,
        country: "Turkey",
        address: adres,
        zipCode: "34000",
      },
      billingAddress: {
        contactName: `${firstName} ${lastName}`.substring(0, 100),
        city: city,
        country: "Turkey",
        address: adres,
        zipCode: "34000",
      },
      basketItems,
    };

    return new Promise((resolve, reject) => {
      iyzipay.checkoutFormInitialize.create(requestData, async (err: any, result: any) => {
        if (err) return reject(new HttpsError("internal", `Iyzico SDK: ${err}`));
        if (result.status !== "success") return reject(new HttpsError("internal", `Iyzico: ${result.errorMessage} (${result.errorCode})`));

        await db.collection("pending_payments").doc(result.token).set({
          uid, amount, conversationId, basketId, city, district, realIp,
          platform: incomingPlatform, status: "initialized",
          tip: isSiparis ? "siparis" : "bakiye",
          ...(isSiparis ? {
            urunler,
            yasalOnayId,
            alici: { adSoyad: `${firstName} ${lastName}`, email, phone, adres, city, district, userCollection },
          } : {}),
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        resolve({
          token: result.token,
          checkoutFormContent: result.checkoutFormContent,
          paymentPageUrl: result.paymentPageUrl,
          conversationId,
          basketId,
          orderId: conversationId,
        });
      });
    });
  }
);

export { callback } from "./callback";