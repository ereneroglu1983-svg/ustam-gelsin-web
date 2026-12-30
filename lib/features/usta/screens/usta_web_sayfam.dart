// lib/features/usta/screens/usta_web_sayfam.dart
// Ustanin kendi web sayfasini duzenledigi ekran:
// kunye + is fotograflari + ustanizdan not. Veriler users/{uid} icinde.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ustam_gelsin/core/services/foto_kontrol_service.dart';
import 'package:ustam_gelsin/core/services/profile_image_service.dart';

class UstaWebSayfam extends StatefulWidget {
  const UstaWebSayfam({super.key});

  @override
  State<UstaWebSayfam> createState() => _UstaWebSayfamState();
}

class _UstaWebSayfamState extends State<UstaWebSayfam> {
  final ProfileImageService _imageService = ProfileImageService();
  final TextEditingController _notController = TextEditingController();

  bool _yukleniyor = true;
  bool _kaydediliyor = false;
  bool _fotoYukleniyor = false;
  bool _profilFotoYukleniyor = false;

  String _ustaAdi = '';
  String? _webUrl;
  String? _photoUrl;

  // Ustanin gercek users kaydi. Belge ID'si uid'den farkli olabilir,
  // o yuzden kayit bir kere bulunup hep buradan okunur/yazilir.
  DocumentReference<Map<String, dynamic>>? _kullaniciRef;

  bool _garanti = false;
  bool _ayniGun = false;
  bool _haftaSonu = false;
  String? _deneyim;
  List<String> _isFotograflari = [];

  static const List<String> _deneyimSecenekleri = [
    '1 yıldan az',
    '1-3 yıl',
    '3-5 yıl',
    '5-10 yıl',
    '10-15 yıl',
    '15 yıl ve üzeri',
  ];

  @override
  void initState() {
    super.initState();
    _verileriYukle();
  }

  @override
  void dispose() {
    _notController.dispose();
    super.dispose();
  }

  // Giris yapan ustanin users kaydini ID ile bulur:
  // once belge ID'si = uid mi diye bakar, degilse uid alanindan sorgular.
  Future<DocumentReference<Map<String, dynamic>>> _kaydiBul(String uid) async {
    if (_kullaniciRef != null) return _kullaniciRef!;
    final dogrudan = FirebaseFirestore.instance.collection('users').doc(uid);
    final dogrudanDoc = await dogrudan.get();
    if (dogrudanDoc.exists && (dogrudanDoc.data()?['uid'] == null || dogrudanDoc.data()?['uid'] == uid)) {
      _kullaniciRef = dogrudan;
      return dogrudan;
    }
    final sorgu = await FirebaseFirestore.instance
        .collection('users')
        .where('uid', isEqualTo: uid)
        .limit(1)
        .get();
    if (sorgu.docs.isNotEmpty) {
      _kullaniciRef = sorgu.docs.first.reference;
      return _kullaniciRef!;
    }
    _kullaniciRef = dogrudan;
    return dogrudan;
  }

