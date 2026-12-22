// lib/features/hug_market/odeme_bilgi_dogrulama.dart - V5 IL/ILCE + VKN - TAM
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

const String _yasalVersiyon = 'v3';

bool _tcGecerli(String tc) {
  if (!RegExp(r'^[1-9]\d{10}$').hasMatch(tc)) return false;
  final d = tc.split('').map(int.parse).toList();
  final tek = d[0] + d[2] + d[4] + d[6] + d[8];
  final cift = d[1] + d[3] + d[5] + d[7];
  if (((tek * 7) - cift) % 10 != d[9]) return false;
  if (d.sublist(0, 10).reduce((a, b) => a + b) % 10 != d[10]) return false;
  return true;
}

// YENI: 11 hane TC, 10 hane VKN
bool _kimlikGecerli(String s) => _tcGecerli(s) || RegExp(r'^\d{10}$').hasMatch(s);

String _slugYap(String s) {
  var t = s.trim().toLowerCase();
  const harita = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};
  harita.forEach((k, v) => t = t.replaceAll(k, v));
  t = t.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  t = t.replaceAll(RegExp(r'^-+|-+$'), '');
  return t;
}

class _SaticiGrubu {
  final Map<String, dynamic> firma;
  final List<Map<String, dynamic>> urunler;
  final double araToplam;
  _SaticiGrubu(this.firma, this.urunler, this.araToplam);
}

String _saticiBlok(Map<String, dynamic> s) {
  String satir(String etiket, String anahtar) {
    final deger = (s[anahtar] ?? '').toString().trim();
    return deger.isEmpty ? '' : '$etiket: $deger\n';
  }
  final unvan = (s['unvan'] ?? s['firmaAdi'] ?? '').toString().trim();
  return 'SATICI: ${unvan.isEmpty ? '-' : unvan}\n'
      '${satir('Adres', 'adres')}'
      '${satir('Vergi Dairesi', 'vergiDairesi')}'
      '${satir('Vergi No', 'vergiNo')}'
      '${satir('Telefon', 'telefon')}'
      '${satir('E-posta', 'email')}';
}

String _urunSatirlari(_SaticiGrubu g) {
  return g.urunler.map((u) {
    final adet = (u['adet'] as num? ?? 1).toInt();
    final fiyat = (u['fiyat'] as num? ?? 0).toDouble();
    return '- ${u['ad']} x$adet = ₺${(fiyat * adet).toStringAsFixed(2)}';
  }).join('\n');
}

String _saticilarBlok(List<_SaticiGrubu> gruplar) {
  final bolumler = gruplar.map((g) {
    return '${_saticiBlok(g.firma)}Ürünler:\n${_urunSatirlari(g)}\nAra Toplam: ₺${g.araToplam.toStringAsFixed(2)}';
  }).join('\n\n');
  return '$bolumler\n\n'
      'ARACI PLATFORM: Hemen Ustam Gelsin / HUG Market (tahsilata aracılık eder, satıcı değildir)';
}

