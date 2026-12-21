import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:ustam_gelsin/core/services/auth_service.dart';
import 'package:ustam_gelsin/web_dosyalari/musteri_kayit_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/usta_kayit_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/musteri_giris_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/usta_giris_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/pro_islemleri_web.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/musteri/screens/musteri_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/home/widgets/hizmetler_slider.dart';
import 'package:ustam_gelsin/features/home/widgets/ilan_akisi_slider.dart';
import 'package:ustam_gelsin/features/home/widgets/insaat_rehberi_slider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ustam_gelsin/features/home/screens/nasil_calisir.dart';
import 'package:ustam_gelsin/features/home/screens/home_page_ai.dart';
import 'package:ustam_gelsin/features/home/screens/biz_kimiz_page.dart';
import 'package:ustam_gelsin/features/home/screens/destek_iletisim.dart';
import 'package:ustam_gelsin/features/admin/screens/admin_dashboard.dart';
import 'package:ustam_gelsin/features/hug_market/hug_market_homepage.dart';
import 'package:ustam_gelsin/features/hug_pro/hug_pro_home.dart';
import 'package:ustam_gelsin/features/home/screens/hug_proje_ilanlari.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/mutfak_banyo.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/temizlik.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/elektrik.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/hirdavat.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/peyzaj.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/su_tesisat.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/yapi_malzemeleri.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/boya.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/cati.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/havuz.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/iklimlendirme.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/seramik.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/yalitim.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/yenilenebilir.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/cam_aluminyum.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/kapi_kilit.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/guvenlik.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/asansor.dart';

