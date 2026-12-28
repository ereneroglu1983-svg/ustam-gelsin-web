import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:ustam_gelsin/core/theme/app_theme.dart';
import 'package:ustam_gelsin/features/musteri/screens/musteri_auth_page.dart';
import 'package:ustam_gelsin/features/musteri/screens/musteri_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_auth_page.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/home/screens/home_page_ai.dart';
import 'package:ustam_gelsin/features/home/widgets/hizmetler_slider.dart';
import 'package:ustam_gelsin/features/home/widgets/ilan_akisi_slider.dart';
import 'package:ustam_gelsin/features/home/widgets/insaat_rehberi_slider.dart';
import 'package:ustam_gelsin/features/hug_market/hug_market_homepage_app.dart';
import 'package:ustam_gelsin/features/hug_pro/hug_pro_home.dart';
import 'package:ustam_gelsin/features/hug_pro/screens/pro_login.dart';
import 'package:ustam_gelsin/features/hug_pro/screens/pro_register.dart';
import 'package:ustam_gelsin/features/hug_pro/screens/pro_islemleri.dart';
import 'web_home_screen.dart';
import 'nasil_calisir.dart';
import 'destek_iletisim.dart';
import 'insaat_rehberi.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../admin/screens/admin_dashboard.dart';
import 'hug_proje_ilanlari.dart';
import 'package:ustam_gelsin/features/hug_pro/pro_profil.dart';
import 'package:ustam_gelsin/features/hug_market/kategoriler/kategori_genel.dart';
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

String _normalizeRole(String? role) {
  if (role == null) return 'musteri';
  if (role == 'customer') return 'musteri';
  if (role == 'pro' || role == 'professional' || role == 'profesyonel' || role == 'PRO' || role == 'PROFESYONEL') return 'pro';
  if (role == 'musteri' || role == 'usta' || role == 'admin' || role == 'pro') return role;
  return 'musteri';
}