  Future<void> _verileriYukle() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final ref = await _kaydiBul(user.uid);
      final doc = await ref.get();
      final data = doc.data() ?? {};
      final ad = (data['firstName'] ?? '').toString();
      final soyad = (data['lastName'] ?? '').toString();
      if (!mounted) return;
      setState(() {
        _ustaAdi = (ad.isNotEmpty || soyad.isNotEmpty) ? '$ad $soyad'.trim() : (data['name'] ?? 'Ustamız').toString();
        _webUrl = data['webUrl']?.toString();
        // webUrl yok ama webSlug varsa linki slug'dan kur
        if ((_webUrl == null || _webUrl!.trim().isEmpty) && (data['webSlug'] ?? '').toString().trim().isNotEmpty) {
          _webUrl = 'https://hemenustamgelsin.com/usta/${data['webSlug'].toString().trim()}/';
        }
        _photoUrl = data['photoUrl']?.toString();
        _garanti = data['garantiVeriyor'] == true;
        _ayniGun = data['ayniGunServis'] == true;
        _haftaSonu = data['haftaSonuCalisiyor'] == true;
        _deneyim = data['deneyimYili']?.toString();
        _isFotograflari = List<String>.from(data['isFotograflari'] ?? []);
        _notController.text = (data['ustanizdanNot'] ?? '').toString();
        _yukleniyor = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _yukleniyor = false);
      _uyar('Bilgiler yüklenemedi: $e', hata: true);
    }
  }

  void _uyar(String mesaj, {bool hata = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mesaj),
        backgroundColor: hata ? Colors.red : const Color(0xFF2DB34A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Not icinde telefon / iletisim / sosyal medya var mi?
  // Ful koruma: duz numara, aralıklı/alt alta numara, yaziyla numara,
  // harf harf sosyal medya, link, e-posta, "takip edin" gibi yonlendirmeler.
  bool _iletisimVarMi(String metin) {
    // 1) Sadelestir: kucuk harf + Turkce harfleri duz harfe cevir
    var s = metin.toLowerCase();
    const harfMap = {
      'ı': 'i', 'i̇': 'i', 'ş': 's', 'ğ': 'g', 'ü': 'u', 'ö': 'o', 'ç': 'c',
      'â': 'a', 'î': 'i', 'û': 'u', 'é': 'e', 'è': 'e',
      // daireli / suslu rakamlar
      '⓪': '0', '①': '1', '②': '2', '③': '3', '④': '4',
      '⑤': '5', '⑥': '6', '⑦': '7', '⑧': '8', '⑨': '9',
      '０': '0', '１': '1', '２': '2', '３': '3', '４': '4',
      '５': '5', '６': '6', '７': '7', '８': '8', '９': '9',
    };
    harfMap.forEach((k, v) => s = s.replaceAll(k, v));
    // gorunmez karakterler ve emoji birlestiricileri
    s = s.replaceAll(RegExp(r'[-⃣]'), '');

    // 2) Bosluksuz / isaretsiz hali: "i n s t a", "i.n.s.t.a", "0 5 3 2" hepsi birlesir
    final birlesik = s.replaceAll(RegExp(r'[^a-z0-9@]'), '');

    // 3) Rakamlar: arada ne olursa olsun toplam 7+ rakam = telefon suphesi
    //    (05321635966, 0 5 3 2..., alt alta, o532..., +90 532...)
    final rakamlar = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (rakamlar.length >= 7) return true;

    // 4) Yaziyla sayilar: sifirbesyuzotuziki, sifir bes uc iki, besyuz...
    var yazi = birlesik;
    const sayiKelimeleri = {
      'sifir': '0', 'bir': '1', 'iki': '2', 'uc': '3', 'dort': '4',
      'bes': '5', 'alti': '6', 'yedi': '7', 'sekiz': '8', 'dokuz': '9',
      'on': '10', 'yirmi': '20', 'otuz': '30', 'kirk': '40', 'elli': '50',
      'altmis': '60', 'yetmis': '70', 'seksen': '80', 'doksan': '90',
      'yuz': '100', 'bin': '1000',
    };
    // once uzun kelimeler degissin ki "altmis" icindeki "alti" erken yakalanmasin
    final sirali = sayiKelimeleri.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final kelime in sirali) {
      yazi = yazi.replaceAll(kelime, sayiKelimeleri[kelime]!);
    }
    final yaziRakamlar = yazi.replaceAll(RegExp(r'[^0-9]'), '');
    // yaziyla en az 4 sayi kelimesi arka arkaya geldiyse numara yaziliyor demektir
    if (RegExp(r'\d{7,}').hasMatch(yazi)) return true;
    if (yaziRakamlar.length >= 7 && yaziRakamlar.length > rakamlar.length) {
      // "15 yildir, 3 usta" gibi normal cumleleri yakalamamak icin
      // sayi kelimelerinin birbirine yakin olmasini iste
      if (RegExp(r'(\d[^\d]{0,12}){6,}\d').hasMatch(yazi)) return true;
    }

    // 5) @ isareti: kullanici adi da e-posta da buradan yakalanir
    if (s.contains('@')) return true;

    // 6) Link / site kalıplari
    const linkler = [
      'http', 'www', 'wa.me', 't.me', 'bit.ly', 'tinyurl',
      '.com', '.net', '.org', '.tr/', '.io', '.me/', '.link', '.site',
      'gmail', 'hotmail', 'outlook', 'yahoo', 'icloud', 'eposta', 'e-posta',
      'mailim', 'mail adres', 'mailden',
    ];
    if (linkler.any(birlesik.contains)) return true;

    // 7) Sosyal medya adlari (bosluksuz halde bakilir, harf harf yazsa da yakalanir)
    const sosyal = [
      'instagram', 'insta', 'instgram', 'insatgram', 'facebook', 'facebok',
      'tiktok', 'tiktik', 'youtube', 'yutub', 'twitter', 'snapchat',
      'telegram', 'whatsapp', 'whatsap', 'watsap', 'vatsap', 'whatsup',
      'sosyalmedya', 'sosyalhesap',
    ];
    if (sosyal.any(birlesik.contains)) return true;

    // 8) Yonlendirme cumleleri: "ismim yaziyo takip edin" tipi
    const yonlendirme = [
      'takipedin', 'takipet', 'takipedebilirsiniz', 'takipederseniz',
      'hesabim', 'hesabima', 'hesabimdan', 'profilim', 'profilime',
      'dmden', 'dmat', 'dmatin', 'ozeldenyazin', 'ozeldenulasin',
      'mesajat', 'mesajatin', 'mesajgonder', 'mesajyazin',
      'telefonum', 'telefonnumara', 'numaram', 'numaramdan', 'cepnumara',
      'beniara', 'arayin', 'arayabilirsiniz', 'ararsaniz', 'aramaniz',
      'ulason', 'ulasin', 'ulasabilirsiniz', 'ulasmaniz',
      'yazinbana', 'banayazin', 'iletisimegec', 'iletisimicin',
      'googledan', 'googledaara', 'aramayapin', 'isimyaziyo', 'ismimyaziyor',
      'adimyaziyor', 'linkbio', 'bioda', 'biyografide', 'biyografimde',
      'wpden', 'wpnumara', 'watsaptan', 'whatsapptan',
    ];
    if (yonlendirme.any(birlesik.contains)) return true;

    // 9) Tek basina "wp" kelimesi
    if (RegExp(r'(^|\s)wp(\s|$|:)').hasMatch(s)) return true;

    return false;
  }

  Future<void> _kaydet() async {
    final not = _notController.text.trim();
    if (_iletisimVarMi(not)) {
      _uyar('Notunuz çok güzel olmuş, sadece telefon ve sosyal medya bilgilerini kaldıralım. Müşterileriniz size uygulama üzerinden ulaşıyor, işiniz garanti altında oluyor.', hata: true);
      return;
    }
    setState(() => _kaydediliyor = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw 'Oturum bulunamadı';
      final ref = await _kaydiBul(user.uid);
      await ref.set({
        'garantiVeriyor': _garanti,
        'ayniGunServis': _ayniGun,
        'haftaSonuCalisiyor': _haftaSonu,
        'deneyimYili': _deneyim,
        'isFotograflari': _isFotograflari,
        'ustanizdanNot': not,
        'kunyeGuncelleme': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!mounted) return;
      _uyar('Web sayfanız güncellendi.');
    } catch (e) {
      if (!mounted) return;
      _uyar('Kaydedilemedi: $e', hata: true);
    } finally {
      if (mounted) setState(() => _kaydediliyor = false);
    }
  }

  Future<void> _profilFotoDegistir() async {
    if (_profilFotoYukleniyor) return;
    try {
      final yol = await _imageService.secVeProfilYukle();
      if (yol == null) return;
      if (mounted) setState(() => _profilFotoYukleniyor = true);
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw 'Oturum bulunamadı';
      final adres = ProfileImageService.urlCevir(yol);
      final ref = await _kaydiBul(user.uid);
      await ref.set({
        'photoPath': yol,
        'photoUrl': adres,
      }, SetOptions(merge: true));
      if (!mounted) return;
      setState(() => _photoUrl = adres);
      _uyar('Profil fotoğrafınız güncellendi.');
    } catch (e) {
      if (!mounted) return;
      _uyar('Fotoğraf yüklenemedi: $e', hata: true);
    } finally {
      if (mounted) setState(() => _profilFotoYukleniyor = false);
    }
  }

  Future<void> _isFotografiEkle() async {
    if (_fotoYukleniyor) return;
    if (_isFotograflari.length >= 10) {
      _uyar('En fazla 10 iş fotoğrafı ekleyebilirsiniz.', hata: true);
      return;
    }
    try {
      final dosya = await _imageService.resimSec(ImageSource.gallery);
      if (dosya == null) return;
      if (mounted) setState(() => _fotoYukleniyor = true);
      // Yuklemeden once Worker'a sor: telefonda da webde de ayni kontrol.
      // Fotoda telefon / sosyal medya varsa foto hic yuklenmez.
      final temiz = await fotoTemizMi(dosya);
      if (!temiz) {
        if (!mounted) return;
        _uyar('Fotoğrafınız çok güzel, sadece üzerinde telefon veya sosyal medya bilgisi görünüyor. O kısmı kapatıp tekrar yükleyelim, müşterileriniz size uygulama üzerinden ulaşıyor.', hata: true);
        return;
      }
      final yol = await _imageService.isFotografiYukle(dosya);
      if (!mounted) return;
      setState(() => _isFotograflari = [..._isFotograflari, yol]);
      _uyar('Fotoğraf eklendi. Kaydetmeyi unutmayın.');
    } catch (e) {
      if (!mounted) return;
      _uyar('Fotoğraf yüklenemedi: $e', hata: true);
    } finally {
      if (mounted) setState(() => _fotoYukleniyor = false);
    }
  }

  void _isFotografiSil(int index) {
    setState(() => _isFotograflari = [..._isFotograflari]..removeAt(index));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F2),
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.black), onPressed: () => Navigator.pop(context)),
        title: const Text('WEB SAYFAM', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFE30613)))
          : SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _webSayfasiKarti(),
            const SizedBox(height: 16),
            _profilFotoKarti(),
            const SizedBox(height: 16),
            _kunyeKarti(),
            const SizedBox(height: 16),
            _isFotograflariKarti(),
            const SizedBox(height: 16),
            _notKarti(),
          ],
        ),
      ),
      bottomNavigationBar: _yukleniyor
          ? null
          : SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _kaydediliyor ? null : _kaydet,
              icon: _kaydediliyor
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.check_circle_outline),
              label: Text(_kaydediliyor ? 'Kaydediliyor...' : 'Kaydet', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE30613),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kart({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: child,
    );
  }

  Widget _baslik(String baslik, String alt, IconData ikon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: const Color(0xFFFFEBEE), borderRadius: BorderRadius.circular(11)),
          child: Icon(ikon, color: const Color(0xFFE30613), size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(baslik, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(alt, style: TextStyle(fontSize: 12, color: Colors.grey[600], height: 1.35)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _webSayfasiKarti() {
    final bool hazir = _webUrl != null && _webUrl!.trim().isNotEmpty;
    final String gosterim = hazir ? _webUrl!.replaceAll('https://', '').replaceAll('http://', '') : '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A1A1A), Color(0xFF2B0A0D), Color(0xFF4A0E14)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFE30613), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.language, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Size Özel Web Sayfanız', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                    SizedBox(height: 2),
                    Text('Bu sayfa sadece size ait. Paylaşın, müşterileriniz sizi buradan bulsun.', style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.18)),
            ),
            child: Row(
              children: [
                const Icon(Icons.link, color: Color(0xFFFF5252), size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: SelectableText(
                    hazir ? gosterim : 'Web sayfanız hazırlanıyor, kısa süre içinde burada görünecek.',
                    style: TextStyle(color: hazir ? Colors.white : Colors.white60, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: hazir ? () => Share.share('$_ustaAdi - Web sayfam: $_webUrl', subject: '$_ustaAdi Web Sayfası') : null,
                  icon: const Icon(Icons.share, size: 18),
                  label: const Text('Paylaş', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE30613),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.white24,
                    disabledForegroundColor: Colors.white54,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: hazir
                      ? () async {
                    await Clipboard.setData(ClipboardData(text: _webUrl!));
                    if (!mounted) return;
                    _uyar('Link kopyalandı. İstediğiniz yere yapıştırabilirsiniz.');
                  }
                      : null,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Linki Kopyala', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white38,
                    side: BorderSide(color: hazir ? Colors.white54 : Colors.white24),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: hazir
                  ? () async {
                final uri = Uri.parse(_webUrl!);
                if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                  if (!mounted) return;
                  _uyar('Sayfa açılamadı.', hata: true);
                }
              }
                  : null,
              icon: const Icon(Icons.open_in_new, size: 19),
              label: const Text('Sayfamı Gör', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                disabledBackgroundColor: Colors.white24,
                disabledForegroundColor: Colors.white54,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profilFotoKarti() {
    final String fotoAdres = ProfileImageService.urlCevir(_photoUrl);
    return _kart(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _baslik('Profil Fotoğrafınız', 'Web sayfanızda ve profilinizde bu fotoğraf görünür.', Icons.photo_camera_outlined),
          const SizedBox(height: 16),
          Row(
            children: [
              GestureDetector(
                onTap: _profilFotoDegistir,
                child: Stack(
                  children: [
                    Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: _profilFotoYukleniyor
                            ? const Center(child: CircularProgressIndicator(color: Color(0xFFE30613)))
                            : fotoAdres.isNotEmpty
                            ? Image.network(fotoAdres, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.person, size: 52, color: Colors.grey))
                            : const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_outlined, size: 36, color: Colors.grey),
                            SizedBox(height: 6),
                            Text('Fotoğraf Ekle', style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: const Color(0xFFE30613), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                        child: const Icon(Icons.camera_alt, color: Colors.white, size: 15),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_ustaAdi, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('Fotoğrafınız alana göre otomatik ölçeklenir, kırpılmaz.', style: TextStyle(fontSize: 12, color: Colors.grey[600], height: 1.35)),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _profilFotoDegistir,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(fotoAdres.isNotEmpty ? 'Fotoğrafı Değiştir' : 'Fotoğraf Ekle', style: const TextStyle(fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE30613),
                        side: const BorderSide(color: Color(0xFFE30613)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kunyeSatiri(String soru, String alt, bool deger, ValueChanged<bool> degisti) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(soru, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(alt, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(deger ? 'Evet' : 'Hayır', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: deger ? const Color(0xFF2DB34A) : Colors.grey)),
          Switch(
            value: deger,
            activeColor: const Color(0xFF2DB34A),
            onChanged: degisti,
          ),
        ],
      ),
    );
  }

  Widget _kunyeKarti() {
    return _kart(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _baslik('Künyeniz', 'Bu bilgiler web sayfanızda rozet olarak görünür.', Icons.badge_outlined),
          const SizedBox(height: 10),
          _kunyeSatiri('Yaptığınız işe garanti veriyor musunuz?', 'Sayfanızda "Garantili İşçilik" rozeti çıkar.', _garanti, (v) => setState(() => _garanti = v)),
          const Divider(height: 1),
          _kunyeSatiri('Aynı gün servis hizmetiniz var mı?', 'Sayfanızda "Aynı Gün Servis" rozeti çıkar.', _ayniGun, (v) => setState(() => _ayniGun = v)),
          const Divider(height: 1),
          _kunyeSatiri('Hafta sonu çalışıyor musunuz?', 'Sayfanızda "Hafta Sonu Açık" rozeti çıkar.', _haftaSonu, (v) => setState(() => _haftaSonu = v)),
          const Divider(height: 1),
          const SizedBox(height: 14),
          const Text('Kaç yıllık deneyiminiz var?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _deneyimSecenekleri.map((secenek) {
              final bool secili = _deneyim == secenek;
              return ChoiceChip(
                label: Text(secenek, style: TextStyle(fontWeight: FontWeight.w600, color: secili ? Colors.white : Colors.black87)),
                selected: secili,
                selectedColor: const Color(0xFFE30613),
                backgroundColor: Colors.grey.shade100,
                side: BorderSide(color: secili ? const Color(0xFFE30613) : Colors.grey.shade300),
                onSelected: (_) => setState(() => _deneyim = secili ? null : secenek),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _isFotograflariKarti() {
    return _kart(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _baslik('İş Fotoğraflarınız', 'Yaptığınız işlerden en fazla 10 fotoğraf ekleyin. (${_isFotograflari.length}/10)', Icons.photo_library_outlined),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _isFotograflari.length + (_isFotograflari.length < 10 ? 1 : 0),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) {
              if (index == _isFotograflari.length) {
                return GestureDetector(
                  onTap: _isFotografiEkle,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5F5),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE30613).withOpacity(0.45), width: 1.4),
                    ),
                    child: _fotoYukleniyor
                        ? const Center(child: CircularProgressIndicator(color: Color(0xFFE30613)))
                        : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo_outlined, color: Color(0xFFE30613), size: 28),
                        SizedBox(height: 6),
                        Text('Fotoğraf Ekle', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFE30613))),
                      ],
                    ),
                  ),
                );
              }
              return Stack(
                children: [
                  Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Image.network(
                        ProfileImageService.urlCevir(_isFotograflari[index]),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.grey),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => _isFotografiSil(index),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                        child: const Icon(Icons.close, color: Colors.white, size: 15),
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
  }

  Widget _notKarti() {
    return _kart(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _baslik('Ustanızdan Not', 'Kendinizi müşterilerinize kendi sözlerinizle anlatın.', Icons.edit_note_outlined),
          const SizedBox(height: 16),
          TextField(
            controller: _notController,
            style: const TextStyle(color: Colors.black),
            maxLines: 5,
            maxLength: 500,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: 'Örneğin: 12 yıldır bu işi yapıyorum, işimi temiz ve zamanında teslim ederim...',
              hintStyle: TextStyle(color: Colors.grey[500], fontSize: 13, height: 1.4),
              filled: true,
              fillColor: Colors.grey.shade50,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade300)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade300)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE30613), width: 1.4)),
            ),
          ),
        ],
      ),
    );
  }
}