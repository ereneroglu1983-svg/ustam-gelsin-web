import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:ustam_gelsin/core/services/auth_service.dart';
import 'package:ustam_gelsin/features/admin/screens/admin_dashboard.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/musteri/screens/musteri_profil_sayfasi.dart';
import 'package:ustam_gelsin/web_dosyalari/musteri_kayit_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/usta_kayit_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/musteri_giris_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/usta_giris_ekrani.dart';
import '../cozum_ortagi_page.dart';
import '../sepet_sayfasi.dart';
import '../kesif_formu.dart';

// lib/features/hug_market/kategoriler/kategori_genel.dart
// Kart standardi (direkt satis + teklifli/kesif ayni):
// Buyuk resim, tek rozet, kalp, marka+ad 2 satir, satici, teslimat,
// fiyat en buyuk yazi, buton. Aciklama kartta YOK, karta basinca acilir.
// Resmin sag altinda Detay hapi var.
// Urun sepetteyse buton yesil "Sepete Eklendi" olur, basinca sepete gider.
// Ust alan ana sayfayla ayni. Sepet: hug_market_sepet.
// Resimler CachedNetworkImage: bir kere iner, cache'te kalir.
// Urun detay alt cubugu SafeArea icinde: navi tuslarinin ustunde kalir.

class KategoriGenelPage extends StatefulWidget {
  final String slug;
  final String baslik;
  final Widget fallback;
  const KategoriGenelPage({super.key, required this.slug, required this.baslik, required this.fallback});
  @override
  State<KategoriGenelPage> createState() => _KategoriGenelPageState();
}

class _KategoriGenelPageState extends State<KategoriGenelPage> {
  static const Color kColor = Color(0xFFE67E22);
  static const Color kDark = Color(0xFF0F172A);
  static const Color kRed = Color(0xFFDC143C);
  static const Color kGrey = Color(0xFF64748B);
  static const Color kLine = Color(0xFFE2E8F0);
  static const Color kGreen = Color(0xFF16A34A);
  final AuthService _authService = AuthService();
  String? _seciliAlt;
  bool _isProfileLoading = false;
  String? _eklenenId;
  final Set<String> _favoriler = {};

