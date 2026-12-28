import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:ustam_gelsin/core/services/auth_service.dart';
import 'package:ustam_gelsin/features/hug_market/theme/hug_market_theme.dart';
import 'package:ustam_gelsin/features/hug_market/widgets/hug_market_footer.dart';
import 'package:ustam_gelsin/features/hug_market/widgets/reklam_board_slider.dart';
import 'package:ustam_gelsin/features/musteri/screens/musteri_login.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_login.dart';
import 'package:ustam_gelsin/features/admin/screens/admin_dashboard.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_profil_sayfasi.dart';
import 'package:ustam_gelsin/features/musteri/screens/musteri_profil_sayfasi.dart';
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
import 'package:ustam_gelsin/features/hug_market/kategoriler/kategori_genel.dart';
import 'package:ustam_gelsin/features/hug_market/cozum_ortagi_page.dart';

class HugMarketAppHomepage extends StatefulWidget {
  const HugMarketAppHomepage({super.key});
  @override
  State<HugMarketAppHomepage> createState() => _HugMarketAppHomepageState();
}

class _HugMarketAppHomepageState extends State<HugMarketAppHomepage> {
  final AuthService _authService = AuthService();

  void _showLoginDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Nasıl devam edelim?', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 16)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.person_outline, color: Colors.blue)),
            title: Text('Müşteri Olarak', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
            subtitle: Text('Alışveriş yap, sipariş ver', style: GoogleFonts.poppins(fontSize: 11)),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriLoginPage(targetRole: 'musteri')));
            },
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.handyman_outlined, color: Colors.orange)),
            title: Text('Usta Olarak', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
            subtitle: Text('Usta hesabınla alışveriş yap', style: GoogleFonts.poppins(fontSize: 11)),
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaLoginPage(targetRole: 'usta')));
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _goProfil() async {
    bool adminMi = await _authService.isAdmin();
    String? role = await _authService.getUserRole();
    if (!mounted) return;
    if (adminMi) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboard()));
    } else if (role == 'usta' || role == 'master') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const UstaProfilSayfasi()));
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const MusteriProfilSayfasi()));
    }
  }

  void _goCozumOrtagi() => Navigator.push(context, MaterialPageRoute(builder: (_) => const CozumOrtagiPage()));

  void _goKategori(String file) {
    Widget? page;
    switch (file) {
      case 'banyo_mutfak.webp': page = const KategoriGenelPage(slug: 'banyo-mutfak', baslik: 'Banyo & Mutfak', fallback: MutfakBanyoKategoriPage()); break;
      case 'temizlik.webp': page = const KategoriGenelPage(slug: 'temizlik', baslik: 'Temizlik', fallback: TemizlikKategoriPage()); break;
      case 'elektrik.webp': page = const KategoriGenelPage(slug: 'elektrik', baslik: 'Elektrik', fallback: ElektrikKategoriPage()); break;
      case 'hirdavat.webp': page = const KategoriGenelPage(slug: 'hirdavat', baslik: 'Hırdavat', fallback: HirdavatKategoriPage()); break;
      case 'peyzaj.webp': page = const KategoriGenelPage(slug: 'peyzaj', baslik: 'Peyzaj', fallback: PeyzajKategoriPage()); break;
      case 'tesisat_su.webp': page = const KategoriGenelPage(slug: 'tesisat-su', baslik: 'Tesisat & Su', fallback: TesisatKategoriPage()); break;
      case 'yapi_malzemeleri.webp': page = const KategoriGenelPage(slug: 'yapi-malzemeleri', baslik: 'Yapı Malzemeleri', fallback: YapiMalzemeleriKategoriPage()); break;
      case 'boya_dekarasyon.webp': page = const KategoriGenelPage(slug: 'boya-dekorasyon', baslik: 'Boya & Dekorasyon', fallback: BoyaDekorasyonKategoriPage()); break;
      case 'cati.webp': page = const KategoriGenelPage(slug: 'cati-cephe', baslik: 'Çatı & Cephe', fallback: CatiCepheKategoriPage()); break;
      case 'havuz_spa.webp': page = const KategoriGenelPage(slug: 'havuz-spa', baslik: 'Havuz & Spa', fallback: HavuzSpaKategoriPage()); break;
      case 'iklimlendirme.webp': page = const KategoriGenelPage(slug: 'iklimlendirme', baslik: 'İklimlendirme', fallback: IsitmaSogutmaKategoriPage()); break;
      case 'seramik_fayans.webp': page = const KategoriGenelPage(slug: 'seramik-fayans', baslik: 'Seramik & Fayans', fallback: SeramikFayansKategoriPage()); break;
      case 'yalitim.webp': page = const KategoriGenelPage(slug: 'yalitim-izolasyon', baslik: 'Yalıtım & İzolasyon', fallback: YalitimIzolasyonKategoriPage()); break;
      case 'yenilenebilir.webp': page = const KategoriGenelPage(slug: 'yenilenebilir-enerji', baslik: 'Yenilenebilir Enerji', fallback: YenilenebilirEnerjiKategoriPage()); break;
      case 'cam_aluminyum.png': page = const KategoriGenelPage(slug: 'cam-aluminyum', baslik: 'Cam & Alüminyum', fallback: CamAluminyumKategoriPage()); break;
      case 'kapi_kilit.png': page = const KategoriGenelPage(slug: 'kapi-kilit', baslik: 'Kapı & Kilit', fallback: KapiKilitKategoriPage()); break;
      case 'guvenlik.png': page = const KategoriGenelPage(slug: 'guvenlik-yangin-zayif-akim', baslik: 'Güvenlik, Yangın & Zayıf Akım', fallback: GuvenlikKategoriPage()); break;
      case 'asansor.png': page = const KategoriGenelPage(slug: 'asansor-yuruyen-merdiven', baslik: 'Asansör & Yürüyen Merdiven', fallback: AsansorKategoriPage()); break;
    }
    if (page != null) Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
  }

  void _goKategoriSlug(String slug) {
    final fileMap = {
      'banyo-mutfak': 'banyo_mutfak.webp',
      'temizlik': 'temizlik.webp',
      'elektrik': 'elektrik.webp',
      'hirdavat': 'hirdavat.webp',
      'peyzaj': 'peyzaj.webp',
      'tesisat-su': 'tesisat_su.webp',
      'yapi-malzemeleri': 'yapi_malzemeleri.webp',
      'boya-dekorasyon': 'boya_dekarasyon.webp',
      'cati-cephe': 'cati.webp',
      'havuz-spa': 'havuz_spa.webp',
      'iklimlendirme': 'iklimlendirme.webp',
      'seramik-fayans': 'seramik_fayans.webp',
      'yalitim-izolasyon': 'yalitim.webp',
      'yenilenebilir-enerji': 'yenilenebilir.webp',
      'cam-aluminyum': 'cam_aluminyum.png',
      'kapi-kilit': 'kapi_kilit.png',
      'guvenlik-yangin-zayif-akim': 'guvenlik.png',
      'asansor-yuruyen-merdiven': 'asansor.png',
    };
    final file = fileMap[slug];
    if (file != null) _goKategori(file);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            context.go('/');
          }
        }
      },
      child: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          final isLoggedIn = snap.data != null;
          final displayName = snap.data?.email?.split('@').first ?? 'Hesabım';
          return Scaffold(
            backgroundColor: HugMarketTheme.lightBg,
            body: CustomScrollView(
              slivers: [
                _buildAppBar(),
                _buildActionBar(isLoggedIn, displayName),
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      _buildHero(),
                      _buildKategoriBaslikCubugu(),
                      _buildCategories(),
                      _buildCozumOrtaklarimiz(),
                      _buildCozumOrtagiBanner(),
                      const HugMarketFooter(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      pinned: true,
      floating: true,
      backgroundColor: Colors.white,
      elevation: 0,
      toolbarHeight: 72,
      leadingWidth: 72,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Center(
          child: InkWell(
            onTap: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                context.go('/');
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5D6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE8DCC0), width: 1),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Color(0xFF0F172A)),
            ),
          ),
        ),
      ),
      title: Center(
        child: Image.asset('assets/hug_market/hug_logo.png', height: 48, fit: BoxFit.contain),
      ),
      centerTitle: true,
      actions: const [SizedBox(width: 72)],
    );
  }

  // GOOGLE INCELEMESI ICIN SIPARISLERIM VE SEPET KALDIRILDI
  Widget _buildActionBar(bool isLoggedIn, String displayName) {
    return SliverToBoxAdapter(
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: _buildProfilAction(isLoggedIn, displayName),
        ),
      ),
    );
  }

  Widget _buildProfilAction(bool isLoggedIn, String displayName) {
    if (isLoggedIn) {
      return InkWell(
        onTap: _goProfil,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF0F172A))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.account_circle_rounded, size: 20, color: Color(0xFF0F172A)),
              const SizedBox(width: 8),
              Text(displayName, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A))),
            ],
          ),
        ),
      );
    } else {
      return InkWell(
        onTap: _showLoginDialog,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFF0F172A), borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.login_rounded, size: 20, color: Colors.white),
              const SizedBox(width: 8),
              Text('Giriş Yap', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildHero() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)])),
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('İşin İçin Ne\nLazımsa,\nŞantiyene Gelsin.', style: GoogleFonts.poppins(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, height: 0.95)),
            const SizedBox(height: 8),
            Text('Yapı malzemelerinde yeni nesil satın alma.', style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12)),
          ]),
        ),
        Container(
          color: const Color(0xFFF1F5F9),
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 16),
          child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), clipBehavior: Clip.antiAlias, child: const ReklamBoardSlider()),
        ),
      ],
    );
  }

  Widget _buildKategoriBaslikCubugu() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      height: 32,
      decoration: BoxDecoration(
        color: const Color(0xFFB91C1C),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: const Color(0xFFB91C1C).withOpacity(0.18), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Center(
        child: Text(
          'KATEGORİLER',
          style: GoogleFonts.poppins(
            color: const Color(0xFF0A0A0A),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }

  Widget _buildCategories() {
    final allCats = [
      {'name': 'banyo mutfak', 'file': 'banyo_mutfak.webp'},
      {'name': 'temizlik', 'file': 'temizlik.webp'},
      {'name': 'elektrik', 'file': 'elektrik.webp'},
      {'name': 'hirdavat', 'file': 'hirdavat.webp'},
      {'name': 'peyzaj', 'file': 'peyzaj.webp'},
      {'name': 'tesisat su', 'file': 'tesisat_su.webp'},
      {'name': 'yapi malzemeleri', 'file': 'yapi_malzemeleri.webp'},
      {'name': 'boya dekorasyon', 'file': 'boya_dekarasyon.webp'},
      {'name': 'cati', 'file': 'cati.webp'},
      {'name': 'havuz spa', 'file': 'havuz_spa.webp'},
      {'name': 'iklimlendirme', 'file': 'iklimlendirme.webp'},
      {'name': 'seramik fayans', 'file': 'seramik_fayans.webp'},
      {'name': 'yalitim', 'file': 'yalitim.webp'},
      {'name': 'yenilenebilir', 'file': 'yenilenebilir.webp'},
      {'name': 'cam aluminyum', 'file': 'cam_aluminyum.png'},
      {'name': 'kapi kilit', 'file': 'kapi_kilit.png'},
      {'name': 'guvenlik', 'file': 'guvenlik.png'},
      {'name': 'asansor', 'file': 'asansor.png'},
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.1, crossAxisSpacing: 12, mainAxisSpacing: 12),
        itemCount: allCats.length,
        itemBuilder: (_, i) {
          final file = allCats[i]['file'] as String;
          return InkWell(
            onTap: () => _goKategori(file),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/hug_market/kategori/$file',
                fit: BoxFit.cover,
                errorBuilder: (c, e, s) => Container(color: Colors.white, child: Center(child: Text(allCats[i]['name'] as String, style: GoogleFonts.poppins(fontSize: 11)))),
              ),
            ),
          );
        },
      ),
    );
  }

  // COZUM ORTAKLARIMIZ: ana sayfadaki lacivert bolumun aynisi,
  // logo assets'ten, yazi kodla, partner logosu karta sigiyor, otomatik + manuel kayar
  Widget _buildCozumOrtaklarimiz() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('hug_market_bannerlar').where('aktif', isEqualTo: true).snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final docs = snap.data!.docs.where((doc) {
          final d = doc.data() as Map<String, dynamic>;
          final yer = (d['gosterimYeri'] ?? '').toString();
          return yer.isEmpty || yer == 'hug_market' || yer == 'ikisi';
        }).toList();
        docs.sort((a, b) {
          final da = a.data() as Map<String, dynamic>;
          final db = b.data() as Map<String, dynamic>;
          final sa = (da['sira'] as num? ?? 999).toInt();
          final sb = (db['sira'] as num? ?? 999).toInt();
          return sa.compareTo(sb);
        });
        if (docs.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: _CozumOrtaklariBolumu(
            docs: docs,
            onTapKategori: _goKategoriSlug,
          ),
        );
      },
    );
  }

  Widget _buildCozumOrtagiBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: InkWell(
        onTap: _goCozumOrtagi,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 16 / 5,
            child: Image.asset(
              'assets/hug_market/cozum_ortagi.png',
              width: double.infinity,
              fit: BoxFit.contain,
              errorBuilder: (c, e, s) => Container(
                height: 110,
                decoration: BoxDecoration(color: const Color(0xFFFFF5D6), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE8DCC0))),
                child: Center(child: Text('assets/hug_market/cozum_ortagi.png bulunamadı', style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54))),
              ),
            ),
          ),
        ),
      ),
    );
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