Future<void> showSozlesmeDialog(BuildContext context, String documentId, String defaultBaslik) async {
  showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
  try {
    final doc = await FirebaseFirestore.instance.collection('config').doc(documentId).get();
    if(context.mounted) Navigator.pop(context);
    if (!doc.exists) {
      if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sözleşme bulunamadı')));
      return;
    }
    final data = doc.data()!;
    final String baslik = data['baslik']?? defaultBaslik;
    final String metin = data['metin']?? 'İçerik yüklenemedi.';
    if(!context.mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(baslik, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.6,
          child: SingleChildScrollView(child: Text(metin)),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat'))],
      ),
    );
  } catch (e) {
    if(context.mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
    }
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  double _lat = 0.0;
  double _lng = 0.0;
  bool _konumYukleniyor = true;
  User? _currentUser;
  String? _userRole;
  bool _roleYukleniyor = true;

  static const String FIRMA_UNVANI = "Hemen Ustam Gelsin";
  static const String FIRMA_ADRES = "Sağlık Mh. Kurudere Cd. No:76/9 Salihli - MANİSA";
  static const String FIRMA_TELEFON = "0532 163 59 66";
  static const String FIRMA_MAIL = "hemenustamgelsin@gmail.com";
  static const String FIRMA_VERGI_DAIRESI = "Salihli";
  static const String FIRMA_VERGI_NO = "3650145075";

  final ChromeSafariBrowser _browser = ChromeSafariBrowser();

  @override
  void initState() {
    super.initState();
    _konumuBelirle();
    _authDinle();
  }

  void _authDinle() {
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (mounted) setState(() { _currentUser = user; _roleYukleniyor = true; });
      if (user == null) {
        if (mounted) setState(() { _userRole = null; _roleYukleniyor = false; });
        return;
      }
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (doc.exists) {
          final role = _normalizeRole(doc.data()?['role'] as String?);
          if (role == 'admin' && mounted) {
            setState(() { _userRole = 'admin'; _roleYukleniyor = false; });
            return;
          }
        }
        final proDoc = await FirebaseFirestore.instance.collection('users_pro').doc(user.uid).get();
        if (proDoc.exists && mounted) {
          setState(() { _userRole = 'pro'; _roleYukleniyor = false; });
          return;
        }
        if (doc.exists && mounted) {
          setState(() {
            _userRole = _normalizeRole(doc.data()?['role'] as String?);
            _roleYukleniyor = false;
          });
          return;
        }
        if (mounted) setState(() { _userRole = null; _roleYukleniyor = false; });
      } catch (e) {
        if (mounted) setState(() => _roleYukleniyor = false);
      }
    });
  }

  void _handleProfilIcon() {
    if (_currentUser == null) return;
    final r = _normalizeRole(_userRole);
    if (r == 'usta') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaProfilSayfasi()));
    } else if (r == 'pro') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const ProProfilScreen()));
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi()));
    }
  }

  void _handleMusteriAction() {
    if (_currentUser == null) {
      Navigator.push(context, MaterialPageRoute(builder: (context) => const CustomerAuthPage(role: "customer")));
      return;
    }
    if (_normalizeRole(_userRole) == 'usta') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bu alan sadece müşteriler içindir.')));
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (context) => const MusteriProfilSayfasi()));
  }

  void _handleUstaAction() {
    if (_currentUser == null) {
      Navigator.push(context, MaterialPageRoute(builder: (context) => const UstaAuthPage(role: "usta")));
      return;
    }
    if (_normalizeRole(_userRole) == 'musteri') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bu alan sadece ustalar içindir.')));
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (context) => const UstaProfilSayfasi()));
  }

  Future<void> _konumuBelirle() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
        Position position = await Geolocator.getCurrentPosition();
        if (mounted) {
          setState(() {
            _lat = position.latitude;
            _lng = position.longitude;
            _konumYukleniyor = false;
          });
        }
      } else {
        if (mounted) setState(() => _konumYukleniyor = false);
      }
    } catch (e) {
      if (mounted) setState(() => _konumYukleniyor = false);
    }
  }

  Future<void> _launchURL(String urlString) async {
    try {
      await _browser.open(
        url: WebUri(urlString.trim()),
        options: ChromeSafariBrowserClassOptions(
          android: AndroidChromeCustomTabsOptions(isSingleInstance: false, isTrustedWebActivity: false),
        ),
      );
    } catch (e) {
      debugPrint("Link açılırken hata: $e");
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => InAppWebViewPage(url: urlString.trim())),
      );
    }
  }

  // TEK KAPI: Kategori her yerden KategoriGenelPage ile acilir.
  // O kategoride aktif urun varsa urun sayfasi, yoksa fallback eski reklamli sayfa.
  // Kategori munhasir: EGELAM = iklimlendirme, DYO = boya-dekorasyon.
  void _goKategoriSlug(String slug) {
    Widget? fallback;
    String baslik = '';
    switch (slug) {
      case 'banyo-mutfak': baslik = 'Banyo & Mutfak'; fallback = const MutfakBanyoKategoriPage(); break;
      case 'temizlik': baslik = 'Temizlik'; fallback = const TemizlikKategoriPage(); break;
      case 'elektrik': baslik = 'Elektrik'; fallback = const ElektrikKategoriPage(); break;
      case 'hirdavat': baslik = 'Hırdavat'; fallback = const HirdavatKategoriPage(); break;
      case 'peyzaj': baslik = 'Peyzaj'; fallback = const PeyzajKategoriPage(); break;
      case 'tesisat-su': baslik = 'Su Tesisatı'; fallback = const TesisatKategoriPage(); break;
      case 'yapi-malzemeleri': baslik = 'Yapı Malzemeleri'; fallback = const YapiMalzemeleriKategoriPage(); break;
      case 'boya-dekorasyon': baslik = 'Boya & Dekorasyon'; fallback = const BoyaDekorasyonKategoriPage(); break;
      case 'cati-cephe': baslik = 'Çatı & Cephe'; fallback = const CatiCepheKategoriPage(); break;
      case 'havuz-spa': baslik = 'Havuz & Spa'; fallback = const HavuzSpaKategoriPage(); break;
      case 'iklimlendirme': baslik = 'Isıtma, Soğutma ve İklimlendirme'; fallback = const IsitmaSogutmaKategoriPage(); break;
      case 'seramik-fayans': baslik = 'Seramik & Fayans'; fallback = const SeramikFayansKategoriPage(); break;
      case 'yalitim-izolasyon': baslik = 'Yalıtım & İzolasyon'; fallback = const YalitimIzolasyonKategoriPage(); break;
      case 'yenilenebilir-enerji': baslik = 'Yenilenebilir Enerji'; fallback = const YenilenebilirEnerjiKategoriPage(); break;
      case 'cam-aluminyum': baslik = 'Cam & Alüminyum'; fallback = const CamAluminyumKategoriPage(); break;
      case 'kapi-kilit': baslik = 'Kapı & Kilit'; fallback = const KapiKilitKategoriPage(); break;
      case 'guvenlik-yangin-zayif-akim': baslik = 'Güvenlik, Yangın ve Zayıf Akım'; fallback = const GuvenlikKategoriPage(); break;
      case 'asansor-yuruyen-merdiven': baslik = 'Asansör & Yürüyen Merdiven'; fallback = const AsansorKategoriPage(); break;
    }
    if (fallback == null) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => KategoriGenelPage(slug: slug, baslik: baslik, fallback: fallback!),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb && MediaQuery.of(context).size.width > 0) return const WebHomeScreen();
    return Scaffold(
      extendBody: false,
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black),
        title: Image.asset('assets/app_logo.png', height: 80, fit: BoxFit.contain),
        actions: [
          if (!_roleYukleniyor && _userRole == 'admin')
            IconButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard())),
              icon: const Icon(Icons.admin_panel_settings, color: Color(0xFFFF7A00), size: 28),
              tooltip: "Admin Panel",
            ),
          if (_currentUser == null)
            IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none_rounded, color: Colors.black, size: 30))
          else
            IconButton(
              onPressed: _handleProfilIcon,
              icon: Icon(
                  _normalizeRole(_userRole) == 'pro' ? Icons.workspace_premium_rounded : Icons.person_rounded,
                  color: _normalizeRole(_userRole) == 'pro' ? const Color(0xFFC8A45D) : Colors.black,
                  size: 30
              ),
              tooltip: _normalizeRole(_userRole) == 'pro' ? "Pro Profilim" : "Profilim",
            ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: Drawer(
        backgroundColor: Colors.white,
        child: SafeArea(
          child: Column(
            children: [
              DrawerHeader(decoration: const BoxDecoration(color: Colors.white), child: Column(children: [Image.asset('assets/app_logo.png', height: 90, fit: BoxFit.contain), const SizedBox(height: 2), Text("İşin Ustası, Hep Yanında", style: GoogleFonts.caveat(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black))])),
              Expanded(
                child: ListView(padding: EdgeInsets.zero, children: [
                  if (_roleYukleniyor)
                    const ListTile(leading: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)), title: Text("Yükleniyor..."))
                  else if (_currentUser!= null)...[
                    if (_userRole == 'admin') ...[
                      ListTile(
                        leading: const Icon(Icons.person, color: Color(0xFF2DB34A)),
                        title: const Text("PROFİLİM"),
                        titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi()));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFC8A45D)),
                        title: const Text("PRO PROFİLİM"),
                        titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                        trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFC8A45D), borderRadius: BorderRadius.circular(3)), child: const Text("PRO", style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Color(0xFF0B0B0B)))),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const ProProfilScreen()));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.admin_panel_settings, color: Color(0xFFFF7A00)),
                        title: const Text("ADMİN PANELİ"),
                        titleTextStyle: const TextStyle(color: Color(0xFFFF7A00), fontWeight: FontWeight.bold),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard()));
                        },
                      ),
                    ] else if (_normalizeRole(_userRole) == 'pro')
                      ListTile(
                        leading: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFC8A45D)),
                        title: const Text("PRO PROFİLİM"),
                        titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                        trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFC8A45D), borderRadius: BorderRadius.circular(3)), child: const Text("PRO", style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Color(0xFF0B0B0B)))),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const ProProfilScreen()));
                        },
                      )
                    else
                      ListTile(
                        leading: const Icon(Icons.person, color: Color(0xFF2DB34A)),
                        title: Text(_normalizeRole(_userRole) == 'usta'? "USTA PROFİLİM" : "PROFİLİM"),
                        titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                        onTap: () {
                          Navigator.pop(context);
                          if (_normalizeRole(_userRole) == 'usta') {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaProfilSayfasi()));
                          } else {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi()));
                          }
                        },
                      ),
                  ] else...[
                    ListTile(leading: const Icon(Icons.badge_outlined, color: Color(0xFF2979FF)), title: const Text("MÜŞTERİ GİRİŞİ"), titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CustomerAuthPage(role: "customer")))),
                    ListTile(leading: Icon(Icons.construction, color: AppColors.ustaColor), title: const Text("USTA GİRİŞİ"), titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const UstaAuthPage(role: "usta")))),
                    ListTile(
                      leading: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFC8A45D)),
                      title: const Text("PROFESYONEL GİRİŞİ"),
                      titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                      trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFC8A45D), borderRadius: BorderRadius.circular(3)), child: const Text("PRO", style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Color(0xFF0B0B0B)))),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const ProIslemleriScreen()));
                      },
                    ),
                  ],
                  const Divider(),
                  ListTile(leading: const Icon(Icons.shopping_basket_outlined, color: Colors.black), title: const Text("HUG MARKET"), titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const HugMarketAppHomepage())); }),
                  ListTile(leading: const Icon(Icons.fingerprint, color: Colors.black), title: const Text("Biz Kimiz"), titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const BizKimizPage()))),
                  ListTile(leading: const Icon(Icons.settings_suggest, color: Colors.black), title: const Text("Nasıl Çalışır"), titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NasilCalisirPage()))),
                  ListTile(leading: const Icon(Icons.support_agent, color: Colors.black), title: const Text("Destek & İletişim"), titleTextStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const DestekIletisimPage()))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
                    child: Column(
                      children: [
                        const Text("Sosyal medyada bizi takip edin", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black54)),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildSocialIcon("assets/linkedin.png", "https://www.linkedin.com/in/hemen-ustam-gelsin-2499b2415/", isBig: true),
                            _buildSocialIcon("assets/instagram.png", "https://www.instagram.com/hemenustamgelsin?igsh=NnlneXE2b2ZydDZu"),
                            _buildSocialIcon("assets/facebook.png", "https://www.facebook.com/profile.php?id=61591164702200"),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildSocialIcon("assets/x.png", "https://x.com/Hemenustamglsn"),
                            _buildSocialIcon("assets/tiktok.png", "https://www.tiktok.com/@hemen_ustam_gelsin"),
                            _buildSocialIcon("assets/youtube.png", "https://www.youtube.com/@HemenUstamGelsin", isBig: true),
                          ],
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('config').doc('app_status').snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData || !snapshot.data!.exists) return const SizedBox.shrink();
                var data = snapshot.data!.data() as Map<String, dynamic>?;
                if (data == null) return const SizedBox.shrink();
                if (data['announcementActive'] != true) return const SizedBox.shrink();
                String text = (data['announcementText'] ?? "").toString();
                if (text.trim().isEmpty) return const SizedBox.shrink();
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xFFFF7A00), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      const Icon(Icons.campaign_rounded, color: Colors.black, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(text, style: GoogleFonts.poppins(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold))),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                RichText(text: TextSpan(children: [TextSpan(text: "Aradığın usta,\n", style: GoogleFonts.poppins(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.black, height: 1.1)), TextSpan(text: "bir tık uzağında!", style: GoogleFonts.poppins(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.red, height: 1.1))])),
                const SizedBox(height: 10),
                Text("Güvenilir ustalar, şeffaf fiyatlar, hızlı çözümler.", style: GoogleFonts.poppins(fontSize: 14, color: Colors.black54)),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: SizedBox(height: 58, child: ElevatedButton.icon(onPressed: _handleMusteriAction, icon: const Icon(Icons.add, color: Colors.white), label: Text("ÜCRETSİZ İLAN OLUŞTUR", textAlign: TextAlign.center, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 12)), style: ElevatedButton.styleFrom(backgroundColor: _normalizeRole(_userRole) == 'usta'? Colors.grey : Colors.red, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))))),
                  const SizedBox(width: 10),
                  Expanded(child: SizedBox(height: 58, child: OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const HomePageAI())), icon: const Icon(Icons.calculate_outlined), label: Text("HugAI MALİYET HESAPLA", textAlign: TextAlign.center, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 12)), style: OutlinedButton.styleFrom(foregroundColor: Colors.black, side: const BorderSide(color: Colors.black, width: 1.3), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))))),
                ]),
                const SizedBox(height: 20),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const InsaatRehberiScreen()));
                  },
                  child: const InsaatRehberiSlider(),
                ),
                const SizedBox(height: 24),
                _buildHugEkosistem(context),
                _buildCozumOrtaklarimiz(),
              ]),
            ),
            const SizedBox(height: 20),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Image.asset('assets/kesinti_yok.png', fit: BoxFit.contain)),
            const SizedBox(height: 25),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Align(alignment: Alignment.centerLeft, child: Text("HİZMETLERİMİZ", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold)))),
            const SizedBox(height: 8),
            const HizmetlerSlider(),
            const SizedBox(height: 30),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Tamirat ve Tadilat İlanları", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold)),
                  InkWell(
                    onTap: _normalizeRole(_userRole) == 'musteri'? null : _handleUstaAction,
                    child: Text(
                      "Tümünü Gör →",
                      style: TextStyle(
                        color: _normalizeRole(_userRole) == 'musteri'? Colors.grey : Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _konumYukleniyor
                ? const Center(child: CircularProgressIndicator())
                : IgnorePointer(
              ignoring: _currentUser!= null &&!_roleYukleniyor && _normalizeRole(_userRole) == 'musteri',
              child: Opacity(
                opacity: 1.0,
                child: IlanAkisiSlider(
                  key: ValueKey('ilan_slider_${_currentUser?.uid}_${_userRole}_$_roleYukleniyor'),
                  ustaLat: _lat,
                  ustaLng: _lng,
                ),
              ),
            ),
            const SizedBox(height: 25),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(width: 28, height: 1, color: const Color(0xFFC8A45D)),
                      const SizedBox(width: 10),
                      Text("HUG PROJE İLANLARI", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: -0.3)),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFFC8A45D), borderRadius: BorderRadius.circular(4)),
                    child: Text("YENİ", style: GoogleFonts.poppins(fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 1, color: const Color(0xFF0B0B0B))),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const HugProjeIlanlari(),
            const SizedBox(height: 15),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Image.asset('assets/kesinti_yok_2.png', fit: BoxFit.contain)),
            const SizedBox(height: 30),
            Container(
              width: double.infinity,
              color: const Color(0xFF1A1A1A),
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(FIRMA_UNVANI, style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Text("Adres: $FIRMA_ADRES", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)),
                  Text("Tel: $FIRMA_TELEFON | Mail: $FIRMA_MAIL", textAlign: TextAlign.center, style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12)),
                  const SizedBox(height: 20),
                  Text("GÜVENLİ ÖDEME", style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
                    Image.asset('assets/【entity-visa¦canonical_name=Visa】.png', height: 30, errorBuilder: (c, e, s) => const Icon(Icons.credit_card, color: Colors.grey)),
                    Image.asset('assets/master.png', height: 30, errorBuilder: (c, e, s) => const Icon(Icons.credit_card, color: Colors.grey)),
                    Image.asset('assets/troy.png', height: 30, errorBuilder: (c, e, s) => const Icon(Icons.credit_card, color: Colors.grey)),
                    Image.asset('assets/iyzico.png', height: 30, errorBuilder: (c, e, s) => const Icon(Icons.payment, color: Colors.grey)),
                    Image.asset('assets/3D_secure.png', height: 30, errorBuilder: (c, e, s) => const Icon(Icons.security, color: Colors.grey)),
                  ]),
                  const SizedBox(height: 20),
                  Text("SÖZLEŞMELER", style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Wrap(alignment: WrapAlignment.center, spacing: 10, children: [
                    InkWell(onTap: () => showSozlesmeDialog(context, "gizlilik_politikasi", "Gizlilik Politikası"), child: const Text("Gizlilik Politikası", style: TextStyle(color: Colors.grey, decoration: TextDecoration.underline))),
                    InkWell(onTap: () => showSozlesmeDialog(context, "mesafeli_satis", "Mesafeli Satış"), child: const Text("Mesafeli Satış", style: TextStyle(color: Colors.grey, decoration: TextDecoration.underline))),
                    InkWell(onTap: () => showSozlesmeDialog(context, "kullanim_kosullari", "Kullanım Koşulları"), child: const Text("Kullanım Koşulları", style: TextStyle(color: Colors.grey, decoration: TextDecoration.underline))),
                    InkWell(onTap: () => showSozlesmeDialog(context, "iptal_iade", "İptal ve İade"), child: const Text("İptal ve İade", style: TextStyle(color: Colors.grey, decoration: TextDecoration.underline))),
                  ]),
                  const SizedBox(height: 20),
                  const Divider(color: Color(0xFF444444)),
                  Text("© ${DateTime.now().year} $FIRMA_UNVANI. Tüm hakları saklıdır.", style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          height: 80,
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Colors.black12))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.auto_awesome, "HugAI", () => Navigator.push(context, MaterialPageRoute(builder: (context) => const HomePageAI()))),
              _buildNavItem(Icons.help_outline, "NASIL ÇALIŞIR", () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NasilCalisirPage()))),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: FloatingActionButton(
                        elevation: 0,
                        onPressed: _handleMusteriAction,
                        backgroundColor: _normalizeRole(_userRole) == 'usta'? Colors.grey : Colors.red,
                        child: const Icon(Icons.add, color: Colors.white, size: 30)),
                  ),
                  Text("İLAN VER", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _normalizeRole(_userRole) == 'usta'? Colors.grey : Colors.black)),
                ],
              ),
              _buildNavItem(Icons.article_outlined, "İNŞAAT REHBERİ", () => Navigator.push(context, MaterialPageRoute(builder: (context) => const InsaatRehberiScreen()))),
              _buildNavItem(Icons.shopping_basket_outlined, "HUG MARKET", () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugMarketAppHomepage()))),
            ],
          ),
        ),
      ),
    );
  }

  // COZUM ORTAKLARIMIZ: lacivert bolum, logo assets'ten, yazi kodla,
  // partner logosu karta olcegini kendi ayarlayip sigiyor, otomatik + manuel kayar
  Widget _buildCozumOrtaklarimiz() {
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
        return _CozumOrtaklariBolumu(
          docs: docs,
          onTapKategori: _goKategoriSlug,
        );
      },
    );
  }

  Widget _buildHugEkosistem(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8E2D5), width: 1),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 28, height: 1, color: const Color(0xFFC8A45D)),
              const SizedBox(width: 10),
              Text("HUG EKOSİSTEMİ", style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2, color: const Color(0xFF8E8E8E))),
              const SizedBox(width: 10),
              Expanded(child: Container(height: 1, color: const Color(0xFFE8E2D5))),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(width: 3, height: 14, color: const Color(0xFFC8A45D)),
              const SizedBox(width: 8),
              Text("01 — MARKET", style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: const Color(0xFF0B0B0B))),
              const SizedBox(width: 8),
              Text("Malzeme & Tedarik", style: GoogleFonts.poppins(fontSize: 9, color: const Color(0xFF8E8E8E))),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugMarketAppHomepage())),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset('assets/hug_market/hugmarket.webp', width: double.infinity, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(width: 3, height: 14, color: const Color(0xFF0B0B0B)),
              const SizedBox(width: 8),
              Text("02 — PROJE", style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: const Color(0xFF0B0B0B))),
              const SizedBox(width: 8),
              Text("Büyük Ölçek & Teknik", style: GoogleFonts.poppins(fontSize: 9, color: const Color(0xFF8E8E8E))),
              const Spacer(),
              Container(width: 20, height: 1, color: const Color(0xFFC8A45D)),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HugProHomePage())),
            child: Container(
              width: double.infinity,
              height: 168,
              decoration: BoxDecoration(color: const Color(0xFF0B0B0B), borderRadius: BorderRadius.circular(14)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.asset('assets/hug_pro/hug_proje_banner.png', fit: BoxFit.cover, errorBuilder: (c, e, s) => Container(color: const Color(0xFF0B0B0B))),
                    ),
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, const Color(0xFF0B0B0B).withOpacity(0.2), const Color(0xFF0B0B0B).withOpacity(0.92)],
                            stops: const [0.0, 0.4, 1.0],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(18, 24, 18, 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, const Color(0xFF0B0B0B).withOpacity(0.9)]),
                        ),
                        child: const _ShimmerGoldText(text: 'Büyük Projeler - Yapı - Teknik'),
                      ),
                    ),
                    Positioned(
                      right: 14,
                      top: 14,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white24, width: 0.8)),
                        child: const Icon(Icons.arrow_outward, size: 14, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSocialIcon(String assetPath, String url, {bool isBig = false}) {
    final double size = isBig? 72 : 54;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _launchURL(url),
      child: Image.asset(assetPath, width: size, height: size, fit: BoxFit.contain, filterQuality: FilterQuality.high, errorBuilder: (c, e, s) => Icon(Icons.public, size: size, color: Colors.black54)),
    );
  }

  Widget _buildNavItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(onTap: onTap, child: Column(mainAxisSize: MainAxisSize.min, children: [const SizedBox(height: 10), Icon(icon, size: 24, color: Colors.black87), const SizedBox(height: 4), Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))]));
  }

  Widget _buildStat(IconData icon, String value, String label) {
    return Column(children: [Icon(icon, color: Colors.red, size: 30), const SizedBox(height: 8), Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), const SizedBox(height: 3), Text(label, style: const TextStyle(fontSize: 11))]);
  }
}