  void _goBack() => Navigator.of(context).pop();
  void _goSepet() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SepetSayfasi()));
  void _goCozumOrtagi() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CozumOrtagiPage()));
  void _goKesif(Map<String, dynamic> urun) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KesifFormu(urun: urun)));

  void _goSiparisTakip() {
    if (_authService.currentUser == null) { _showSelectionDialog(false); return; }
    context.push('/hug-market/siparis-takip');
  }

  void _showSelectionDialog(bool isRegister) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(isRegister ? "Üyelik Tipi Seçin" : "Giriş Tipi Seçin", style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 16)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.person_outline, color: Colors.blue)),
          title: Text("Müşteri Olarak", style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          subtitle: Text(isRegister ? "Hemen alışverişe başla" : "Alışveriş yap, sipariş ver", style: GoogleFonts.poppins(fontSize: 11)),
          onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => isRegister ? MusteriKayitEkrani() : MusteriGirisEkrani())); },
        ),
        const SizedBox(height: 8),
        ListTile(
          leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.handyman_outlined, color: Colors.orange)),
          title: Text("Usta Olarak", style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          subtitle: Text("Sepette %5 indirim kazan", style: GoogleFonts.poppins(fontSize: 11)),
          onTap: () { Navigator.pop(ctx); Navigator.push(context, MaterialPageRoute(builder: (_) => isRegister ? UstaKayitEkrani() : UstaGirisEkrani())); },
        ),
      ]),
    ));
  }

  Future<void> _goProfil() async {
    setState(() => _isProfileLoading = true);
    final adminMi = await _authService.isAdmin();
    final role = await _authService.getUserRole();
    if (!mounted) return;
    setState(() => _isProfileLoading = false);
    if (adminMi) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard()));
    } else if (role == 'usta' || role == 'master') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaProfilSayfasi()));
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi()));
    }
  }

  Future<void> _sepeteEkle(String urunId, Map<String, dynamic> u) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { _showSelectionDialog(false); return; }
    if (_eklenenId != null) return;
    setState(() => _eklenenId = urunId);
    try {
      final col = FirebaseFirestore.instance.collection('hug_market_sepet');
      final mevcut = await col.where('userId', isEqualTo: user.uid).where('urunId', isEqualTo: urunId).limit(1).get();
      if (mevcut.docs.isNotEmpty) {
        final d = mevcut.docs.first;
        await d.reference.update({'adet': (((d.data()['adet'] as num?) ?? 1).toInt()) + 1});
      } else {
        await col.add({
          'userId': user.uid, 'urunId': urunId,
          'urunAdi': (u['ad'] ?? '').toString(),
          'fiyat': (u['fiyat'] as num?)?.toDouble() ?? 0, 'adet': 1,
          'kategori': widget.slug,
          'sponsor': (u['cozumOrtagi'] ?? '').toString(),
          'cozumOrtagi': (u['cozumOrtagi'] ?? '').toString(),
          'marka': (u['marka'] ?? '').toString(),
          'detay': (u['detay'] ?? '').toString(),
          'gorsel': (u['imageUrl'] ?? '').toString(),
          'olusturma': FieldValue.serverTimestamp(),
        });
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: kDark, behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text('Ürün sepetine eklendi', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        action: SnackBarAction(label: 'SEPETE GİT', textColor: const Color(0xFFFFC24B), onPressed: _goSepet),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sepete eklenemedi: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _eklenenId = null);
    }
  }

  String _fiyatFormat(dynamic f) {
    final n = (f is num) ? f : num.tryParse('$f') ?? 0;
    final s = n.toStringAsFixed(0);
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return '$buf,00 TL';
  }

  // Karta basinca acilan premium urun ekrani
  void _urunDetay(String urunId, Map<String, dynamic> u) {
    final kesifMi = u['satisTipi'] == 'kesif';
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.88, minChildSize: 0.5, maxChildSize: 0.96,
        builder: (c, scroll) => Column(children: [
          Expanded(child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 10, 20, 20), children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: kLine, borderRadius: BorderRadius.circular(20)))),
            const SizedBox(height: 14),
            Container(height: 280, decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(18), border: Border.all(color: kLine)),
                clipBehavior: Clip.antiAlias,
                child: CachedNetworkImage(imageUrl: (u['imageUrl'] ?? '').toString(), fit: BoxFit.contain, width: double.infinity,
                    fadeInDuration: Duration.zero,
                    placeholder: (c, url) => const Center(child: CircularProgressIndicator(strokeWidth: 2, color: kColor)),
                    errorWidget: (c, url, e) => const Center(child: Icon(Icons.image_not_supported_outlined, color: kColor, size: 36)))),
            const SizedBox(height: 18),
            if ((u['marka'] ?? '').toString().isNotEmpty)
              Text((u['marka']).toString().toUpperCase(), style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: kColor)),
            const SizedBox(height: 4),
            Text((u['ad'] ?? '').toString(), style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800, color: kDark, height: 1.25)),
            if ((u['cozumOrtagi'] ?? '').toString().trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF0B3D91)), const SizedBox(width: 6),
                    Flexible(child: Text('Çözüm ortağımız: ${u['cozumOrtagi']}', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF0B3D91)))),
                  ])),
            ],
            const SizedBox(height: 18),
            Text('Ürün Açıklaması', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w800, color: kDark)),
            const SizedBox(height: 8),
            Text((u['detay'] ?? '').toString(), style: GoogleFonts.poppins(fontSize: 13.5, height: 1.65, color: const Color(0xFF334155))),
          ])),
          // SafeArea: alt cubuk telefon navi tuslarinin ustunde kalir
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kLine))),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(kesifMi ? 'Keşif ile fiyatlandırılır' : _fiyatFormat(u['fiyat']),
                      style: GoogleFonts.poppins(fontSize: kesifMi ? 14 : 19, fontWeight: FontWeight.w800, color: kDark)),
                  Text(kesifMi ? 'Ücretsiz keşif' : 'KDV dahildir', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: kGrey)),
                ])),
                const SizedBox(width: 14),
                Expanded(child: SizedBox(height: 48, child: ElevatedButton(
                  onPressed: () { Navigator.pop(sheetCtx); kesifMi ? _goKesif(u) : _sepeteEkle(urunId, u); },
                  style: ElevatedButton.styleFrom(backgroundColor: kesifMi ? kColor : kDark, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: Text(kesifMi ? 'Keşif Formu Doldur' : 'Sepete Ekle', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
                ))),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  int _gridCount(double w) => w < 600 ? 2 : w < 1100 ? 3 : 4;

  Widget _altChip(String etiket, bool secili, ValueChanged<bool> onSec) => ChoiceChip(
    label: Text(etiket), selected: secili, selectedColor: kDark, backgroundColor: Colors.white,
    checkmarkColor: Colors.white, side: const BorderSide(color: kLine),
    labelStyle: GoogleFonts.poppins(fontSize: 12, color: secili ? Colors.white : kDark, fontWeight: FontWeight.w700),
    onSelected: onSec,
  );

  Widget _banner() {
    Widget cerceve(Widget child, {VoidCallback? onTap}) => InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(16),
      child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine)),
          clipBehavior: Clip.antiAlias, child: AspectRatio(aspectRatio: 16 / 5, child: child)),
    );
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('hug_market_kategori_bannerlar').doc(widget.slug).snapshots(),
      builder: (context, katSnap) {
        final katData = katSnap.data?.data() as Map<String, dynamic>?;
        final katUrl = (katData?['imageUrl'] ?? '').toString();
        if (katData?['aktif'] == true && katUrl.isNotEmpty) {
          return cerceve(CachedNetworkImage(imageUrl: katUrl, width: double.infinity, fit: BoxFit.contain, fadeInDuration: Duration.zero,
              placeholder: (c, url) => const Center(child: CircularProgressIndicator(strokeWidth: 2, color: kColor)),
              errorWidget: (c, url, e) => const SizedBox.shrink()));
        }
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('hug_market_bannerlar').doc(widget.slug).snapshots(),
          builder: (context, snap) {
            final data = snap.data?.data() as Map<String, dynamic>?;
            final url = (data?['imageUrl'] ?? '').toString();
            if (data?['aktif'] == true && url.isNotEmpty) {
              return cerceve(CachedNetworkImage(imageUrl: url, width: double.infinity, fit: BoxFit.contain, fadeInDuration: Duration.zero,
                  placeholder: (c, url) => const Center(child: CircularProgressIndicator(strokeWidth: 2, color: kColor)),
                  errorWidget: (c, url, e) => const SizedBox.shrink()));
            }
            return cerceve(Image.asset('assets/hug_market/cozum_ortagi.png', width: double.infinity, fit: BoxFit.contain,
                errorBuilder: (c, e, s) => const SizedBox.shrink()), onTap: _goCozumOrtagi);
          },
        );
      },
    );
  }

  Widget _actionBar(bool isDesktop) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        final isLoggedIn = snap.data != null;
        final displayName = snap.data?.email?.split('@').first ?? 'Hesabım';
        final uid = snap.data?.uid;
        final pad = isDesktop ? 24.0 : 12.0;
        final vPad = isDesktop ? 8.0 : 10.0;
        final fSize = isDesktop ? 10.5 : 11.0;
        Widget kutu({required VoidCallback? onTap, required Color renk, Border? kenar, required Widget child}) => InkWell(
            onTap: onTap, borderRadius: BorderRadius.circular(8),
            child: Container(padding: EdgeInsets.symmetric(vertical: vPad), decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(8), border: kenar), child: child));
        final siparis = kutu(onTap: _goSiparisTakip, renk: Colors.white, kenar: Border.all(color: kLine),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.inventory_2_rounded, size: isDesktop ? 16 : 18, color: kDark), const SizedBox(width: 6),
              Flexible(child: Text('Siparişlerim', maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: fSize, fontWeight: FontWeight.w700, color: kDark)))]));
        Widget sepetKutu(int count) => kutu(onTap: _goSepet, renk: kDark,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.shopping_cart_rounded, size: isDesktop ? 16 : 18, color: Colors.white), const SizedBox(width: 6),
              Text('Sepet', style: GoogleFonts.poppins(fontSize: fSize, fontWeight: FontWeight.w700, color: Colors.white)), const SizedBox(width: 6),
              Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(20)),
                  child: Text('$count', style: GoogleFonts.poppins(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)))]));
        final sepet = uid == null ? sepetKutu(0) : StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('hug_market_sepet').where('userId', isEqualTo: uid).snapshots(),
            builder: (c, s) => sepetKutu(s.hasData ? s.data!.docs.length : 0));
        return Container(color: Colors.white, padding: EdgeInsets.fromLTRB(pad, 0, pad, 10),
            child: Container(padding: EdgeInsets.symmetric(horizontal: 8, vertical: isDesktop ? 6 : 8),
              decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
              child: isLoggedIn
                  ? Row(children: [
                Expanded(child: siparis), const SizedBox(width: 8), Expanded(child: sepet), const SizedBox(width: 8),
                Expanded(child: kutu(onTap: _isProfileLoading ? null : _goProfil, renk: Colors.white, kenar: Border.all(color: kDark),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (_isProfileLoading) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      else Icon(Icons.account_circle_rounded, size: isDesktop ? 16 : 18, color: kDark),
                      const SizedBox(width: 4),
                      Flexible(child: Text(_isProfileLoading ? '...' : displayName, overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(fontSize: fSize, fontWeight: FontWeight.w700, color: kDark)))]))),
              ])
                  : Row(children: [
                Expanded(child: siparis), const SizedBox(width: 8), Expanded(child: sepet), const SizedBox(width: 8),
                Expanded(child: kutu(onTap: () => _showSelectionDialog(true), renk: Colors.black,
                    child: Center(child: Text('Üye Ol', style: GoogleFonts.poppins(fontSize: fSize, fontWeight: FontWeight.w700, color: Colors.white))))),
                const SizedBox(width: 8),
                Expanded(child: kutu(onTap: () => _showSelectionDialog(false), renk: kRed,
                    child: Center(child: Text('GİRİŞ YAP', style: GoogleFonts.poppins(fontSize: fSize, fontWeight: FontWeight.w700, color: Colors.white))))),
              ]),
            ));
      },
    );
  }

  // Kart butonu: urun sepetteyse yesil "Sepete Eklendi", basinca sepete gider
  Widget _kartButonu(String urunId, Map<String, dynamic> u, bool kesifMi, bool ekleniyor) {
    Widget buton({required VoidCallback? onPressed, required Color renk, required IconData ikon, required String yazi}) =>
        SizedBox(width: double.infinity, height: 38, child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(backgroundColor: renk, elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: EdgeInsets.zero),
          child: ekleniyor
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ikon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(child: Text(yazi, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w700))),
          ]),
        ));
    if (kesifMi) {
      return buton(onPressed: ekleniyor ? null : () => _goKesif(u), renk: kColor, ikon: Icons.request_quote_outlined, yazi: 'Teklif Al');
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return buton(onPressed: ekleniyor ? null : () => _sepeteEkle(urunId, u), renk: kDark, ikon: Icons.shopping_cart_rounded, yazi: 'Sepete Ekle');
    }
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('hug_market_sepet')
          .where('userId', isEqualTo: uid).where('urunId', isEqualTo: urunId).limit(1).snapshots(),
      builder: (context, snap) {
        final sepette = snap.hasData && snap.data!.docs.isNotEmpty;
        if (sepette) {
          return buton(onPressed: _goSepet, renk: kGreen, ikon: Icons.check_circle_rounded, yazi: 'Sepete Eklendi');
        }
        return buton(onPressed: ekleniyor ? null : () => _sepeteEkle(urunId, u), renk: kDark, ikon: Icons.shopping_cart_rounded, yazi: 'Sepete Ekle');
      },
    );
  }

  // PREMIUM KART - direkt satis ve teklifli ayni standart
  Widget _urunKarti(String urunId, Map<String, dynamic> u, bool isMobile) {
    final kesifMi = u['satisTipi'] == 'kesif';
    final ortak = (u['cozumOrtagi'] ?? '').toString().trim();
    final marka = (u['marka'] ?? '').toString().trim();
    final ekleniyor = _eklenenId == urunId;
    final favori = _favoriler.contains(urunId);
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4))]),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Resim: kartin en buyuk parcasi
        Expanded(flex: 10, child: Stack(children: [
          Positioned.fill(child: InkWell(
            onTap: () => _urunDetay(urunId, u),
            child: Container(color: Colors.white, padding: const EdgeInsets.all(10),
                child: CachedNetworkImage(imageUrl: (u['imageUrl'] ?? '').toString(), fit: BoxFit.contain,
                    fadeInDuration: Duration.zero,
                    placeholder: (c, url) => const Center(child: CircularProgressIndicator(strokeWidth: 2, color: kColor)),
                    errorWidget: (c, url, e) => const Center(child: Icon(Icons.image_not_supported_outlined, color: kColor, size: 30)))),
          )),
          Positioned(top: 8, left: 8, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: kesifMi ? kColor : kRed, borderRadius: BorderRadius.circular(6)),
              child: Text(kesifMi ? 'TEKLİFLİ' : 'HEMEN SATIL',
                  style: GoogleFonts.poppins(fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5)))),
          Positioned(top: 4, right: 4, child: Material(
            color: Colors.white, shape: const CircleBorder(side: BorderSide(color: kLine)), elevation: 1,
            child: InkWell(customBorder: const CircleBorder(),
                onTap: () => setState(() => favori ? _favoriler.remove(urunId) : _favoriler.add(urunId)),
                child: SizedBox(width: 36, height: 36, child: Icon(favori ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 19, color: favori ? kRed : kGrey))),
          )),
          // Detay hapi: resmin sag alti
          Positioned(bottom: 8, right: 8, child: InkWell(
            onTap: () => _urunDetay(urunId, u),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kLine),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 6)]),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.open_in_full_rounded, size: 12, color: kDark),
                const SizedBox(width: 4),
                Text('Detay', style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, color: kDark)),
              ]),
            ),
          )),
        ])),
        // Bilgi alani
        Expanded(flex: 9, child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InkWell(onTap: () => _urunDetay(urunId, u), child: RichText(
              maxLines: 2, overflow: TextOverflow.ellipsis,
              text: TextSpan(children: [
                if (marka.isNotEmpty) TextSpan(text: '$marka  ', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w800, color: kDark, height: 1.3)),
                TextSpan(text: (u['ad'] ?? '').toString(), style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500, color: const Color(0xFF334155), height: 1.3)),
              ]),
            )),
            const SizedBox(height: 6),
            if (ortak.isNotEmpty) Row(children: [
              const Icon(Icons.verified_rounded, size: 13, color: Color(0xFF0B3D91)), const SizedBox(width: 4),
              Expanded(child: Text(ortak, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 10, color: const Color(0xFF0B3D91), fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              Icon(kesifMi ? Icons.assignment_turned_in_outlined : Icons.local_shipping_outlined, size: 13, color: const Color(0xFF16A34A)),
              const SizedBox(width: 4),
              Expanded(child: Text(kesifMi ? 'Ücretsiz keşif, teklif verilir' : '3 iş gününde şantiyene teslim',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF16A34A)))),
            ]),
            const Spacer(),
            if (kesifMi) ...[
              Text('Keşif ile fiyatlandırılır', maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w800, color: kDark)),
              Text('Fiyat keşif sonrası netleşir', maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: kGrey)),
            ] else ...[
              Text(_fiyatFormat(u['fiyat']), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w800, color: kDark, height: 1.1)),
              Text('KDV dahildir', style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: kGrey)),
            ],
            const SizedBox(height: 8),
            _kartButonu(urunId, u, kesifMi, ekleniyor),
          ]),
        )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('hug_market_urunler')
          .where('kategori', isEqualTo: widget.slug).where('aktif', isEqualTo: true).snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const Scaffold(backgroundColor: Color(0xFFF8FAFC), body: Center(child: CircularProgressIndicator(color: kColor)));
        final docs = snap.data!.docs.toList()
          ..sort((a, b) => (((a.data() as Map)['sira'] ?? 0) as num).compareTo(((b.data() as Map)['sira'] ?? 0) as num));
        if (docs.isEmpty) return widget.fallback;
        final altlar = <String>{};
        for (final d in docs) {
          final a = ((d.data() as Map)['altKategori'] ?? '').toString().trim();
          if (a.isNotEmpty) altlar.add(a);
        }
        final gosterilen = _seciliAlt == null ? docs : docs.where((d) => (d.data() as Map)['altKategori'] == _seciliAlt).toList();
        final w = MediaQuery.of(context).size.width;
        final isMobile = w < 600;
        final isDesktop = w >= 1100;
        final pad = isMobile ? 12.0 : 24.0;
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: CustomScrollView(slivers: [
            SliverAppBar(pinned: true, backgroundColor: Colors.white, elevation: 0,
                toolbarHeight: isDesktop ? 64 : 72, leadingWidth: 72,
                leading: Padding(padding: const EdgeInsets.only(left: 12), child: Center(child: InkWell(
                    onTap: _goBack, borderRadius: BorderRadius.circular(12),
                    child: Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFFFFF5D6), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE8DCC0))),
                        child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: kDark))))),
                title: Image.asset('assets/hug_market/hug_logo.png', height: isDesktop ? 40 : 48, fit: BoxFit.contain,
                    errorBuilder: (c, e, s) => Text('HUG MARKET', style: GoogleFonts.poppins(color: kDark, fontWeight: FontWeight.w900))),
                centerTitle: true),
            SliverToBoxAdapter(child: _actionBar(isDesktop)),
            SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(pad, 14, pad, 4),
                child: Text('ANA SAYFA  >  YAPI MARKET  >  ${widget.baslik.toUpperCase()}',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(color: kGrey, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4)))),
            SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(pad, 8, pad, 4), child: _banner())),
            if (altlar.isNotEmpty) SliverToBoxAdapter(child: Padding(
                padding: EdgeInsets.fromLTRB(pad, 12, pad, 0),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  _altChip('Tümü', _seciliAlt == null, (_) => setState(() => _seciliAlt = null)),
                  ...altlar.map((a) => _altChip(a, _seciliAlt == a, (v) => setState(() => _seciliAlt = v ? a : null))),
                ]))),
            SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(pad, 14, pad, 8),
                child: Row(children: [
                  Expanded(child: Text(widget.baslik, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: kDark))),
                  const SizedBox(width: 8),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFFFF5D6), borderRadius: BorderRadius.circular(20)),
                      child: Text('${gosterilen.length} ürün', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: kDark))),
                ]))),
            SliverPadding(padding: EdgeInsets.symmetric(horizontal: pad, vertical: 4),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _gridCount(w), mainAxisExtent: isMobile ? 374 : 404, crossAxisSpacing: 12, mainAxisSpacing: 12),
                  delegate: SliverChildBuilderDelegate(
                          (context, i) => _urunKarti(gosterilen[i].id, gosterilen[i].data() as Map<String, dynamic>, isMobile),
                      childCount: gosterilen.length),
                )),
            SliverToBoxAdapter(child: Container(width: double.infinity, margin: EdgeInsets.fromLTRB(pad, 24, pad, 12),
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
                child: Center(child: Text('Hemen Ustam Gelsin Her Hakkı Saklıdır © 2026',
                    style: GoogleFonts.poppins(color: Colors.black54, fontSize: 11, fontWeight: FontWeight.w600))))),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ]),
        );
      },
    );
  }
}