String _onBilgilendirmeMetni(double toplam, List<_SaticiGrubu> gruplar) {
  return '${_saticilarBlok(gruplar)}\n\n'
      'ÜRÜN VE BEDEL: Sepetinizdeki ürünlerin toplam bedeli ₺${toplam.toStringAsFixed(2)} olup KDV dahildir. Teslimat bedeli ayrıca belirtilmedikçe satıcıya aittir.\n\n'
      'TESLİMAT: Ürünler, her biri kendi satıcı firması tarafından, sipariş onayından itibaren en geç 30 gün içinde, belirtilen teslimat adresine kargo ile gönderilir. Tahmini teslim süresi ürün sayfasında gösterilir. Fatura, her satıcı firma tarafından kendi ürünleri için düzenlenir.\n\n'
      'CAYMA HAKKI: Tüketici, ürünü teslim aldığı tarihten itibaren 14 gün içinde hiçbir gerekçe göstermeksizin ve cezai şart ödemeksizin cayma hakkına sahiptir. Cayma bildirimi uygulama üzerinden veya ürünün satıcısının iletişim kanallarından yapılabilir. Cayma halinde ürün, kullanılmamış ve yeniden satılabilir durumda satıcısına iade edilir; bedel, iade ürünün satıcıya ulaşmasından itibaren 14 gün içinde ödeme yapılan karta iade edilir.\n\n'
      'CAYMA HAKKI İSTİSNALARI: Tüketicinin istekleri doğrultusunda özel olarak üretilen, çabuk bozulabilen, ambalajı açılmış hijyen ürünleri ve mevzuatta sayılan diğer istisna ürünlerde cayma hakkı kullanılamaz.\n\n'
      'ŞİKAYET: Uyuşmazlıklarda Tüketici Hakem Heyetleri ve Tüketici Mahkemeleri yetkilidir.';
}

String _mesafeliSatisMetni(double toplam, List<_SaticiGrubu> gruplar) {
  return 'MADDE 1 - TARAFLAR\n${_saticilarBlok(gruplar)}\nAlıcı: Siparişi veren kullanıcı.\n\n'
      'MADDE 2 - KONU\nİşbu sözleşme, alıcının Hemen Ustam Gelsin / HUG Market platformu üzerinden sipariş verdiği ürünlerin, yukarıda belirtilen satıcılar tarafından satışı ve teslimine ilişkin tarafların hak ve yükümlülüklerini düzenler. Her satıcı yalnızca kendi ürünlerinden sorumludur. Platform, tahsilata aracılık eden aracı hizmet sağlayıcıdır.\n\n'
      'MADDE 3 - ÜRÜN VE BEDEL\nSipariş toplamı ₺${toplam.toStringAsFixed(2)} olup KDV dahildir. Ödeme tek seferde, İyzico güvenli ödeme altyapısı ile kredi/banka kartından tahsil edilir. Fatura, her satıcı firma tarafından kendi ürünleri için düzenlenir.\n\n'
      'MADDE 4 - TESLİMAT\nÜrünler, her biri kendi satıcı firması tarafından, alıcının belirttiği adrese en geç 30 gün içinde teslim edilir. Alıcı, teslim sırasında ürünü kontrol etmekle yükümlüdür; hasarlı ürün için kargo görevlisine tutanak tutturulur.\n\n'
      'MADDE 5 - CAYMA HAKKI\nAlıcı, teslimden itibaren 14 gün içinde, ürünün satıcısına karşı cayma hakkını kullanabilir. Detaylar Ön Bilgilendirme Formu\'nda yer alır.\n\n'
      'MADDE 6 - GENEL\nAlıcı, siparişi onaylayarak işbu sözleşmenin tüm koşullarını kabul etmiş sayılır. Uyuşmazlıklarda Tüketici Hakem Heyetleri ve Tüketici Mahkemeleri yetkilidir.';
}

void _yasalMetinGoster(BuildContext context, String baslik, String metin) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(baslik, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15)),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(child: Text(metin, style: GoogleFonts.poppins(fontSize: 12, height: 1.5))),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE67E22), foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          onPressed: () => Navigator.pop(context),
          child: Text('Okudum', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.white)),
        ),
      ],
    ),
  );
}