// COZUM ORTAKLARI BOLUMU: otomatik + manuel kaydirmali kartlar
class _CozumOrtaklariBolumu extends StatefulWidget {
  final List<QueryDocumentSnapshot> docs;
  final void Function(String slug) onTapKategori;
  const _CozumOrtaklariBolumu({required this.docs, required this.onTapKategori});
  @override
  State<_CozumOrtaklariBolumu> createState() => _CozumOrtaklariBolumuState();
}

class _CozumOrtaklariBolumuState extends State<_CozumOrtaklariBolumu> {
  final PageController _controller = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _sayfa = 0;
  bool _kullaniciTutuyor = false;

  @override
  void initState() {
    super.initState();
    _timerBaslat();
  }

  void _timerBaslat() {
    _timer?.cancel();
    if (widget.docs.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _kullaniciTutuyor || !_controller.hasClients) return;
      final sonraki = (_sayfa + 1) % widget.docs.length;
      _controller.animateToPage(sonraki, duration: const Duration(milliseconds: 550), curve: Curves.easeInOut);
    });
  }

  @override
  void didUpdateWidget(covariant _CozumOrtaklariBolumu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.docs.length != widget.docs.length) {
      _sayfa = 0;
      _timerBaslat();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Widget _kart(QueryDocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    final slug = (d['kategori'] ?? doc.id).toString();
    final firma = (d['firma'] ?? '').toString().trim();
    final altBaslik = (d['altBaslik'] ?? '').toString().trim();
    final imageUrl = (d['imageUrl'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: InkWell(
        onTap: () => widget.onTapKategori(slug),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.22), blurRadius: 14, offset: const Offset(0, 5))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: imageUrl.isEmpty
                      ? Center(child: Text(firma, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))))
                      : CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                    fadeInDuration: Duration.zero,
                    placeholder: (c, url) => const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0B1F4B))),
                    errorWidget: (c, url, e) => Center(child: Text(firma, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)))),
                  ),
                ),
              ),
              if (firma.isNotEmpty || altBaslik.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                  child: Column(
                    children: [
                      if (firma.isNotEmpty)
                        Text(firma, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      if (altBaslik.isNotEmpty)
                        Text(altBaslik, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF64748B))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final coklu = widget.docs.length > 1;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.fromLTRB(10, 18, 10, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF0B1F4B),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: const Color(0xFF0B1F4B).withOpacity(0.35), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/hug_market/hug_logo.png',
            height: 54,
            fit: BoxFit.contain,
            errorBuilder: (c, e, s) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),
          Text(
            'ÇÖZÜM ORTAKLARIMIZ',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 1.4),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 190,
            child: coklu
                ? Listener(
              onPointerDown: (_) => _kullaniciTutuyor = true,
              onPointerUp: (_) => _kullaniciTutuyor = false,
              onPointerCancel: (_) => _kullaniciTutuyor = false,
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.docs.length,
                onPageChanged: (i) => setState(() => _sayfa = i),
                itemBuilder: (_, i) => _kart(widget.docs[i]),
              ),
            )
                : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _kart(widget.docs.first),
            ),
          ),
          if (coklu) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.docs.length, (i) {
                final aktif = i == _sayfa;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: aktif ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: aktif ? const Color(0xFFE67E22) : Colors.white.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(7),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }
}

