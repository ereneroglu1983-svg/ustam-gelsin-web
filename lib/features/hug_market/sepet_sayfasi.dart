import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ustam_gelsin/features/hug_market/odeme_bilgi_dogrulama.dart';
import 'package:ustam_gelsin/features/wallet/screens/odeme_sonuc_screen.dart';

// Sepet: saticiya gore gruplu, premium kart, yapisik odeme cubugu.
// Odeme akisi (dogrulama + iyzico) degistirilmedi.
// YENI: Onayla ve Ode sonrasi iyzico yuklenene kadar bekleme ekrani.

class SepetSayfasi extends StatefulWidget {
  const SepetSayfasi({super.key});
  @override
  State<SepetSayfasi> createState() => _SepetSayfasiState();
}

class _SepetSayfasiState extends State<SepetSayfasi> {
  static const Color kColor = Color(0xFFE67E22);
  static const Color kDark = Color(0xFF0F172A);
  static const Color kRed = Color(0xFFDC143C);
  static const Color kGrey = Color(0xFF64748B);
  static const Color kLine = Color(0xFFE2E8F0);
  static const Color kGreen = Color(0xFF16A34A);
  final _firestore = FirebaseFirestore.instance;
  bool _isProcessing = false;

  String _fiyatFormat(num f) {
    final s = f.toStringAsFixed(0);
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return '$buf,00 TL';
  }

  Future<void> _updateAdet(String docId, int newAdet) async {
    if (newAdet <= 0) {
      await _firestore.collection('hug_market_sepet').doc(docId).delete();
      return;
    }
    await _firestore.collection('hug_market_sepet').doc(docId).update({'adet': newAdet});
  }