/// Onaylanirsa yasal_onaylar dokuman id'sini doner, vazgecilirse null.
Future<String?> odemeBilgiDogrulaAc(
    BuildContext context, {
      required double toplam,
      required List<Map<String, dynamic>> urunler,
    }) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return null;
  final firestore = FirebaseFirestore.instance;

  // YENI: il/ilce listeleri, musteri register'daki ayni dosyalar
  List<dynamic> sehirler = [];
  List<dynamic> tumIlceler = [];
  try {
    sehirler = jsonDecode(await rootBundle.loadString('assets/data/sehirler.json'));
    tumIlceler = jsonDecode(await rootBundle.loadString('assets/data/ilceler.json'));
  } catch (_) {}

  final grupluUrunler = <String, List<Map<String, dynamic>>>{};
  for (final u in urunler) {
    final ad = (u['cozumOrtagi'] ?? '').toString().trim();
    final anahtar = ad.isEmpty ? 'HUG Market' : ad;
    grupluUrunler.putIfAbsent(anahtar, () => []).add(u);
  }

  final gruplar = <_SaticiGrubu>[];
  for (final entry in grupluUrunler.entries) {
    Map<String, dynamic> firma = {};
    final doc = await firestore.collection('hug_market_cozum_ortaklari').doc(_slugYap(entry.key)).get();
    if (doc.exists) {
      firma = doc.data() ?? {};
    } else {
      final q = await firestore.collection('hug_market_cozum_ortaklari').where('firmaAdi', isEqualTo: entry.key).limit(1).get();
      if (q.docs.isNotEmpty) firma = q.docs.first.data();
    }
    if (firma.isEmpty) firma = {'firmaAdi': entry.key, 'unvan': entry.key};
    double ara = 0;
    for (final u in entry.value) {
      ara += ((u['fiyat'] as num? ?? 0).toDouble()) * ((u['adet'] as num? ?? 1).toInt());
    }
    gruplar.add(_SaticiGrubu(firma, entry.value, ara));
  }

  String koleksiyon = 'users';
  var snap = await firestore.collection('users').doc(user.uid).get();
  if (!snap.exists) {
    snap = await firestore.collection('users_pro').doc(user.uid).get();
    koleksiyon = 'users_pro';
  }
  final u = snap.data() ?? <String, dynamic>{};

  String adSoyadBaslangic = (u['adSoyad'] ?? u['yetkiliAdSoyad'] ?? u['name'] ?? '').toString().trim();
  if (adSoyadBaslangic.isEmpty) {
    adSoyadBaslangic = '${u['firstName'] ?? ''} ${u['lastName'] ?? ''}'.trim();
  }
  final adCtrl = TextEditingController(text: adSoyadBaslangic);
  final telCtrl = TextEditingController(text: (u['phone'] ?? u['gsm'] ?? u['telefon'] ?? '').toString());
  final adresCtrl = TextEditingController(text: (u['faturaAdresi'] ?? u['adres'] ?? u['address'] ?? '').toString());
  final tcCtrl = TextEditingController(text: (u['tcKimlikNo'] ?? u['tcNo'] ?? u['tc'] ?? u['vergiNo'] ?? u['vkn'] ?? '').toString());

  // YENI: kayitli il/ilce, listede yoksa bos
  String? seciliSehirId = u['sehir_id']?.toString();
  if (!sehirler.any((s) => s['sehir_id'].toString() == seciliSehirId)) seciliSehirId = null;
  String? seciliIlceId = u['ilce_id']?.toString();
  List<dynamic> filtreliIlceler = seciliSehirId == null
      ? []
      : tumIlceler.where((i) => i['sehir_id'].toString() == seciliSehirId).toList();
  if (!filtreliIlceler.any((i) => i['ilce_id'].toString() == seciliIlceId)) seciliIlceId = null;

  bool mesafeliOnay = false;
  bool onBilgiOnay = false;
  String? adHata, telHata, adresHata, tcHata, onayHata, sehirHata, ilceHata;
  bool kaydediliyor = false;

  if (!context.mounted) return null;
  final sonuc = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: true,
    enableDrag: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          InputDecoration dekor(String etiket, String? hata, IconData ikon) {
            return InputDecoration(
              labelText: etiket,
              errorText: hata,
              prefixIcon: Icon(ikon, size: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: hata != null ? Colors.red : Colors.grey.shade300, width: hata != null ? 2 : 1),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: hata != null ? Colors.red : const Color(0xFF0F172A), width: 2),
              ),
            );
          }

          Future<void> onaylaVeOde() async {
            final ad = adCtrl.text.trim();
            final tel = telCtrl.text.replaceAll(RegExp(r'\D'), '');
            final adres = adresCtrl.text.trim();
            final tc = tcCtrl.text.trim();

            setSheetState(() {
              adHata = ad.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).length < 2 ? 'Ad ve soyadını tam yaz' : null;
              telHata = !(tel.length == 10 || (tel.length == 11 && tel.startsWith('0')) || (tel.length == 12 && tel.startsWith('90'))) ? 'Geçerli bir cep telefonu yaz' : null;
              adresHata = adres.length < 15 ? 'Teslimat adresini açık şekilde yaz' : null;
              tcHata = !_kimlikGecerli(tc) ? 'Geçerli bir T.C. Kimlik No veya Vergi No yaz' : null;
              sehirHata = seciliSehirId == null ? 'İl seç' : null;
              ilceHata = seciliIlceId == null ? 'İlçe seç' : null;
              onayHata = (!mesafeliOnay || !onBilgiOnay) ? 'Devam etmek için iki onayı da işaretle' : null;
            });

            final eksikler = <String>[
              if (adHata != null) 'Ad Soyad',
              if (telHata != null) 'Telefon',
              if (sehirHata != null) 'İl',
              if (ilceHata != null) 'İlçe',
              if (adresHata != null) 'Adres',
              if (tcHata != null) 'T.C. Kimlik / Vergi No',
              if (onayHata != null) 'Yasal Onaylar',
            ];
            if (eksikler.isNotEmpty) {
              ScaffoldMessenger.of(sheetContext).showSnackBar(
                SnackBar(content: Text('Eksik / hatalı: ${eksikler.join(', ')}'), backgroundColor: Colors.red),
              );
              return;
            }

            final sehirAdi = sehirler.firstWhere((s) => s['sehir_id'].toString() == seciliSehirId, orElse: () => {})['sehir_adi']?.toString() ?? '';
            final ilceAdi = filtreliIlceler.firstWhere((i) => i['ilce_id'].toString() == seciliIlceId, orElse: () => {})['ilce_adi']?.toString() ?? '';
            final vknMi = tc.length == 10;

            setSheetState(() => kaydediliyor = true);
            String onayId;
            try {
              final parcalar = ad.split(RegExp(r'\s+'));
              final cihazZamani = DateTime.now();
              await firestore.collection(koleksiyon).doc(user.uid).set({
                'adSoyad': ad,
                'firstName': parcalar.first,
                'lastName': parcalar.skip(1).join(' '),
                'phone': telCtrl.text.trim(),
                'adres': adres,
                'faturaAdresi': adres,
                'sehir_id': seciliSehirId,
                'ilce_id': seciliIlceId,
                if (vknMi) 'vergiNo': tc else 'tcKimlikNo': tc,
                'mesafeliSatisOnay': {
                  'onaylandi': true,
                  'tarih': FieldValue.serverTimestamp(),
                  'cihazTarihi': cihazZamani.toIso8601String(),
                  'versiyon': _yasalVersiyon,
                },
                'onBilgilendirmeOnay': {
                  'onaylandi': true,
                  'tarih': FieldValue.serverTimestamp(),
                  'cihazTarihi': cihazZamani.toIso8601String(),
                  'versiyon': _yasalVersiyon,
                },
                'bilgiGuncellemeTarihi': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
              final onayRef = await firestore.collection(koleksiyon).doc(user.uid).collection('yasal_onaylar').add({
                'tip': 'hug_market_siparis',
                'durum': 'odeme_bekliyor',
                'koleksiyon': koleksiyon,
                'uid': user.uid,
                'adSoyad': ad,
                'telefon': telCtrl.text.trim(),
                'adres': adres,
                'sehir': sehirAdi,
                'ilce': ilceAdi,
                'sehir_id': seciliSehirId,
                'ilce_id': seciliIlceId,
                'kimlikTipi': vknMi ? 'vkn' : 'tc',
                'saticilar': gruplar.map((g) => {
                  'firmaAdi': (g.firma['firmaAdi'] ?? '').toString(),
                  'unvan': (g.firma['unvan'] ?? '').toString(),
                  'adres': (g.firma['adres'] ?? '').toString(),
                  'vergiDairesi': (g.firma['vergiDairesi'] ?? '').toString(),
                  'vergiNo': (g.firma['vergiNo'] ?? '').toString(),
                  'telefon': (g.firma['telefon'] ?? '').toString(),
                  'email': (g.firma['email'] ?? '').toString(),
                  'araToplam': g.araToplam,
                  'urunler': g.urunler,
                }).toList(),
                'mesafeliSatisSozlesmesi': true,
                'onBilgilendirmeFormu': true,
                'mesafeliSatisMetni': _mesafeliSatisMetni(toplam, gruplar),
                'onBilgilendirmeMetni': _onBilgilendirmeMetni(toplam, gruplar),
                'versiyon': _yasalVersiyon,
                'tutar': toplam,
                'urunler': urunler,
                'onayTarihi': FieldValue.serverTimestamp(),
                'cihazOnayTarihi': cihazZamani.toIso8601String(),
              });
              onayId = onayRef.id;
            } catch (e) {
              setSheetState(() => kaydediliyor = false);
              if (sheetContext.mounted) {
                ScaffoldMessenger.of(sheetContext).showSnackBar(
                  SnackBar(content: Text('Bilgiler kaydedilemedi: $e'), backgroundColor: Colors.red),
                );
              }
              return;
            }

            if (sheetContext.mounted) Navigator.pop(sheetContext, onayId);
          }

          final medya = MediaQuery.of(sheetContext);
          final altBosluk = medya.viewInsets.bottom + medya.viewPadding.bottom + medya.systemGestureInsets.bottom + 20;
          return Padding(
            padding: EdgeInsets.only(left: 20, right: 20, top: 16, bottom: altBosluk),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Spacer(),
                    Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)))),
                    const Spacer(),
                    IconButton(
                      onPressed: kaydediliyor ? null : () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Kapat',
                      style: IconButton.styleFrom(backgroundColor: const Color(0xFFF1F5F9), foregroundColor: const Color(0xFF0F172A)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text('Teslimat ve Fatura Bilgilerin', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text('Bilgilerin hesabından geldi. Eksik varsa doldur, yanlışsa düzelt.', style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey)),
                  const SizedBox(height: 12),
                  ...gruplar.map((g) => Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.storefront_outlined, size: 16, color: Color(0xFFDC143C)),
                          const SizedBox(width: 6),
                          Text('Satıcı', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFFDC143C))),
                          const Spacer(),
                          Text('₺${g.araToplam.toStringAsFixed(2)}', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 4),
                        Text((g.firma['unvan'] ?? g.firma['firmaAdi'] ?? '').toString(), style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700)),
                        if ((g.firma['adres'] ?? '').toString().isNotEmpty)
                          Text((g.firma['adres']).toString(), style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade700)),
                        if ((g.firma['vergiNo'] ?? '').toString().isNotEmpty)
                          Text('Vergi: ${g.firma['vergiDairesi'] ?? ''} / ${g.firma['vergiNo']}', style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade700)),
                        if ((g.firma['telefon'] ?? '').toString().isNotEmpty)
                          Text('Tel: ${g.firma['telefon']}', style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade700)),
                        const Divider(height: 16),
                        ...g.urunler.map((u) => Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Row(children: [
                            Expanded(child: Text('${u['ad']} x${u['adet']}', style: GoogleFonts.poppins(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis)),
                            Text('₺${(((u['fiyat'] as num? ?? 0).toDouble()) * ((u['adet'] as num? ?? 1).toInt())).toStringAsFixed(2)}', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600)),
                          ]),
                        )),
                      ],
                    ),
                  )),
                  const SizedBox(height: 6),
                  TextField(controller: adCtrl, decoration: dekor('Ad Soyad', adHata, Icons.person_outline), textCapitalization: TextCapitalization.words),
                  const SizedBox(height: 12),
                  TextField(controller: telCtrl, decoration: dekor('Cep Telefonu', telHata, Icons.phone_outlined), keyboardType: TextInputType.phone),
                  const SizedBox(height: 12),
                  // YENI: IL / ILCE
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: seciliSehirId,
                        isExpanded: true,
                        decoration: dekor('İl', sehirHata, Icons.location_city_outlined),
                        items: sehirler.map((s) => DropdownMenuItem<String>(
                          value: s['sehir_id'].toString(),
                          child: Text(s['sehir_adi'].toString(), overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13)),
                        )).toList(),
                        onChanged: (val) => setSheetState(() {
                          seciliSehirId = val;
                          seciliIlceId = null;
                          sehirHata = null;
                          filtreliIlceler = tumIlceler.where((i) => i['sehir_id'].toString() == val).toList();
                        }),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: seciliIlceId,
                        isExpanded: true,
                        decoration: dekor('İlçe', ilceHata, Icons.place_outlined),
                        items: filtreliIlceler.map((i) => DropdownMenuItem<String>(
                          value: i['ilce_id'].toString(),
                          child: Text(i['ilce_adi'].toString(), overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13)),
                        )).toList(),
                        onChanged: (val) => setSheetState(() { seciliIlceId = val; ilceHata = null; }),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  TextField(controller: adresCtrl, decoration: dekor('Teslimat Adresi', adresHata, Icons.home_outlined), maxLines: 2),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tcCtrl,
                    decoration: dekor('T.C. Kimlik No / Vergi No', tcHata, Icons.badge_outlined),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: onBilgiOnay,
                    onChanged: (v) => setSheetState(() { onBilgiOnay = v ?? false; onayHata = null; }),
                    title: Wrap(children: [
                      GestureDetector(
                        onTap: () => _yasalMetinGoster(sheetContext, 'Ön Bilgilendirme Formu', _onBilgilendirmeMetni(toplam, gruplar)),
                        child: Text('Ön Bilgilendirme Formu', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFFDC143C), decoration: TextDecoration.underline)),
                      ),
                      Text("'nu okudum, kabul ediyorum.", style: GoogleFonts.poppins(fontSize: 12)),
                    ]),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: mesafeliOnay,
                    onChanged: (v) => setSheetState(() { mesafeliOnay = v ?? false; onayHata = null; }),
                    title: Wrap(children: [
                      GestureDetector(
                        onTap: () => _yasalMetinGoster(sheetContext, 'Mesafeli Satış Sözleşmesi', _mesafeliSatisMetni(toplam, gruplar)),
                        child: Text('Mesafeli Satış Sözleşmesi', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFFDC143C), decoration: TextDecoration.underline)),
                      ),
                      Text("'ni okudum, kabul ediyorum.", style: GoogleFonts.poppins(fontSize: 12)),
                    ]),
                  ),
                  if (onayHata != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, bottom: 8),
                      child: Text(onayHata!, style: GoogleFonts.poppins(fontSize: 11, color: Colors.red, fontWeight: FontWeight.w600)),
                    ),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE67E22),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFE67E22),
                        disabledForegroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: kaydediliyor ? null : onaylaVeOde,
                      child: kaydediliyor
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.lock_rounded, size: 16, color: Colors.white),
                        const SizedBox(width: 7),
                        Text('Onayla ve Öde • ₺${toplam.toStringAsFixed(2)}',
                            style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F2B5B),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFF0F2B5B),
                        disabledForegroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: kaydediliyor ? null : () => Navigator.pop(sheetContext),
                      child: Text('Vazgeç', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  return sonuc;
}