class _LightSweepLine extends StatefulWidget {
  final double width;
  final double height;
  const _LightSweepLine({this.width = 64, this.height = 1});
  @override
  State<_LightSweepLine> createState() => _LightSweepLineState();
}

class _LightSweepLineState extends State<_LightSweepLine> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(period: const Duration(milliseconds: 4200));
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    return SizedBox(width: widget.width, height: 10, child: AnimatedBuilder(animation: _controller, builder: (_, __) => CustomPaint(painter: _LightSweepPainter(progress: _controller.value))));
  }
}

class _LightSweepPainter extends CustomPainter {
  final double progress;
  _LightSweepPainter({required this.progress});
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final basePaint = Paint()..color = const Color(0xFFC8A45D).withOpacity(0.7)..strokeWidth = 1;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), basePaint);
    final lightX = progress * (size.width + 30) - 15;
    final gradient = LinearGradient(colors: [Colors.transparent, const Color(0xFFC8A45D).withOpacity(0.08), const Color(0xFFC8A45D).withOpacity(0.6), Colors.white.withOpacity(0.75), const Color(0xFFC8A45D).withOpacity(0.6), const Color(0xFFC8A45D).withOpacity(0.08), Colors.transparent]);
    final rect = Rect.fromCenter(center: Offset(lightX, y), width: 30, height: 1.5);
    final lightPaint = Paint()..shader = gradient.createShader(rect)..strokeWidth = 1.5;
    canvas.drawLine(Offset(lightX - 15, y), Offset(lightX + 15, y), lightPaint);
  }
  @override
  bool shouldRepaint(covariant _LightSweepPainter oldDelegate) => oldDelegate.progress != progress;
}