Future<void> showSozlesmeDialog(BuildContext context, String documentId, String defaultBaslik) async {
  showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
  try {
    final doc = await FirebaseFirestore.instance.collection('config').doc(documentId).get();
    if (context.mounted) Navigator.pop(context);
    if (!doc.exists) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sözleşme bulunamadı')));
      return;
    }
    final data = doc.data()!;
    final String baslik = data['baslik'] ?? defaultBaslik;
    final String metin = data['metin'] ?? 'İçerik yüklenemedi.';
    if (context.mounted) {
      showDialog(context: context, builder: (_) => AlertDialog(
        title: Text(baslik, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        content: SizedBox(width: double.maxFinite, height: MediaQuery.of(context).size.height * 0.6, child: SingleChildScrollView(child: Text(metin))),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat'))],
      ));
    }
  } catch (e) {
    if (context.mounted) { Navigator.pop(context); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e'))); }
  }
}

class WebHomeScreen extends StatefulWidget {
  const WebHomeScreen({super.key});
  @override State<WebHomeScreen> createState() => _WebHomeScreenState();
}

class _WebHomeScreenState extends State<WebHomeScreen> {
  final AuthService _authService = AuthService();
  User? _currentUser;
  bool _isProfileLoading = false;
  double? _lat; double? _lng; bool _isLocationLoading = true;
  bool _isAdminCached = false;
  static const String FIRMA_UNVANI = "Hemen Ustam Gelsin";
  static const String FIRMA_ADRES = "Sağlık Mh. Kurudere Cd. No:76/9 Salihli - MANİSA";
  static const String FIRMA_TELEFON = "0532 163 59 66";
  static const String FIRMA_MAIL = "info@hemenustamgelsin.com";
  static const String FIRMA_VERGI_DAIRESI = "Salihli";
  static const String FIRMA_VERGI_NO = "3650145075";
  static const String FIRMA_DUNS = "751176741";
  @override
  void initState() {
    super.initState();
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (mounted) setState(() => _currentUser = user);
      if (user != null) { _checkAdminStatus(); } else { if (mounted) setState(() => _isAdminCached = false); }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeLocation());
  }
  Future<void> _checkAdminStatus() async { bool adminMi = await _authService.isAdmin(); if (mounted) setState(() => _isAdminCached = adminMi); }
  Future<void> _initializeLocation() async => await _determinePositionFromIP();
  Future<void> _determinePositionFromIP() async {
    try {
      final r1 = await http.get(Uri.parse('https://ipapi.co/json/')).timeout(const Duration(seconds: 3));
      if (r1.statusCode == 200) { final d = jsonDecode(r1.body); final lat = (d['latitude'] as num?)?.toDouble(); final lng = (d['longitude'] as num?)?.toDouble(); if (lat != null && lng != null && mounted) { setState(() { _lat = lat; _lng = lng; _isLocationLoading = false; }); return; } }
    } catch (_) {}
    try {
      final r2 = await http.get(Uri.parse('https://ipwho.is/')).timeout(const Duration(seconds: 3));
      if (r2.statusCode == 200) { final d = jsonDecode(r2.body); final lat = (d['latitude'] as num?)?.toDouble(); final lng = (d['longitude'] as num?)?.toDouble(); if (lat != null && lng != null && mounted) { setState(() { _lat = lat; _lng = lng; _isLocationLoading = false; }); return; } }
    } catch (_) {}
    _setFallback();
  }
  Future<void> _requestPreciseLocation() async {
    if (!mounted) return; setState(() => _isLocationLoading = true);
    try {
      final perm = await Geolocator.requestPermission();
      if (!mounted) return;
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) { setState(() => _isLocationLoading = false); return; }
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.medium).timeout(const Duration(seconds: 5));
      if (!mounted) return; setState(() { _lat = pos.latitude; _lng = pos.longitude; _isLocationLoading = false; });
    } catch (_) { if (!mounted) return; setState(() => _isLocationLoading = false); }
  }
  void _setFallback() { if (!mounted) return; setState(() { _lat = null; _lng = null; _isLocationLoading = false; }); }
  void _goKategoriSlug(String slug) {
    Widget? page;
    switch (slug) {
      case 'banyo-mutfak': page = const MutfakBanyoKategoriPage(); break;
      case 'temizlik': page = const TemizlikKategoriPage(); break;
      case 'elektrik': page = const ElektrikKategoriPage(); break;
      case 'hirdavat': page = const HirdavatKategoriPage(); break;
      case 'peyzaj': page = const PeyzajKategoriPage(); break;
      case 'tesisat-su': page = const TesisatKategoriPage(); break;
      case 'yapi-malzemeleri': page = const YapiMalzemeleriKategoriPage(); break;
      case 'boya-dekorasyon': page = const BoyaDekorasyonKategoriPage(); break;
      case 'cati-cephe': page = const CatiCepheKategoriPage(); break;
      case 'havuz-spa': page = const HavuzSpaKategoriPage(); break;
      case 'iklimlendirme': page = const IsitmaSogutmaKategoriPage(); break;
      case 'seramik-fayans': page = const SeramikFayansKategoriPage(); break;
      case 'yalitim-izolasyon': page = const YalitimIzolasyonKategoriPage(); break;
      case 'yenilenebilir-enerji': page = const YenilenebilirEnerjiKategoriPage(); break;
      case 'cam-aluminyum': page = const CamAluminyumKategoriPage(); break;
      case 'kapi-kilit': page = const KapiKilitKategoriPage(); break;
      case 'guvenlik-yangin-zayif-akim': page = const GuvenlikKategoriPage(); break;
      case 'asansor-yuruyen-merdiven': page = const AsansorKategoriPage(); break;
    }
    if (page != null) Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
  }
  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const Scaffold(body: SizedBox.shrink());
    return LayoutBuilder(builder: (context, constraints) { final w = constraints.maxWidth; return _buildMainContent(context, isMobile: w < 600, isTablet: w >= 600 && w < 1100, isDesktop: w >= 1100); });
  }
  Widget _buildMainContent(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus}),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(children: [
            _buildHeader(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildHero(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildHugMarketBanner(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildCozumOrtaklarimiz(isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildTrustBar(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildHowItWorks(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildCanliIlanlarSection(isMobile: isMobile, isTablet: isTablet),
            _buildHugProjeIlanlariSection(isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildHizmetlerimizSection(isMobile: isMobile, isTablet: isTablet),
            _buildFooter(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop)
          ]),
        ),
      ),
    );
  }
  Widget _buildHeader(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final menuItems = [
      {"title": "Nasıl Çalışır", "page": const NasilCalisirPage()},
      {"title": "AI Fiyat Tahmini", "page": const HomePageAI()},
      {"title": "Hakkımızda", "page": const BizKimizPage()},
      {"title": "İletişim", "page": const DestekIletisimPage()},
      {"title": "HUG PROJE", "page": const HugProHomePage(), "isPro": true},
      {"title": "HUG MARKET", "page": const HugMarketHomepage(), "isMarket": true},
    ];
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    final logoH = isMobile ? 48.0 : isTablet ? 64.0 : 88.0;
    Widget buildMenuItem(Map<String, dynamic> item) {
      final isPro = item['isPro'] == true;
      final isMarket = item['isMarket'] == true;
      if (isPro) {
        return InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => item['page'] as Widget)), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), decoration: BoxDecoration(color: const Color(0xFF0A0A0A), borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.7), width: 0.9)), child: Column(mainAxisSize: MainAxisSize.min, children: [Text("HUG", style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w300, letterSpacing: 3)), Container(height: 1, width: 38, color: const Color(0xFFD4AF37), margin: const EdgeInsets.symmetric(vertical: 2)), Text("PROJE", style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w300, letterSpacing: 2.5))])));
      }
      if (isMarket) { return InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => item['page'] as Widget)), child: Text("HUG MARKET", style: GoogleFonts.poppins(fontSize: isMobile ? 13 : isTablet ? 13.5 : 15.5, fontWeight: FontWeight.w800, color: const Color(0xFFDC143C)))); }
      return InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => item['page'] as Widget)), child: Text(item['title'] as String, style: GoogleFonts.poppins(fontSize: isMobile ? 13 : isTablet ? 13.5 : 15.5, fontWeight: FontWeight.w500, color: Colors.black87)));
    }
    if (isMobile) {
      return Padding(padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12), child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Image.asset('assets/web_logo.png', height: logoH),
          _currentUser == null ? Row(mainAxisSize: MainAxisSize.min, children: [ElevatedButton(onPressed: () => _showSelectionDialog(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)), child: const Text("Üye Ol", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))), const SizedBox(width: 8), ElevatedButton(onPressed: () => _showSelectionDialog(context, false), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC143C), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)), child: const Text("GİRİŞ", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)))]) : Row(mainAxisSize: MainAxisSize.min, children: [if (_isAdminCached) IconButton(tooltip: "Admin Panel", icon: const Icon(Icons.admin_panel_settings, color: Color(0xFFFF7A00), size: 26), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard()))), ElevatedButton(onPressed: _isProfileLoading ? null : () async { setState(() => _isProfileLoading = true); bool adminMi = await _authService.isAdmin(); String? role = await _authService.getUserRole(); if (!mounted) return; setState(() => _isProfileLoading = false); if (adminMi) Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard())); else if (role == 'usta' || role == 'master') Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaProfilSayfasi())); else Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi())); }, style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)), child: const Text("Profilim", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)))])
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 8, alignment: WrapAlignment.center, children: menuItems.map((item) => buildMenuItem(item)).toList())
      ]));
    }
    return Padding(padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 16), child: Row(children: [
      Image.asset('assets/web_logo.png', height: logoH),
      SizedBox(width: isTablet ? 20 : 50),
      Expanded(child: Wrap(spacing: isTablet ? 16 : 28, runSpacing: 10, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: menuItems.map((item) => buildMenuItem(item)).toList())),
      const SizedBox(width: 20),
      _currentUser == null ? Row(mainAxisSize: MainAxisSize.min, children: [ElevatedButton(onPressed: () => _showSelectionDialog(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: const Text("Üye Ol", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), const SizedBox(width: 12), ElevatedButton(onPressed: () => _showSelectionDialog(context, false), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC143C), padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: const Text("GİRİŞ YAP", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))]) : Row(mainAxisSize: MainAxisSize.min, children: [if (_isAdminCached) Padding(padding: const EdgeInsets.only(right: 8), child: ElevatedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard())), icon: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 18), label: const Text("ADMİN", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF7A00), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)))), ElevatedButton(onPressed: _isProfileLoading ? null : () async { setState(() => _isProfileLoading = true); bool adminMi = await _authService.isAdmin(); String? role = await _authService.getUserRole(); if (!mounted) return; setState(() => _isProfileLoading = false); if (adminMi) Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard())); else if (role == 'usta' || role == 'master') Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaProfilSayfasi())); else Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi())); }, style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: _isProfileLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Profilim", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), const SizedBox(width: 12), OutlinedButton(onPressed: () async => await _authService.signOut(), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: const Text("Çıkış Yap", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))])
    ]));
  }
  Widget _buildHero(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    final titleSize = isMobile ? 32.0 : isTablet ? 42.0 : 62.0;
    final descSize = isMobile ? 14.0 : isTablet ? 16.0 : 20.0;
    final imgH = isMobile ? 280.0 : isTablet ? 420.0 : 600.0;
    final textColumn = Column(crossAxisAlignment: isMobile ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [const SizedBox(height: 12), RichText(textAlign: isMobile ? TextAlign.center : TextAlign.start, text: TextSpan(style: GoogleFonts.poppins(fontSize: titleSize, fontWeight: FontWeight.bold, height: 1.05), children: const [TextSpan(text: "Ustanızı ", style: TextStyle(color: Colors.black87)), TextSpan(text: "Dakikalar ", style: TextStyle(color: Color(0xFFDC143C))), TextSpan(text: "İçinde Bulun", style: TextStyle(color: Colors.black87))])), const SizedBox(height: 12), Text("Yapay zeka ile anında fiyat tahmini alın, doğrulanmış ustalardan teklifler alın ve işinizi güvenle tamamlayın.", textAlign: isMobile ? TextAlign.center : TextAlign.start, style: TextStyle(fontSize: descSize, height: 1.6, color: Colors.black87)), const SizedBox(height: 18), const InsaatRehberiSlider()]);
    final imageWidget = Image.asset('assets/usta.png', height: imgH, fit: BoxFit.contain, errorBuilder: (c, e, s) => Container(height: imgH, color: Colors.grey[100], child: const Center(child: Text("usta.png yüklenemedi"))));
    if (isDesktop) return Padding(padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 40), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Expanded(flex: 5, child: textColumn), const SizedBox(width: 60), Expanded(flex: 5, child: Align(alignment: Alignment.centerRight, child: imageWidget))]));
    return Padding(padding: EdgeInsets.fromLTRB(hPad, 0, hPad, isMobile ? 20 : 40), child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [textColumn, const SizedBox(height: 20), imageWidget]));
  }
  Widget _buildHugMarketBanner(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hMargin = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    void goToHugMarket() => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugMarketHomepage()));
    void goToHugPro() => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugProHomePage()));
    final hugProImage = ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/hug_pro/web_banner.webp', fit: BoxFit.contain, width: double.infinity, errorBuilder: (c, e, s) => Container(height: 240, color: Colors.grey[100], child: const Center(child: Icon(Icons.image_not_supported_outlined, color: Colors.grey, size: 40)))));
    final hugMarketImage = ClipRRect(borderRadius: BorderRadius.circular(12), child: Stack(children: [Image.asset('assets/hug_market/hugmarket.png', fit: BoxFit.contain, width: double.infinity, errorBuilder: (c, e, s) => Container(height: 240, color: Colors.grey[100], child: const Center(child: Icon(Icons.image_not_supported_outlined, color: Colors.grey, size: 40)))), Positioned(top: 10, right: 10, child: InkWell(onTap: goToHugMarket, borderRadius: BorderRadius.circular(20), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7), decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(20)), child: Text("Marketi Keşfet →", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)))))]));
    final bannerInner = Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE5E7EB), width: 1.5)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE5E7EB), width: 1)), child: Text("HUG EKOSİSTEMİ", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: const Color(0xFF6B7280)))), const SizedBox(height: 10), isMobile ? Column(children: [InkWell(onTap: goToHugPro, borderRadius: BorderRadius.circular(12), child: hugProImage), const SizedBox(height: 12), InkWell(onTap: goToHugMarket, borderRadius: BorderRadius.circular(12), child: hugMarketImage)]) : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Padding(padding: const EdgeInsets.only(right: 6), child: InkWell(onTap: goToHugPro, borderRadius: BorderRadius.circular(12), child: hugProImage))), Expanded(child: Padding(padding: const EdgeInsets.only(left: 6), child: InkWell(onTap: goToHugMarket, borderRadius: BorderRadius.circular(12), child: hugMarketImage)))])])));
    return Container(margin: EdgeInsets.fromLTRB(hMargin, 0, hMargin, 20), child: bannerInner);
  }
  Widget _buildCozumOrtaklarimiz({required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hMargin = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('hug_market_bannerlar').where('aktif', isEqualTo: true).snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final docs = snap.data!.docs.where((doc) {
          final d = doc.data() as Map<String, dynamic>;
          final yer = (d['gosterimYeri'] ?? '').toString();
          return yer.isEmpty || yer == 'ana_sayfa' || yer == 'ikisi';
        }).toList();
        docs.sort((a, b) {
          final da = a.data() as Map<String, dynamic>;
          final db = b.data() as Map<String, dynamic>;
          final sa = (da['sira'] as num? ?? 999).toInt();
          final sb = (db['sira'] as num? ?? 999).toInt();
          return sa.compareTo(sb);
        });
        if (docs.isEmpty) return const SizedBox.shrink();
        return Container(
          margin: EdgeInsets.fromLTRB(hMargin, 0, hMargin, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: double.infinity,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFB91C1C),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [BoxShadow(color: const Color(0xFFB91C1C).withOpacity(0.18), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                child: Center(
                  child: Text(
                    'ÇÖZÜM ORTAKLARIMIZ',
                    style: GoogleFonts.poppins(color: const Color(0xFF0A0A0A), fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.0),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: isMobile ? 2 : isTablet ? 3 : 4, childAspectRatio: 1.4, crossAxisSpacing: 14, mainAxisSpacing: 14),
                itemCount: docs.length,
                itemBuilder: (_, i) {
                  final d = docs[i].data() as Map<String, dynamic>;
                  final slug = (d['kategori'] ?? docs[i].id).toString();
                  final altBaslik = (d['altBaslik'] ?? '').toString();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 20,
                        child: Center(child: Text(altBaslik, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A)))),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: InkWell(
                          onTap: () => _goKategoriSlug(slug),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
                            clipBehavior: Clip.antiAlias,
                            child: Image.network(
                              (d['imageUrl'] ?? '').toString(),
                              fit: BoxFit.contain,
                              width: double.infinity,
                              height: double.infinity,
                              errorBuilder: (c, e, s) => Container(color: Colors.white, child: Center(child: Text((d['firma'] ?? '').toString(), style: GoogleFonts.poppins(fontSize: 11)))),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
  Widget _buildTrustBar(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hMargin = isMobile ? 16.0 : isTablet ? 24.0 : 80.0; final hPad = isMobile ? 16.0 : 40.0;
    return Container(margin: EdgeInsets.fromLTRB(hMargin, 0, hMargin, 20), padding: EdgeInsets.symmetric(vertical: 24, horizontal: hPad), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 25)]), child: Wrap(spacing: isMobile ? 20 : 40, runSpacing: 20, alignment: WrapAlignment.spaceAround, children: const [_IconText(icon: Icons.lock, title: "SSL Güvenli Ödeme\n256-bit şifreleme"), _IconText(icon: Icons.verified_user, title: "Doğrulanmış Ustalar\nKimlik doğrulaması yapılmış"), _IconText(icon: Icons.access_time_filled, title: "7/24 Acil Usta\nHer zaman yanınızdayız"), _IconText(icon: Icons.auto_awesome, title: "AI Fiyat Tahmini\nYüksek doğruluk oranı")]));
  }
  Widget _buildHowItWorks(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    return Padding(padding: EdgeInsets.fromLTRB(hPad, isMobile ? 20 : 40, hPad, isMobile ? 30 : 60), child: Column(children: [Text("Nasıl Çalışır?", style: GoogleFonts.poppins(fontSize: isMobile ? 26 : 36, fontWeight: FontWeight.bold)), const SizedBox(height: 32), Wrap(spacing: isMobile ? 20 : 50, runSpacing: 30, alignment: WrapAlignment.center, children: const [_Step(num: "1", title: "İlanını Oluştur", subtitle: "İhtiyacını detaylı anlat"), _Step(num: "2", title: "AI Fiyat Tahmini Al", subtitle: "Anında fiyat aralığı gör"), _Step(num: "3", title: "Teklifleri Karşılaştır", subtitle: "Doğrulanmış ustalardan teklifler"), _Step(num: "4", title: "Ustanı Seç", subtitle: "Güvenle işi tamamla")])]));
  }
  Widget _buildCanliIlanlarSection({required bool isMobile, required bool isTablet}) {
    return Padding(padding: EdgeInsets.symmetric(vertical: isMobile ? 20 : 40), child: Column(children: [Text("Canlı İlanlar", style: GoogleFonts.poppins(fontSize: isMobile ? 26 : 36, fontWeight: FontWeight.bold)), const SizedBox(height: 8), TextButton.icon(onPressed: _requestPreciseLocation, icon: const Icon(Icons.my_location, size: 18, color: Color(0xFFDC143C)), label: Text("Konumumu hassaslaştır", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFFDC143C)))), const SizedBox(height: 16), _isLocationLoading ? const Center(child: CircularProgressIndicator()) : _lat == null || _lng == null ? const IlanAkisiSlider() : IlanAkisiSlider(ustaLat: _lat!, ustaLng: _lng!)]));
  }
  Widget _buildHugProjeIlanlariSection({required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    return Container(color: const Color(0xFFFAF8F5), padding: EdgeInsets.symmetric(vertical: isMobile ? 24 : 48), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: EdgeInsets.symmetric(horizontal: hPad), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Row(children: [Container(width: 28, height: 1, color: const Color(0xFFC8A45D)), const SizedBox(width: 10), Text("HUG PROJE İLANLARI", style: GoogleFonts.poppins(fontSize: isMobile ? 20 : 28, fontWeight: FontWeight.bold, letterSpacing: -0.3))]), Row(children: [Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFC8A45D), borderRadius: BorderRadius.circular(4)), child: Text("YENİ", style: GoogleFonts.poppins(fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1, color: const Color(0xFF0B0B0B)))), const SizedBox(width: 10), InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugProHomePage())), child: Text("Tümünü Gör →", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFFC8A45D))))])])), const SizedBox(height: 8), Padding(padding: EdgeInsets.symmetric(horizontal: hPad), child: Text("Büyük ölçekli projeler, teknik danışmanlık ve profesyonel çözümler", style: GoogleFonts.poppins(fontSize: 13, color: Colors.black54))), const SizedBox(height: 24), ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad}), child: const HugProjeIlanlari())]));
  }
  Widget _buildHizmetlerimizSection({required bool isMobile, required bool isTablet}) {
    return Padding(padding: EdgeInsets.symmetric(vertical: isMobile ? 20 : 40), child: Column(children: [Text("Hizmetlerimiz", style: GoogleFonts.poppins(fontSize: isMobile ? 26 : 36, fontWeight: FontWeight.bold)), const SizedBox(height: 32), const HizmetlerSlider()]));
  }
  Widget _buildFooter(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    final firmaColumn = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(FIRMA_UNVANI, style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text("Adres: $FIRMA_ADRES", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)), Text("Tel: $FIRMA_TELEFON | Mail: $FIRMA_MAIL", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)), Text("$FIRMA_VERGI_DAIRESI V.D. - VKN: $FIRMA_VERGI_NO", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)), const SizedBox(height: 4), Text("D-U-N-S® Registered Business Identifier: $FIRMA_DUNS", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.w600))]);
    final odemeColumn = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text("GÜVENLİ ÖDEME", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [_payImage('assets/visa.png'), _payImage('assets/master.png'), _payImage('assets/troy.png'), _payImage('assets/iyzico.png'), _payImage('assets/3D_secure.png', height: 50)]), const SizedBox(height: 8), Text("Tüm ödemeler 256 Bit SSL şifreleme ve 3D Secure doğrulaması ile güvenle gerçekleştirilir.", style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 10))]);
    final sozlesmeColumn = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text("SÖZLEŞMELER", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)), const SizedBox(height: 8), _buildFooterLink(context, "Gizlilik Politikası", "gizlilik_politikasi"), _buildFooterLink(context, "Mesafeli Satış", "mesafeli_satis"), _buildFooterLink(context, "Kullanım Koşulları", "kullanim_kosullari"), _buildFooterLink(context, "İptal ve İade", "iptal_iade")]);
    final content = isDesktop ? Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(flex: 3, child: firmaColumn), const SizedBox(width: 20), Expanded(flex: 3, child: odemeColumn), const SizedBox(width: 20), Expanded(flex: 2, child: sozlesmeColumn)]) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [firmaColumn, const SizedBox(height: 20), odemeColumn, const SizedBox(height: 20), sozlesmeColumn]);
    return Container(width: double.infinity, color: const Color(0xFF1A1A1A), padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 32), child: Column(children: [content, const SizedBox(height: 24), const Divider(color: Color(0xFF444444)), const SizedBox(height: 16), Center(child: Text("© ${DateTime.now().year} $FIRMA_UNVANI. Tüm hakları saklıdır.", style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 12)))]));
  }
  Widget _payImage(String path, {double height = 35}) { return Image.asset(path, height: height, errorBuilder: (c, e, s) => _buildLogoPlaceholder(path.split('/').last.split('.').first.toUpperCase())); }
  Widget _buildLogoPlaceholder(String text) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.grey[800], borderRadius: BorderRadius.circular(4)), child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 10)));
  Widget _buildFooterLink(BuildContext context, String text, String documentId) => Padding(padding: const EdgeInsets.only(bottom: 4), child: InkWell(onTap: () => showSozlesmeDialog(context, documentId, text), child: Text(text, style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12, decoration: TextDecoration.underline))));
  void _showSelectionDialog(BuildContext context, bool isRegister) {
    showDialog(context: context, builder: (context) => AlertDialog(
        title: Text(isRegister ? "Üyelik Tipi Seçin" : "Giriş Tipi Seçin"),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: const Text("Usta Olarak"), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => isRegister ? UstaKayitEkrani() : UstaGirisEkrani())); }),
          ListTile(title: const Text("Müşteri Olarak"), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => isRegister ? MusteriKayitEkrani() : MusteriGirisEkrani())); }),
          const Divider(),
          ListTile(leading: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0xFF0B0B0B), borderRadius: BorderRadius.circular(4)), child: const Text("HUG", style: TextStyle(color: Color(0xFFC8A45D), fontSize: 10, fontWeight: FontWeight.bold))), title: const Text("Profesyonel Olarak", style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text("Pro İşlemleri - Giriş / Kayıt", style: TextStyle(fontSize: 11)), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const ProIslemleriWebScreen())); }),
        ])));
  }
}
class _IconText extends StatelessWidget {
  final IconData icon; final String title; const _IconText({required this.icon, required this.title});
  @override Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: const Color(0xFFDC143C), size: 34), const SizedBox(width: 14), Text(title, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, height: 1.3))]);
}
class _Step extends StatelessWidget {
  final String num, title, subtitle; const _Step({required this.num, required this.title, this.subtitle = ""});
  @override Widget build(BuildContext context) => SizedBox(width: 200, child: Column(children: [CircleAvatar(radius: 32, backgroundColor: const Color(0xFFDC143C), child: Text(num, style: const TextStyle(fontSize: 26, color: Colors.white, fontWeight: FontWeight.bold))), const SizedBox(height: 16), Text(title, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)), if (subtitle.isNotEmpty) Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 14))]));
}