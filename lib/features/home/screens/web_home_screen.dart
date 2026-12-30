import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ustam_gelsin/core/services/auth_service.dart';
import 'package:ustam_gelsin/web_dosyalari/musteri_kayit_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/usta_kayit_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/musteri_giris_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/usta_giris_ekrani.dart';
import 'package:ustam_gelsin/web_dosyalari/pro_islemleri_web.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_web_sayfam.dart';
import 'package:ustam_gelsin/features/musteri/screens/musteri_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/home/widgets/ilan_akisi_slider.dart';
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
  String? _userRole;
  String? _userName;
  String? _webUrl;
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
      if (user != null) { _checkAdminStatus(); _loadUserInfo(user); } else { if (mounted) setState(() { _isAdminCached = false; _userRole = null; _userName = null; _webUrl = null; }); }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeLocation());
  }
  Future<void> _checkAdminStatus() async { bool adminMi = await _authService.isAdmin(); if (mounted) setState(() => _isAdminCached = adminMi); }
  Future<void> _loadUserInfo(User user) async {
    String? role = await _authService.getUserRole();
    String? name = user.displayName;
    String? webUrl;
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final d = doc.data();
      if (d != null) {
        if (name == null || name.trim().isEmpty) name = (d['adSoyad'] ?? d['displayName'] ?? d['name'] ?? d['ad'] ?? d['fullName'])?.toString();
        webUrl = d['webUrl']?.toString();
      }
    } catch (_) {}
    if (mounted) setState(() { _userRole = role; _userName = name; _webUrl = webUrl; });
  }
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
  Future<void> _goProfile() async {
    setState(() => _isProfileLoading = true);
    bool adminMi = await _authService.isAdmin();
    String? role = await _authService.getUserRole();
    if (!mounted) return;
    setState(() => _isProfileLoading = false);
    if (adminMi) Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard()));
    else if (role == 'usta' || role == 'master') Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaProfilSayfasi()));
    else Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi()));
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
            _currentUser == null
                ? _buildGirisKartlari(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop)
                : _buildKullaniciPaneli(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildMarketVeOrtaklar(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildCanliIlanlarSection(isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildHugProjeIlanlariSection(isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop),
            _buildFooter(context, isMobile: isMobile, isTablet: isTablet, isDesktop: isDesktop)
          ]),
        ),
      ),
    );
  }
  Widget _buildHeader(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final menuItems = <Map<String, dynamic>>[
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
          InkWell(onTap: () => launchUrl(Uri.parse('https://hemenustamgelsin.com'), webOnlyWindowName: '_self'), child: Image.asset('assets/web_logo.png', height: logoH, fit: BoxFit.contain)),
          _currentUser == null
              ? Row(mainAxisSize: MainAxisSize.min, children: [ElevatedButton(onPressed: () => _showSelectionDialog(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)), child: const Text("Üye Ol", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))), const SizedBox(width: 6), ElevatedButton(onPressed: () => _showSelectionDialog(context, false), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC143C), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)), child: const Text("GİRİŞ", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)))])
              : Row(mainAxisSize: MainAxisSize.min, children: [if (_isAdminCached) IconButton(tooltip: "Admin Panel", icon: const Icon(Icons.admin_panel_settings, color: Color(0xFFFF7A00), size: 26), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard()))), ElevatedButton(onPressed: _isProfileLoading ? null : _goProfile, style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10)), child: const Text("Profilim", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)))]),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 16, runSpacing: 10, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: menuItems.map((item) => buildMenuItem(item)).toList()),
      ]));
    }
    return Padding(padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 16), child: Row(children: [
      InkWell(onTap: () => launchUrl(Uri.parse('https://hemenustamgelsin.com'), webOnlyWindowName: '_self'), child: Image.asset('assets/web_logo.png', height: logoH, fit: BoxFit.contain)),
      SizedBox(width: isTablet ? 20 : 50),
      Expanded(child: Wrap(spacing: isTablet ? 16 : 28, runSpacing: 10, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: menuItems.map((item) => buildMenuItem(item)).toList())),
      const SizedBox(width: 20),
      _currentUser == null ? Row(mainAxisSize: MainAxisSize.min, children: [ElevatedButton(onPressed: () => _showSelectionDialog(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: const Text("Üye Ol", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), const SizedBox(width: 12), ElevatedButton(onPressed: () => _showSelectionDialog(context, false), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC143C), padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: const Text("GİRİŞ YAP", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))]) : Row(mainAxisSize: MainAxisSize.min, children: [if (_isAdminCached) Padding(padding: const EdgeInsets.only(right: 8), child: ElevatedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard())), icon: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 18), label: const Text("ADMİN", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF7A00), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)))), ElevatedButton(onPressed: _isProfileLoading ? null : _goProfile, style: ElevatedButton.styleFrom(backgroundColor: Colors.black, padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: _isProfileLoading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Profilim", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), const SizedBox(width: 12), OutlinedButton(onPressed: () async => await _authService.signOut(), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)), child: const Text("Çıkış Yap", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)))])
    ]));
  }
  void _showRoleDialog(BuildContext context, String baslik, Widget giris, Widget kayit) {
    showDialog(context: context, builder: (c) => AlertDialog(
      title: Text(baslik),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.login), title: const Text("Giriş Yap"), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => giris)); }),
        ListTile(leading: const Icon(Icons.person_add_outlined), title: const Text("Kayıt Ol"), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => kayit)); }),
      ]),
    ));
  }
  Widget _buildGirisKartlari(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    final kartlar = [
      _girisKarti(resim: 'assets/yeni_giris/usta_giris.webp', onTap: () => _showRoleDialog(context, 'Usta', UstaGirisEkrani(), UstaKayitEkrani())),
      _girisKarti(resim: 'assets/yeni_giris/musteri_giris.webp', onTap: () => _showRoleDialog(context, 'Müşteri', MusteriGirisEkrani(), MusteriKayitEkrani())),
      _girisKarti(resim: 'assets/yeni_giris/hugpro_giris.webp', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProIslemleriWebScreen()))),
    ];
    return Padding(padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 32), child: Column(children: [
      Text('—  TÜRKİYE\'NİN DİJİTAL İNŞAAT EKOSİSTEMİ  —', textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: isMobile ? 11 : 13, fontWeight: FontWeight.w800, letterSpacing: 3, color: const Color(0xFFDC143C))),
      const SizedBox(height: 12),
      RichText(textAlign: TextAlign.center, text: TextSpan(style: GoogleFonts.poppins(fontSize: isMobile ? 28 : 42, fontWeight: FontWeight.bold, height: 1.1), children: const [TextSpan(text: 'Uygulamaya ', style: TextStyle(color: Colors.black87)), TextSpan(text: 'Hoş Geldiniz', style: TextStyle(color: Color(0xFFDC143C)))])),
      const SizedBox(height: 10),
      Text('Size uygun giriş seçeneğini belirleyin ve hemen başlayın.', textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: isMobile ? 13 : 15, color: Colors.black54)),
      const SizedBox(height: 28),
      isMobile
          ? Column(children: [kartlar[0], const SizedBox(height: 16), kartlar[1], const SizedBox(height: 16), kartlar[2]])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: kartlar[0]), const SizedBox(width: 20), Expanded(child: kartlar[1]), const SizedBox(width: 20), Expanded(child: kartlar[2])]),
    ]));
  }
  Widget _girisKarti({required String resim, required VoidCallback onTap}) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.10), blurRadius: 24, offset: const Offset(0, 10))]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: 0.89,
            child: Image.asset(resim, width: double.infinity, height: double.infinity, fit: BoxFit.fill, errorBuilder: (c, e, s) => Container(color: const Color(0xFF111111))),
          ),
        ),
      ),
    );
  }
  Widget _buildKullaniciPaneli(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    final role = (_userRole ?? '').toLowerCase();
    final isUsta = role == 'usta' || role == 'master';
    final isPro = role.contains('pro');
    final ad = (_userName != null && _userName!.trim().isNotEmpty) ? _userName!.trim() : 'Hoş Geldiniz';
    final List<Map<String, dynamic>> aksiyonlar = isPro
        ? [
      {'icon': Icons.apartment, 'baslik': 'Yeni Projeler', 'alt': 'Size uygun projeler', 'page': const HugProHomePage()},
      {'icon': Icons.description_outlined, 'baslik': 'Tekliflerim', 'alt': 'Verdiğiniz teklifler', 'page': const HugProHomePage()},
      {'icon': Icons.chat_bubble_outline, 'baslik': 'Mesajlar', 'alt': 'Okunmamış mesajlar', 'page': const HugProHomePage()},
      {'icon': Icons.verified, 'baslik': 'Profilim', 'alt': 'Firma bilgileriniz', 'page': const HugProHomePage()},
    ]
        : isUsta
        ? [
      {'icon': Icons.work_outline, 'baslik': 'Yeni İlanlar', 'alt': 'Size uygun işler', 'page': const UstaProfilSayfasi()},
      {'icon': Icons.description_outlined, 'baslik': 'Tekliflerim', 'alt': 'Verdiğiniz teklifler', 'page': const UstaProfilSayfasi()},
      {'icon': Icons.chat_bubble_outline, 'baslik': 'Mesajlar', 'alt': 'Okunmamış mesajlar', 'page': const UstaProfilSayfasi()},
      {'icon': Icons.account_balance_wallet_outlined, 'baslik': 'Bakiyem', 'alt': 'Cüzdanınız', 'page': const UstaProfilSayfasi()},
    ]
        : [
      {'icon': Icons.assignment_outlined, 'baslik': 'Aktif İlanlarım', 'alt': 'Devam eden işleriniz', 'page': const MusteriProfilSayfasi()},
      {'icon': Icons.local_offer_outlined, 'baslik': 'Gelen Teklifler', 'alt': 'Ustalardan teklifler', 'page': const MusteriProfilSayfasi()},
      {'icon': Icons.chat_bubble_outline, 'baslik': 'Mesajlar', 'alt': 'Okunmamış mesajlar', 'page': const MusteriProfilSayfasi()},
      {'icon': Icons.auto_awesome, 'baslik': 'AI Fiyat Tahmini', 'alt': 'Hemen hesaplayın', 'page': const HomePageAI()},
    ];
    final panelRenk = isPro ? const Color(0xFF0B0B0B) : Colors.white;
    final yaziRenk = isPro ? Colors.white : Colors.black87;
    final vurgu = isPro ? const Color(0xFFC8A45D) : const Color(0xFFDC143C);
    Widget aksiyonKart(Map<String, dynamic> a) => InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => a['page'] as Widget)),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: isPro ? const Color(0xFF161616) : const Color(0xFFF9FAFB), borderRadius: BorderRadius.circular(16), border: Border.all(color: isPro ? const Color(0xFFC8A45D).withOpacity(0.35) : const Color(0xFFE5E7EB))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: vurgu.withOpacity(0.10), borderRadius: BorderRadius.circular(12)), child: Icon(a['icon'] as IconData, color: vurgu, size: 23)),
          const SizedBox(height: 14),
          Text(a['baslik'] as String, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w800, color: yaziRenk)),
          const SizedBox(height: 3),
          Text(a['alt'] as String, style: GoogleFonts.poppins(fontSize: 12, color: isPro ? Colors.white60 : Colors.black54)),
        ]),
      ),
    );
    return Padding(padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 24), child: Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 18 : 32),
      decoration: BoxDecoration(color: panelRenk, borderRadius: BorderRadius.circular(20), border: Border.all(color: isPro ? const Color(0xFFC8A45D).withOpacity(0.5) : const Color(0xFFE5E7EB)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 20, offset: const Offset(0, 8))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (isPro) Text('HUG PRO', style: GoogleFonts.poppins(fontSize: 11, letterSpacing: 3, fontWeight: FontWeight.w800, color: const Color(0xFFC8A45D))),
        if (isPro) const SizedBox(height: 6),
        Text('Hoş Geldin, $ad', style: GoogleFonts.poppins(fontSize: isMobile ? 22 : 32, fontWeight: FontWeight.w800, color: yaziRenk)),
        const SizedBox(height: 4),
        Text(isPro ? 'Size uygun projeler ve teklifleriniz' : isUsta ? 'Bugün sana uygun yeni işler var' : 'İlanların ve gelen tekliflerin burada', style: GoogleFonts.poppins(fontSize: 13, color: isPro ? Colors.white70 : Colors.black54)),
        const SizedBox(height: 24),
        isMobile
            ? Wrap(spacing: 14, runSpacing: 14, children: aksiyonlar.map((a) => SizedBox(width: (MediaQuery.of(context).size.width - hPad * 2 - 50) / 2, child: aksiyonKart(a))).toList())
            : Row(children: [Expanded(child: aksiyonKart(aksiyonlar[0])), const SizedBox(width: 16), Expanded(child: aksiyonKart(aksiyonlar[1])), const SizedBox(width: 16), Expanded(child: aksiyonKart(aksiyonlar[2])), const SizedBox(width: 16), Expanded(child: aksiyonKart(aksiyonlar[3]))]),
        if (isUsta) const SizedBox(height: 20),
        if (isUsta) _buildWebSayfamBandi(context, ad, isMobile: isMobile),
      ]),
    ));
  }
  // --- WEB SAYFAM BANDI - SADECE USTA PANELINDE, 4 KUTUNUN ALTINDA ---
  Widget _buildWebSayfamBandi(BuildContext context, String ustaAdi, {required bool isMobile}) {
    final bool hazir = _webUrl != null && _webUrl!.trim().isNotEmpty;
    final String gosterim = hazir ? _webUrl!.replaceAll('https://', '').replaceAll('http://', '') : '';
    final paylasButonu = ElevatedButton.icon(
      onPressed: hazir ? () => Share.share("$ustaAdi - Web sayfam: $_webUrl", subject: "$ustaAdi Web Sayfası") : null,
      icon: const Icon(Icons.share, size: 18),
      label: const Text("Paylaş", style: TextStyle(fontWeight: FontWeight.bold)),
      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE30613), foregroundColor: Colors.white, disabledBackgroundColor: Colors.white24, disabledForegroundColor: Colors.white54, padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
    );
    final kopyalaButonu = OutlinedButton.icon(
      onPressed: hazir ? () async {
        await Clipboard.setData(ClipboardData(text: _webUrl!));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Link kopyalandı. İstediğiniz yere yapıştırabilirsiniz."), backgroundColor: Color(0xFF2DB34A), behavior: SnackBarBehavior.floating));
      } : null,
      icon: const Icon(Icons.copy, size: 18),
      label: const Text("Linki Kopyala", style: TextStyle(fontWeight: FontWeight.bold)),
      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, disabledForegroundColor: Colors.white38, side: BorderSide(color: hazir ? Colors.white54 : Colors.white24), padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    );
    final duzenleButonu = ElevatedButton.icon(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaWebSayfam())),
      icon: const Icon(Icons.edit_note, size: 20),
      label: const Text("Web Sayfamı Düzenle", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
      style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1A1A1A), Color(0xFF2B0A0D), Color(0xFF4A0E14)]),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFE30613), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.language, color: Colors.white, size: 22)),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("Size Özel Web Sayfanız", style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
            SizedBox(height: 2),
            Text("Müşterileriniz sizi bu adresten bulur, işlerinizi buradan görür.", style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.35)),
          ])),
        ]),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withOpacity(0.18))),
          child: Row(children: [
            const Icon(Icons.link, color: Color(0xFFFF5252), size: 18),
            const SizedBox(width: 10),
            Expanded(child: SelectableText(hazir ? gosterim : "Web sayfanız hazırlanıyor, kısa süre içinde burada görünecek.", style: TextStyle(color: hazir ? Colors.white : Colors.white60, fontSize: 13, fontWeight: FontWeight.w600))),
          ]),
        ),
        const SizedBox(height: 16),
        isMobile
            ? Column(children: [
          Row(children: [Expanded(child: paylasButonu), const SizedBox(width: 10), Expanded(child: kopyalaButonu)]),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: duzenleButonu),
        ])
            : Row(children: [Expanded(child: paylasButonu), const SizedBox(width: 10), Expanded(child: kopyalaButonu), const SizedBox(width: 10), Expanded(flex: 2, child: duzenleButonu)]),
      ]),
    );
  }
  Widget _buildMarketVeOrtaklar(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hMargin = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    void goToHugMarket() => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugMarketHomepage()));
    final solAlan = Stack(fit: StackFit.expand, children: [
      InkWell(onTap: goToHugMarket, child: Image.asset('assets/hug_market/hugmarket.webp', width: double.infinity, height: double.infinity, fit: BoxFit.fill, errorBuilder: (c, e, s) => const Center(child: Icon(Icons.image_not_supported_outlined, color: Colors.grey, size: 40)))),
      Positioned(right: 20, top: 20, child: ElevatedButton(onPressed: goToHugMarket, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC143C), padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0), child: Text('Marketi Keşfet  →', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)))),
    ]);
    final sagAlan = CozumOrtaklariSlider(onKategori: _goKategoriSlug, onReklam: goToHugMarket);
    return Container(
      margin: EdgeInsets.fromLTRB(hMargin, 0, hMargin, 24),
      height: isMobile ? null : 320,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE5E7EB), width: 1.5), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 8))]),
      clipBehavior: Clip.antiAlias,
      child: isMobile
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SizedBox(height: 340, child: solAlan), SizedBox(height: 260, child: sagAlan)])
          : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 11, child: solAlan), Expanded(flex: 9, child: sagAlan)]),
    );
  }
  Widget _buildCanliIlanlarSection({required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    return Padding(padding: EdgeInsets.symmetric(vertical: isMobile ? 20 : 36), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: EdgeInsets.symmetric(horizontal: hPad), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(children: [Container(width: 4, height: 30, decoration: BoxDecoration(color: const Color(0xFFDC143C), borderRadius: BorderRadius.circular(2))), const SizedBox(width: 12), Text("Yeni Gelen İlanlar", style: GoogleFonts.poppins(fontSize: isMobile ? 22 : 30, fontWeight: FontWeight.w800, color: Colors.black87))]),
        TextButton.icon(onPressed: _requestPreciseLocation, icon: const Icon(Icons.my_location, size: 17, color: Color(0xFFDC143C)), label: Text("Konumumu hassaslaştır", style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFFDC143C)))),
      ])),
      const SizedBox(height: 20),
      _isLocationLoading ? const Center(child: CircularProgressIndicator()) : _lat == null || _lng == null ? IlanAkisiSlider() : IlanAkisiSlider(ustaLat: _lat!, ustaLng: _lng!),
    ]));
  }
  Widget _buildHugProjeIlanlariSection({required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    return Container(color: const Color(0xFF0B0B0B), padding: EdgeInsets.symmetric(vertical: isMobile ? 24 : 48), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: EdgeInsets.symmetric(horizontal: hPad), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Row(children: [Container(width: 28, height: 1, color: const Color(0xFFC8A45D)), const SizedBox(width: 10), Text("HUG PROJE İLANLARI", style: GoogleFonts.poppins(fontSize: isMobile ? 20 : 28, fontWeight: FontWeight.bold, letterSpacing: -0.3, color: Colors.white))]), Row(children: [Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFC8A45D), borderRadius: BorderRadius.circular(4)), child: Text("YENİ", style: GoogleFonts.poppins(fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1, color: const Color(0xFF0B0B0B)))), const SizedBox(width: 10), InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugProHomePage())), child: Text("Tümünü Gör →", style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFFC8A45D))))])])), const SizedBox(height: 8), Padding(padding: EdgeInsets.symmetric(horizontal: hPad), child: Text("Büyük ölçekli projeler, teknik danışmanlık ve profesyonel çözümler", style: GoogleFonts.poppins(fontSize: 13, color: Colors.white60))), const SizedBox(height: 24), ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad}), child: HugProjeIlanlari())]));
  }
  Widget _buildFooter(BuildContext context, {required bool isMobile, required bool isTablet, required bool isDesktop}) {
    final hPad = isMobile ? 16.0 : isTablet ? 24.0 : 80.0;
    final firmaColumn = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(FIRMA_UNVANI, style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text("Adres: $FIRMA_ADRES", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)), Text("Tel: $FIRMA_TELEFON | Mail: $FIRMA_MAIL", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)), Text("$FIRMA_VERGI_DAIRESI V.D. - VKN: $FIRMA_VERGI_NO", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)), const SizedBox(height: 4), Text("D-U-N-S® Registered Business Identifier: $FIRMA_DUNS", style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.w600))]);
    final odemeColumn = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text("GÜVENLİ ÖDEME", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [_payImage('assets/【entity-visa¦canonical_name=Visa】.png'), _payImage('assets/master.png'), _payImage('assets/troy.png'), _payImage('assets/iyzico.png'), _payImage('assets/3D_secure.png', height: 50)]), const SizedBox(height: 8), Text("Tüm ödemeler 256 Bit SSL şifreleme ve 3D Secure doğrulaması ile güvenle gerçekleştirilir.", style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 10))]);
    final sozlesmeColumn = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text("SÖZLEŞMELER", style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)), const SizedBox(height: 8), _buildFooterLink(context, "Gizlilik Politikası", "gizlilik_politikasi"), _buildFooterLink(context, "Mesafeli Satış", "mesafeli_satis"), _buildFooterLink(context, "Kullanım Koşulları", "kullanim_kosullari"), _buildFooterLink(context, "İptal ve İade", "iptal_iade")]);
    final content = isDesktop ? Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(flex: 3, child: firmaColumn), const SizedBox(width: 20), Expanded(flex: 3, child: odemeColumn), const SizedBox(width: 20), Expanded(flex: 2, child: sozlesmeColumn)]) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [firmaColumn, const SizedBox(height: 20), odemeColumn, const SizedBox(height: 20), sozlesmeColumn]);
    return Container(width: double.infinity, color: const Color(0xFF1A1A1A), padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 32), child: Column(children: [content, const SizedBox(height: 24), const Divider(color: Color(0xFF444444)), const SizedBox(height: 16), Center(child: Text("© ${DateTime.now().year} $FIRMA_UNVANI. Tüm hakları saklıdır.", style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 12)))]));
  }
  Widget _payImage(String path, {double height = 35}) { return Image.asset(path, height: height, fit: BoxFit.contain, errorBuilder: (c, e, s) => _buildLogoPlaceholder(path.split('/').last.split('.').first.toUpperCase())); }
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