  Future<void> _urunSil(String docId, String ad) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Ürün silinsin mi?', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 16)),
        content: Text(ad, style: GoogleFonts.poppins(fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Vazgeç', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: kGrey))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Sil', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: kRed))),
        ],
      ),
    );
    if (onay == true) await _firestore.collection('hug_market_sepet').doc(docId).delete();
  }

  Future<void> _sepetiBosalt() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Sepet boşaltılsın mı?', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 16)),
        content: Text('Sepetteki bütün ürünler silinecek.', style: GoogleFonts.poppins(fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Vazgeç', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: kGrey))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Boşalt', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: kRed))),
        ],
      ),
    );
    if (onay != true) return;
    final batch = _firestore.batch();
    final snap = await _firestore.collection('hug_market_sepet').where('userId', isEqualTo: user.uid).get();
    for (var doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  List<Map<String, dynamic>> _urunlerListesi(List<QueryDocumentSnapshot> docs) {
    return docs.map((d) {
      final data = d.data() as Map<String, dynamic>;
      return {
        'id': (data['urunId'] ?? d.id).toString(),
        'ad': (data['urunAdi'] ?? 'Ürün').toString(),
        'fiyat': (data['fiyat'] as num? ?? 0).toDouble(),
        'adet': (data['adet'] as num? ?? 1).toInt(),
        'kategori': (data['kategori'] ?? 'HUG Market').toString(),
        'cozumOrtagi': (data['sponsor'] ?? data['cozumOrtagi'] ?? '').toString(),
      };
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _odemeUrunlerListesi(List<QueryDocumentSnapshot> docs) async {
    final liste = _urunlerListesi(docs);
    for (final urun in liste) {
      double komisyon = 0;
      String ortak = (urun['cozumOrtagi'] ?? '').toString();
      try {
        final doc = await _firestore.collection('hug_market_urunler').doc(urun['id'].toString()).get();
        if (doc.exists) {
          final d = doc.data() ?? {};
          komisyon = (d['komisyon'] as num? ?? 0).toDouble();
          if (ortak.isEmpty) ortak = (d['cozumOrtagi'] ?? '').toString();
        }
      } catch (_) {}
      urun['komisyon'] = komisyon;
      urun['cozumOrtagi'] = ortak;
    }
    return liste;
  }

  // YENI: iyzico yuklenene kadar tam ekran bekleme
  void _beklemeEkraniAc() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.white,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/iyzico.png', width: 180, fit: BoxFit.contain,
                      errorBuilder: (c, e, s) => Text('iyzico', style: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.w800, color: kDark))),
                  const SizedBox(height: 28),
                  const CircularProgressIndicator(color: kColor),
                  const SizedBox(height: 20),
                  Text('İŞLEMİNİZ GERÇEKLEŞTİRİLİYOR',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w800, color: kDark, letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  Text('Güvenli ödeme sayfasına yönlendiriliyorsunuz, lütfen bekleyin.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500, color: kGrey, height: 1.5)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _beklemeEkraniKapat() {
    if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // YENI: dogrulama artik onay id'si donuyor, null ise vazgecildi
  Future<void> _dogrulaVeOde(List<QueryDocumentSnapshot> docs, double toplam) async {
    if (_isProcessing) return;
    final onayId = await odemeBilgiDogrulaAc(
      context,
      toplam: toplam,
      urunler: _urunlerListesi(docs),
    );
    if (onayId == null || !mounted) return;
    await _odemeBaslat(docs, toplam, onayId);
  }

  Future<void> _odemeBaslat(List<QueryDocumentSnapshot> docs, double toplam, String onayId) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    _beklemeEkraniAc();
    bool beklemeAcik = true;
    try {
      final urunler = await _odemeUrunlerListesi(docs);

      final functions = FirebaseFunctions.instanceFor(region: 'europe-west3');
      final result = await functions.httpsCallable('checkout').call({
        'amount': toplam,
        'tip': 'siparis',
        'urunler': urunler,
        'yasalOnayId': onayId,
        'platform': kIsWeb ? 'web' : 'mobile',
      });
      final data = result.data as Map;
      final checkoutFormContent = data['checkoutFormContent'] as String?;
      if (checkoutFormContent == null || checkoutFormContent.isEmpty) {
        throw Exception('Ödeme formu alınamadı');
      }
      if (!mounted) return;

      final sepetDocIds = docs.map((d) => d.id).toList();

      _beklemeEkraniKapat();
      beklemeAcik = false;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(backgroundColor: const Color(0xFF0F172A), title: const Text("Güvenli Ödeme", style: TextStyle(color: Colors.white))),
            body: InAppWebView(
              initialData: InAppWebViewInitialData(
                baseUrl: WebUri("https://api.iyzipay.com"),
                data: '''
                  <html>
                    <head><meta name="viewport" content="width=device-width, initial-scale=1.0"></head>
                    <body style="margin:0;padding:0;background:#fff;">
                      <div id="iyzipay-checkout-form" class="responsive"></div>
                      $checkoutFormContent
                    </body>
                  </html>
                ''',
              ),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
                allowUniversalAccessFromFileURLs: true,
                javaScriptCanOpenWindowsAutomatically: true,
              ),
              shouldOverrideUrlLoading: (controller, navigationAction) async {
                final url = navigationAction.request.url.toString();
                debugPrint('[IYZICO_SIPARIS] URL: $url');

                if (url.contains('odeme-basarili') || url.contains('payment-success') || url.startsWith('hemenustam://payment-success')) {
                  final batch = _firestore.batch();
                  for (final id in sepetDocIds) {
                    batch.delete(_firestore.collection('hug_market_sepet').doc(id));
                  }
                  await batch.commit();
                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => OdemeSonucScreen(isSuccess: true, message: "Siparişin alındı! ₺${toplam.toStringAsFixed(2)}", amount: toplam.toInt())),
                          (route) => route.isFirst,
                    );
                  }
                  return NavigationActionPolicy.CANCEL;
                }

                if (url.contains('odeme-basarisiz') || url.contains('payment-fail') || url.startsWith('hemenustam://payment-fail')) {
                  if (context.mounted) {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const OdemeSonucScreen(isSuccess: false, message: "Ödeme tamamlanamadı, sepetin duruyor")),
                          (route) => route.isFirst,
                    );
                  }
                  return NavigationActionPolicy.CANCEL;
                }
                return NavigationActionPolicy.ALLOW;
              },
            ),
          ),
        ),
      );
    } catch (e) {
      if (beklemeAcik) _beklemeEkraniKapat();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Widget _adetHapi(String docId, int adet, String ad) {
    Widget tus(IconData ikon, VoidCallback onTap, {Color renk = kDark}) => InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(20),
      child: SizedBox(width: 34, height: 34, child: Icon(ikon, size: 17, color: renk)),
    );
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kLine)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        adet <= 1
            ? tus(Icons.delete_outline_rounded, () => _urunSil(docId, ad), renk: kRed)
            : tus(Icons.remove_rounded, () => _updateAdet(docId, adet - 1)),
        SizedBox(width: 28, child: Text('$adet', textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 14, color: kDark))),
        tus(Icons.add_rounded, () => _updateAdet(docId, adet + 1)),
      ]),
    );
  }

  Widget _urunSatiri(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final fiyat = (data['fiyat'] as num?) ?? 0;
    final adet = ((data['adet'] as num?) ?? 1).toInt();
    final gorsel = (data['gorsel'] ?? '').toString();
    final ad = (data['urunAdi'] ?? 'Ürün').toString();
    final marka = (data['marka'] ?? '').toString().trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 92, height: 92, padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
          child: gorsel.isNotEmpty
              ? Image.network(gorsel, fit: BoxFit.contain,
              errorBuilder: (c, e, s) => const Icon(Icons.image_not_supported_outlined, color: kColor, size: 28))
              : const Icon(Icons.inventory_2_outlined, color: kColor, size: 28),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RichText(maxLines: 2, overflow: TextOverflow.ellipsis, text: TextSpan(children: [
            if (marka.isNotEmpty) TextSpan(text: '$marka  ', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w800, color: kDark, height: 1.3)),
            TextSpan(text: ad, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500, color: const Color(0xFF334155), height: 1.3)),
          ])),
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.local_shipping_outlined, size: 14, color: kGreen),
            const SizedBox(width: 4),
            Expanded(child: Text('3 iş gününde şantiyene teslim', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: kGreen))),
          ]),
          const SizedBox(height: 4),
          Text('Birim fiyat: ${_fiyatFormat(fiyat)}', style: GoogleFonts.poppins(fontSize: 11, color: kGrey, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(children: [
            _adetHapi(doc.id, adet, ad),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(_fiyatFormat(fiyat * adet), style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w800, color: kDark, height: 1.1)),
              Text('KDV dahildir', style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: kGrey)),
            ]),
          ]),
        ])),
      ]),
    );
  }

  // Saticiya gore gruplu liste (pazaryeri standardi)
  Widget _grupluListe(List<QueryDocumentSnapshot> docs, bool isMobile) {
    final gruplar = <String, List<QueryDocumentSnapshot>>{};
    for (final d in docs) {
      final data = d.data() as Map<String, dynamic>;
      final satici = (data['cozumOrtagi'] ?? data['sponsor'] ?? '').toString().trim();
      gruplar.putIfAbsent(satici.isEmpty ? 'HUG Market' : satici, () => []).add(d);
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(isMobile ? 12 : 24, 14, isMobile ? 12 : 24, 20),
      children: [
        for (final grup in gruplar.entries) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4))]),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                decoration: const BoxDecoration(color: Color(0xFFF8FAFC), border: Border(bottom: BorderSide(color: kLine))),
                child: Row(children: [
                  const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF0B3D91)),
                  const SizedBox(width: 6),
                  Expanded(child: RichText(maxLines: 1, overflow: TextOverflow.ellipsis, text: TextSpan(children: [
                    TextSpan(text: 'Satıcı: ', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500, color: kGrey)),
                    TextSpan(text: grup.key, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF0B3D91))),
                  ]))),
                  Text('${grup.value.length} ürün', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: kGrey)),
                ]),
              ),
              for (int i = 0; i < grup.value.length; i++) ...[
                _urunSatiri(grup.value[i]),
                if (i < grup.value.length - 1) const Divider(height: 1, indent: 14, endIndent: 14, color: kLine),
              ],
            ]),
          ),
        ],
        InkWell(
          onTap: () => Navigator.pop(context),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.arrow_back_rounded, size: 16, color: kColor),
              const SizedBox(width: 6),
              Text('Alışverişe Devam Et', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: kColor)),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _ozetSatiri(String etiket, String deger, {bool toplamMi = false, Color? degerRenk}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(etiket, style: GoogleFonts.poppins(fontSize: toplamMi ? 14 : 12.5,
            fontWeight: toplamMi ? FontWeight.w800 : FontWeight.w500, color: toplamMi ? kDark : kGrey)),
        Text(deger, style: GoogleFonts.poppins(fontSize: toplamMi ? 17 : 12.5,
            fontWeight: FontWeight.w800, color: degerRenk ?? kDark)),
      ]),
    );
  }

  Widget _odemeButonu(List<QueryDocumentSnapshot> docs, double toplam, {double yukseklik = 52}) {
    return SizedBox(height: yukseklik, child: ElevatedButton(
      onPressed: _isProcessing ? null : () => _dogrulaVeOde(docs, toplam),
      style: ElevatedButton.styleFrom(backgroundColor: kColor, elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      child: _isProcessing
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.lock_rounded, size: 16, color: Colors.white),
        const SizedBox(width: 7),
        Text('Ödemeye Geç', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
      ]),
    ));
  }

  // Guven yazisi + 5 odeme logosu (iyzico, master, 【entity-visa¦canonical_name=Visa】, troy, 3d secure)
  Widget _guvenSatiri() {
    Widget logo(String yol) => Container(
      width: 52, height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: kLine)),
      child: Image.asset(yol, fit: BoxFit.contain,
          errorBuilder: (c, e, s) => const SizedBox.shrink()),
    );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.shield_outlined, size: 14, color: kGreen),
        const SizedBox(width: 5),
        Flexible(child: Text('iyzico ile güvenli ödeme', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: kGrey))),
      ]),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
        logo('assets/iyzico.png'),
        logo('assets/master.png'),
        logo('assets/【entity-visa¦canonical_name=Visa】.png'),
        logo('assets/troy.png'),
        logo('assets/3D_secure.png'),
      ]),
    ]);
  }

  Widget _ozetKarti(List<QueryDocumentSnapshot> docs, double toplam, int urunAdedi) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Sipariş Özeti', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 16, color: kDark)),
        const SizedBox(height: 10),
        _ozetSatiri('Ara Toplam ($urunAdedi ürün)', _fiyatFormat(toplam)),
        _ozetSatiri('Teslimat', '3 iş günü', degerRenk: kGreen),
        const Divider(height: 22, color: kLine),
        _ozetSatiri('Toplam', _fiyatFormat(toplam), toplamMi: true),
        Text('KDV dahildir', textAlign: TextAlign.right,
            style: GoogleFonts.poppins(fontSize: 10.5, fontWeight: FontWeight.w600, color: kGrey)),
        const SizedBox(height: 14),
        _odemeButonu(docs, toplam),
        const SizedBox(height: 10),
        _guvenSatiri(),
      ]),
    );
  }

  // Mobilde altta yapisik cubuk: toplam solda, buton sagda
  Widget _altCubuk(List<QueryDocumentSnapshot> docs, double toplam, int urunAdedi) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(color: Colors.white, border: const Border(top: BorderSide(color: kLine)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16, offset: const Offset(0, -4))]),
      child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Toplam ($urunAdedi ürün)', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: kGrey)),
            Text(_fiyatFormat(toplam), style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: kDark, height: 1.15)),
            Text('KDV dahildir', style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: kGrey)),
          ])),
          const SizedBox(width: 14),
          Expanded(child: _odemeButonu(docs, toplam)),
        ]),
        const SizedBox(height: 8),
        _guvenSatiri(),
      ])),
    );
  }

  Widget _bosEkran({required String baslik, required String alt, required String buton}) {
    return Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 110, height: 110,
            decoration: const BoxDecoration(color: Color(0xFFFFF5D6), shape: BoxShape.circle),
            child: const Icon(Icons.shopping_cart_outlined, size: 52, color: kColor)),
        const SizedBox(height: 20),
        Text(baslik, style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w800, color: kDark)),
        const SizedBox(height: 6),
        Text(alt, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 12.5, color: kGrey, height: 1.5)),
        const SizedBox(height: 20),
        SizedBox(height: 48, child: ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(backgroundColor: kDark, elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: Text(buton, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
        )),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0, centerTitle: false,
        leading: Padding(padding: const EdgeInsets.only(left: 10), child: Center(child: InkWell(
            onTap: () => Navigator.pop(context), borderRadius: BorderRadius.circular(12),
            child: Container(width: 42, height: 42,
                decoration: BoxDecoration(color: const Color(0xFFFFF5D6), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE8DCC0))),
                child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: kDark))))),
        title: user == null
            ? Text('Sepetim', style: GoogleFonts.poppins(color: kDark, fontWeight: FontWeight.w800, fontSize: 18))
            : StreamBuilder<QuerySnapshot>(
          stream: _firestore.collection('hug_market_sepet').where('userId', isEqualTo: user.uid).snapshots(),
          builder: (c, s) {
            final n = s.hasData ? s.data!.docs.length : 0;
            return RichText(text: TextSpan(children: [
              TextSpan(text: 'Sepetim ', style: GoogleFonts.poppins(color: kDark, fontWeight: FontWeight.w800, fontSize: 18)),
              if (n > 0) TextSpan(text: '($n ürün)', style: GoogleFonts.poppins(color: kGrey, fontWeight: FontWeight.w600, fontSize: 13)),
            ]));
          },
        ),
        actions: [
          if (user != null)
            TextButton.icon(
              onPressed: _sepetiBosalt,
              icon: const Icon(Icons.delete_outline_rounded, size: 17, color: kRed),
              label: Text('Boşalt', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700, color: kRed)),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: user == null
          ? _bosEkran(baslik: 'Sepeti görmek için giriş yap', alt: 'Giriş yaptıktan sonra sepetindeki ürünleri burada göreceksin.', buton: 'Geri Dön')
          : StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('hug_market_sepet').where('userId', isEqualTo: user.uid).snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: kColor));
          }
          if (!snap.hasData || snap.data!.docs.isEmpty) {
            return _bosEkran(baslik: 'Sepetin boş', alt: 'Malzeme ekle, 3 iş gününde şantiyene gelsin.', buton: 'Alışverişe Devam Et');
          }
          final docs = snap.data!.docs;
          double toplam = 0;
          int urunAdedi = 0;
          for (var d in docs) {
            final data = d.data() as Map<String, dynamic>;
            final fiyat = (data['fiyat'] as num?) ?? 0;
            final adet = ((data['adet'] as num?) ?? 1).toInt();
            toplam += fiyat * adet;
            urunAdedi += adet;
          }
          return LayoutBuilder(builder: (context, c) {
            final isMobile = c.maxWidth < 700;
            if (isMobile) {
              return Column(children: [
                Expanded(child: _grupluListe(docs, true)),
                _altCubuk(docs, toplam, urunAdedi),
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 3, child: _grupluListe(docs, false)),
              Expanded(flex: 2, child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 24, 24),
                child: _ozetKarti(docs, toplam, urunAdedi),
              )),
            ]);
          });
        },
      ),
    );
  }
}