class _ShimmerGoldText extends StatefulWidget {
  final String text;
  const _ShimmerGoldText({required this.text});
  @override
  State<_ShimmerGoldText> createState() => _ShimmerGoldTextState();
}

class _ShimmerGoldTextState extends State<_ShimmerGoldText> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(period: const Duration(milliseconds: 3800));
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        return ShaderMask(
          shaderCallback: (bounds) {
            final lightX = _controller.value * (bounds.width + 80) - 40;
            return LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: const [Color(0xFFC8A45D), Color(0xFFC8A45D), Colors.white, Color(0xFFC8A45D), Color(0xFFC8A45D)], stops: [0.0, (lightX - 20) / bounds.width, lightX / bounds.width, (lightX + 20) / bounds.width, 1.0].map((e) => e.clamp(0.0, 1.0)).toList()).createShader(bounds);
          },
          child: Text(widget.text.toUpperCase(), style: GoogleFonts.poppins(color: const Color(0xFFC8A45D), fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2.2)),
        );
      },
    );
  }
}

class BizKimizPage extends StatelessWidget {
  const BizKimizPage({super.key});
  Future<Map<String, dynamic>> _loadData() async {
    final String response = await rootBundle.loadString('assets/data/biz_kimiz.json');
    return jsonDecode(response);
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text("Biz Kimiz", style: TextStyle(color: Colors.black)), backgroundColor: Colors.white, elevation: 0, iconTheme: const IconThemeData(color: Colors.black)), body: FutureBuilder<Map<String, dynamic>>(future: _loadData(), builder: (context, snapshot) { if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator()); if (!snapshot.hasData) return const Center(child: Text("İçerik bulunamadı.")); final data = snapshot.data!; final List icerikListesi = data['icerik']?? []; return SingleChildScrollView(padding: const EdgeInsets.all(20.0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(data['baslik']?? "Biz Kimiz?", style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)), const Divider(height: 40),...icerikListesi.map((item) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item['baslik']?? "", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blueAccent)), const SizedBox(height: 5), Text(item['metin']?? "", style: const TextStyle(fontSize: 15, height: 1.4)), const SizedBox(height: 20)]))])); }));
  }
}

class InAppWebViewPage extends StatefulWidget {
  final String url;
  const InAppWebViewPage({super.key, required this.url});
  @override
  State<InAppWebViewPage> createState() => _InAppWebViewPageState();
}

class _InAppWebViewPageState extends State<InAppWebViewPage> {
  bool isLoading = true;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Tarayıcı"), backgroundColor: Colors.black, foregroundColor: Colors.white, leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context))),
      body: Stack(children: [
        InAppWebView(initialUrlRequest: URLRequest(url: WebUri(widget.url)), initialOptions: InAppWebViewGroupOptions(crossPlatform: InAppWebViewOptions(useShouldOverrideUrlLoading: true, mediaPlaybackRequiresUserGesture: false, javaScriptEnabled: true, javaScriptCanOpenWindowsAutomatically: true, supportZoom: true), android: AndroidInAppWebViewOptions(useHybridComposition: true, thirdPartyCookiesEnabled: true)), onLoadStart: (controller, url) { if (mounted) setState(() => isLoading = true); }, onLoadStop: (controller, url) { if (mounted) setState(() => isLoading = false); }),
        if (isLoading) const Center(child: CircularProgressIndicator(color: Colors.red)),
      ]),
    );
  }
}