class CozumOrtaklariSlider extends StatefulWidget {
  final void Function(String slug) onKategori;
  final VoidCallback onReklam;
  const CozumOrtaklariSlider({super.key, required this.onKategori, required this.onReklam});
  @override State<CozumOrtaklariSlider> createState() => _CozumOrtaklariSliderState();
}

class _CozumOrtaklariSliderState extends State<CozumOrtaklariSlider> {
  int _sayfa = 0;
  int _toplam = 1;
  Timer? _timer;
  final Set<String> _yuklenenler = {};
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _toplam < 2) return;
      setState(() => _sayfa = (_sayfa + 1) % _toplam);
    });
  }
  @override
  void dispose() { _timer?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(child: StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('hug_market_bannerlar').where('aktif', isEqualTo: true).snapshots(),
      builder: (context, snap) {
        final docs = <QueryDocumentSnapshot>[];
        if (snap.hasData) {
          docs.addAll(snap.data!.docs.where((doc) {
            final d = doc.data() as Map<String, dynamic>;
            final yer = (d['gosterimYeri'] ?? '').toString();
            return yer.isEmpty || yer == 'ana_sayfa' || yer == 'ikisi';
          }));
          docs.sort((a, b) {
            final da = a.data() as Map<String, dynamic>;
            final db = b.data() as Map<String, dynamic>;
            return (da['sira'] as num? ?? 999).toInt().compareTo((db['sira'] as num? ?? 999).toInt());
          });
          for (final doc in docs) {
            final url = ((doc.data() as Map<String, dynamic>)['imageUrl'] ?? '').toString();
            if (url.isNotEmpty && !_yuklenenler.contains(url)) {
              _yuklenenler.add(url);
              precacheImage(NetworkImage(url), context);
            }
          }
        }
        _toplam = docs.length + 1;
        if (_sayfa >= _toplam) _sayfa = 0;
        final i = _sayfa;
        Widget icerik;
        if (i == docs.length) {
          icerik = InkWell(
            key: const ValueKey('reklam'),
            onTap: widget.onReklam,
            child: Container(
              width: double.infinity, height: double.infinity,
              color: const Color(0xFF0B0B0B),
              padding: const EdgeInsets.all(28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('ÇÖZÜM ORTAKLARIMIZ', style: GoogleFonts.poppins(fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w800, color: const Color(0xFFDC143C))),
                const SizedBox(height: 10),
                Text('Çözüm Ortağımız Olun', style: GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(height: 8),
                Text('Ürünlerinizi HUG Market üzerinden Türkiye geneline ulaştırın.', style: GoogleFonts.poppins(fontSize: 13, height: 1.5, color: Colors.white70)),
                const SizedBox(height: 18),
                Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), decoration: BoxDecoration(color: const Color(0xFFDC143C), borderRadius: BorderRadius.circular(12)), child: Text('Hemen Başvur  →', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13))),
              ]),
            ),
          );
        } else {
          final d = docs[i].data() as Map<String, dynamic>;
          final slug = (d['kategori'] ?? docs[i].id).toString();
          icerik = InkWell(
            key: ValueKey(docs[i].id),
            onTap: () => widget.onKategori(slug),
            child: Container(color: Colors.white, width: double.infinity, height: double.infinity, padding: const EdgeInsets.fromLTRB(32, 48, 32, 36), child: Image.network((d['imageUrl'] ?? '').toString(), width: double.infinity, height: double.infinity, fit: BoxFit.contain, alignment: Alignment.center, gaplessPlayback: true, errorBuilder: (c, e, s) => Center(child: Text((d['firma'] ?? '').toString(), style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700))))),
          );
        }
        return Stack(fit: StackFit.expand, children: [
          AnimatedSwitcher(duration: const Duration(milliseconds: 600), switchInCurve: Curves.easeInOut, switchOutCurve: Curves.easeInOut, child: icerik),
          Positioned(top: 14, left: 14, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: Colors.black.withOpacity(0.75), borderRadius: BorderRadius.circular(20)), child: Text('ÇÖZÜM ORTAKLARIMIZ', style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)))),
          Positioned(bottom: 14, left: 0, right: 0, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(_toplam, (j) => GestureDetector(onTap: () => setState(() => _sayfa = j), child: Container(width: _sayfa == j ? 22 : 8, height: 8, margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(color: _sayfa == j ? const Color(0xFFDC143C) : Colors.black.withOpacity(0.25), borderRadius: BorderRadius.circular(4))))))),
        ]);
      },
    ));
  }
}