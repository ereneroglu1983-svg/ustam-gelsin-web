import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:minio/minio.dart';
import 'package:ustam_gelsin/env.dart';
import 'package:slugify/slugify.dart';

// lib/features/admin/screens/urun_ekle_view.dart - V12 KATEGORIYE GORE ALT KATEGORI KEY DUZELTME
// Sira: Resim -> Baslik -> Marka -> Cozum Ortagi -> Kategori -> Aciklama -> Satis Tipi -> Fiyat/Kesif -> Komisyon
// Cozum Ortgi Banneri: hug_market_bannerlar/{kategoriSlug} -> imageUrl, firma, aktif (ana sayfa + hug market)
// Kategori Banneri: hug_market_kategori_bannerlar/{kategoriSlug} -> imageUrl, aktif (kategori sayfasinin en ustu)
// Ortak: hug_market_cozum_ortaklari/{slug} -> firmaAdi, unvan, adres, vergiDairesi, vergiNo, telefon, email, iban, yetkili
// Komisyon: urunde 'komisyon' alani, adet basina bize kalacak sabit tutar (orn: split klima 2000)
// DUZENLEME: Listeden kaleme bas -> form dolu gelir -> ayni kayit guncellenir, resim degismezse eski resim kalir
// KURUMSAL: Iklimlendirme alt kategorisi 'Kurumsal' + kesif tipi 'kurumsal' (urun gibi yuklenir)
// ALT KATEGORI: Kategori degisince alt liste degisir. Iklimlendirme eski liste + Kurumsal, digerleri ontolojiden birebir.
// KATEGORISIZ BANNER: Banner kategorisinde 'Kategorisiz' secilirse kategori alani bos kaydedilir, belge kimligi benzersiz olur.

class UrunEkleView extends StatefulWidget {
  const UrunEkleView({super.key});
  @override
  State<UrunEkleView> createState() => _UrunEkleViewState();
}

class _UrunEkleViewState extends State<UrunEkleView> {
  final adController = TextEditingController();
  final markaController = TextEditingController();
  final cozumOrtagiController = TextEditingController();
  final detayController = TextEditingController();
  final fiyatController = TextEditingController();
  final komisyonController = TextEditingController();
  final siraController = TextEditingController(text: "1");
  final bannerFirmaController = TextEditingController();
  final bannerAltBaslikController = TextEditingController();
  final bannerSiraController = TextEditingController(text: "1");

  // YENI: COZUM ORTAGI FIRMA BILGILERI
  final ortakFirmaController = TextEditingController(text: 'EGELAM');
  final ortakUnvanController = TextEditingController(text: 'EGELAM MÜHENDİSLİK LİMİTED ŞİRKETİ');
  final ortakAdresController = TextEditingController(text: 'Cumhuriyet Mah. Eski Manisa Yolu Cad. No: 77/A, Turgutlu / Manisa');
  final ortakVergiDairesiController = TextEditingController();
  final ortakVergiNoController = TextEditingController();
  final ortakTelefonController = TextEditingController();
  final ortakEmailController = TextEditingController();
  final ortakIbanController = TextEditingController();
  final ortakYetkiliController = TextEditingController();
  bool ortakYukleniyor = false;

  // DUZENLEME DURUMLARI
  String? duzenlenenUrunId;
  String mevcutUrunResimUrl = '';
  String mevcutUrunResimPath = '';
  String? duzenlenenOrtakId;
  String? duzenlenenBannerId;
  String mevcutBannerResimUrl = '';
  String mevcutBannerResimPath = '';
  String? duzenlenenKategoriBannerId;
  String mevcutKategoriBannerResimUrl = '';
  String mevcutKategoriBannerResimPath = '';

  final Map<String, String> kategoriler = const {
    'banyo-mutfak': 'Banyo & Mutfak',
    'temizlik': 'Temizlik & Hijyen',
    'elektrik': 'Elektrik & Aydınlatma',
    'hirdavat': 'Hırdavat & İş Güvenliği',
    'peyzaj': 'Bahçe & Peyzaj',
    'tesisat-su': 'Tesisat & Su',
    'yapi-malzemeleri': 'Yapı Malzemeleri',
    'boya-dekorasyon': 'Boya & Dekorasyon',
    'cati-cephe': 'Çatı & Cephe',
    'havuz-spa': 'Havuz & Spa',
    'iklimlendirme': 'Isıtma, Soğutma & İklimlendirme',
    'seramik-fayans': 'Seramik & Fayans',
    'yalitim-izolasyon': 'Yalıtım & İzolasyon',
    'yenilenebilir-enerji': 'Yenilenebilir Enerji',
    'cam-aluminyum': 'Cam & Alüminyum',
    'kapi-kilit': 'Kapı & Kilit',
    'guvenlik-yangin-zayif-akim': 'Güvenlik & Yangın',
    'asansor-yuruyen-merdiven': 'Asansör & Yürüyen Merdiven',
  };

  final Map<String, List<String>> altKategoriler = const {
    'banyo-mutfak': [
      'Seramik Sağlık Gereçleri & Vitrifiye Sistemleri',
      'Banyo Mobilyaları & Dolap Sistemleri',
      'Armatür & Batarya Sistemleri',
      'Duş Sistemleri',
      'Küvet, Jakuzi & Hidromasaj Sistemleri',
      'Gömme Rezervuar & Kumanda Paneli Sistemleri',
      'Mutfak Eviye Sistemleri',
      'Mutfak Fonksiyonel Sistemler',
      'Banyo Aksesuar & Tamamlayıcı Sistemleri'
    ],
    'temizlik': [
      'Profesyonel Yüzey & Zemin Temizlik Kimyasalları',
      'Endüstriyel & Teknik Temizlik Sistemleri',
      'Profesyonel Mutfak Hijyeni & Gıda Güvenliği Sistemleri',
      'Çamaşırhane & Tekstil Hijyen Sistemleri',
      'Dezenfeksiyon & Sterilizasyon Sistemleri',
      'Temizlik Makine & Ekipman Sistemleri',
      'Profesyonel Kağıt, Sarf & Tek Kullanımlık Sistemler',
      'Hijyen Dispenser & Koku Sistemleri'
    ],
    'elektrik': [
      'Alçak Gerilim Kablo & Kablo Taşıma Sistemleri',
      'Elektrik Dağıtım, Koruma & Pano Sistemleri',
      'Anahtar, Priz & Mekanizma Sistemleri',
      'Busbar, Topraklama & Yıldırımdan Korunma Sistemleri',
      'Aydınlatma Armatür Sistemleri',
      'LED, Aydınlatma Kontrol & Driver Sistemleri',
      'Otomasyon, Akıllı Bina & KNX Sistemleri',
      'Enerji Yönetim, Kompanzasyon & Kesintisiz Güç Sistemleri'
    ],
    'hirdavat': [
      'Profesyonel El Aletleri & Takım Setleri',
      'Elektrikli & Akülü El Aletleri & Makine Sistemleri',
      'Kesici Takım, Delici Uç & Aşındırıcı Sarf Sistemleri',
      'Ölçüm, Lazer, Nivo & Test Cihazları',
      'Kompresör, Pnömatik Alet & Hava Sistemleri',
      'Bağlantı, Sabitleme & Ankraj Elemanları',
      'Yapıştırıcı, Sızdırmazlık & Teknik Kimyasallar',
      'Kişisel Koruyucu Donanım & İş Güvenliği Sistemleri',
      'Takım Depolama, Taşıma & Atölye Sistemleri'
    ],
    'peyzaj': [
      'Profesyonel Bahçe Makine & Motor Sistemleri',
      'Otomatik Sulama & Damlama Sistemleri',
      'Peyzaj Zemin & Yeşil Alan Sistemleri',
      'Dış Mekân Zemin Kaplama & Duvar Sistemleri',
      'Pergola, Gölgeleme & Dış Mekân Yapı Sistemleri',
      'Dış Mekân Mobilya & Aksesuar Sistemleri',
      'Bahçe El Aletleri & Bakım Ekipmanları',
      'Dış Mekân Aydınlatma & Elektrik Sistemleri',
      'Ahşap, Kompozit & WPC Dış Mekân Sistemleri'
    ],
    'tesisat-su': [
      'Temiz Su Tesisat & Boru Sistemleri',
      'Atık Su, Drenaj & Yağmur Suyu Sistemleri',
      'Fittings, Pres & Bağlantı Sistemleri',
      'Vana, Kontrol & Armatür Sistemleri',
      'Pompa, Hidrofor & Basınçlandırma Sistemleri',
      'Su Depolama, Arıtma & Filtrasyon Sistemleri',
      'Yangın Tesisat & Sprinkler Sistemleri',
      'Altyapı, Kanalizasyon & Yağ Ayırıcı Sistemleri'
    ],
    'yapi-malzemeleri': [
      'Çimento & Bağlayıcı Sistemleri',
      'Hazır Beton & Beton Katkı Sistemleri',
      'Gazbeton, Tuğla & Duvar Blok Sistemleri',
      'Alçı, Alçıpan & Bölme Duvar Sistemleri',
      'Kuru Harç, Şap & Sıva Sistemleri',
      'Yapıştırıcı, Derz & Yüzey Hazırlık Sistemleri',
      'Donatı, Çelik Hasır & Kalıp Sistemleri',
      'Yapısal Güçlendirme, Tamir & İnşaat Kimyasalları'
    ],
    'boya-dekorasyon': [
      'İç Cephe Boya Sistemleri',
      'Dış Cephe Boya & Cephe Kaplama Sistemleri',
      'Ahşap Boya, Vernik & Ahşap Koruyucu Sistemleri',
      'Metal Boya, Antipas & Korozyon Koruma Sistemleri',
      'Endüstriyel, Epoksi & Zemin Kaplama Sistemleri',
      'Koruyucu Kaplama & Yangın Geciktirici Sistemler',
      'Astar, Macun, Alçı & Yüzey Hazırlık Sistemleri',
      'Dekoratif, Efekt & İtalyan Boya Sistemleri'
    ],
    'cati-cephe': [
      'Çatı Kaplama Sistemleri',
      'Endüstriyel & Sandviç Panel Çatı Sistemleri',
      'Çatı Yalıtım, Buhar Kesici & Su Yalıtım Sistemleri',
      'Cephe Kaplama Sistemleri',
      'Cephe Mantolama & ETICS Isı Yalıtım Sistemleri',
      'Cephe Alt Konstrüksiyon, Taşıyıcı & Ankraj Sistemleri',
      'Yağmur Suyu Tahliye, Oluk & İniş Sistemleri',
      'Çatı Aksesuar, Işıklık & Güvenlik Sistemleri'
    ],
    'havuz-spa': [
      'Havuz Yapı, Betonarme & Kaplama Sistemleri',
      'Filtrasyon, Sirkülasyon, Pompa & Vana Sistemleri',
      'Dezenfeksiyon, Dozajlama & Tuz Klor Jeneratör Sistemleri',
      'Havuz Isıtma & Isı Pompası Sistemleri',
      'Havuz Aydınlatma, Robot & Temizlik Sistemleri',
      'Havuz Otomasyon & Akıllı Kontrol Sistemleri',
      'Havuz Örtü, Lamel Cover & Güvenlik Sistemleri',
      'Havuz Kimyasalları & Su Bakım Sistemleri',
      'Spa, Jakuzi, Sauna & Wellness Sistemleri'
    ],
    'iklimlendirme': [
      'Klima Sistemleri',
      'Isı Pompası Sistemleri',
      'Kombi & Kazan Sistemleri',
      'Yerden Isıtma',
      'Radyatör & Panel Sistemleri',
      'Havalandırma Sistemleri',
      'VRF & Merkezi Sistemler',
      'İklimlendirme Otomasyonu',
      'Kurumsal',
    ],
    'seramik-fayans': [
      'Seramik & Porselen Karo Sistemleri',
      'Büyük Ebat & Teknik Porselen Sistemleri',
      'Doğal Taş, Mermer & Mozaik Sistemleri',
      'Parke, Laminat & Ahşap Zemin Sistemleri',
      'LVT, PVC, Vinil & Kauçuk Zemin Sistemleri',
      'Endüstriyel, Epoksi & Yükseltilmiş Döşeme Sistemleri',
      'Zemin Aksesuar, Profil & Uygulama Sistemleri',
      'Dekoratif, 3D & Tasarım Zemin Sistemleri'
    ],
    'yalitim-izolasyon': [
      'Isı Yalıtım & Mantolama Sistemleri',
      'Su Yalıtım & Membran Sistemleri',
      'Çatı, Temel & Bohçalama Yalıtım Sistemleri',
      'Cephe & Giydirme Cephe İzolasyon Sistemleri',
      'Ses Yalıtım & Akustik Düzenleme Sistemleri',
      'Yangın Yalıtım & Pasif Yangın Durdurucu Sistemler',
      'Teknik İzolasyon & Tesisat Yalıtım Sistemleri',
      'Yalıtım Aksesuar, Bant & Tamamlayıcı Sistemleri'
    ],
    'yenilenebilir-enerji': [
      'GES - Çatı Üstü Güneş Enerji Sistemleri',
      'GES - Arazi Tipi Güneş Enerji Sistemleri',
      'Fotovoltaik Panel Sistemleri',
      'İnvertör Sistemleri',
      'Güneş Montaj & Taşıyıcı Sistemleri',
      'Enerji Depolama Sistemleri',
      'Rüzgar Enerjisi Sistemleri (RES)',
      'On-Grid / Off-Grid / Hibrit Enerji Sistemleri',
      'EV Şarj Sistemleri & Altyapısı',
      'Enerji Yönetim & İzleme Sistemleri'
    ],
    'cam-aluminyum': [
      'Cam & Şişecam Sistemleri',
      'Alüminyum Doğrama & Pencere Sistemleri',
      'Cephe Giydirme & Curtain Wall Sistemleri',
      'Sürme, Hebeschiebe & Katlanır Kapı Sistemleri',
      'Küpeşte, Korkuluk & Balkon Sistemleri',
      'Güneş Kırıcı, Louver & Gölgeleme Sistemleri',
      'Otomatik Kapı, Fotoselli & Geçiş Sistemleri',
      'Alüminyum Kompozit & Kaplama Aksesuar Sistemleri'
    ],
    'kapi-kilit': [
      'Çelik Kapı & Güvenlik Kapı Sistemleri',
      'İç Kapı, Ahşap & Melamin Kapı Sistemleri',
      'Yangın Kapısı, Acil Çıkış & Duman Sızdırmaz Kapı Sistemleri',
      'Endüstriyel, Seksiyonel & Garaj Kapı Sistemleri',
      'Kilit, Barel & Silindir Güvenlik Sistemleri',
      'Kapı Kol, Menteşe & Kapı Donanım Sistemleri',
      'Otomatik Kapı, Fotoselli & Döner Kapı Sistemleri',
      'Kartlı Geçiş, Turnike & Access Control Sistemleri'
    ],
    'guvenlik-yangin-zayif-akim': [
      'Yangın Algılama, İhbar & Duman Tahliye Sistemleri',
      'Acil Anons, Seslendirme & Acil Aydınlatma Sistemleri',
      'CCTV, Kamera & Video Gözetim Sistemleri',
      'Hırsız Alarm, Akıllı Ev Güvenlik & İhbar Sistemleri',
      'İnterkom, Diafon & Görüntülü Konuşma Sistemleri',
      'Zayıf Akım, Data, Network & Rack Kabinet Sistemleri',
      'Personel Takip, PDKS & Ziyaretçi Yönetim Sistemleri',
      'Paratoner, Yıldırımdan Korunma & Topraklama Sistemleri'
    ],
    'asansor-yuruyen-merdiven': [
      'İnsan Asansörü & Konut Asansör Sistemleri',
      'Yük, Sedye, Araç & Monşarj Asansör Sistemleri',
      'Yürüyen Merdiven & Yürüyen Bant Sistemleri',
      'Panoramik, Cam & Özel Tasarım Asansör Sistemleri',
      'Engelli Platform, Merdiven Asansörü & Lift Sistemleri',
      'Asansör Kabin, Kapı, Ray & Aksam Sistemleri',
      'Mekanik Otopark & Araç Park Sistemleri',
      'Asansör Modernizasyon, Bakım & Kurtarma Sistemleri'
    ],
  };

  List<String> get seciliAltKategoriler => altKategoriler[seciliKategori] ?? altKategoriler['iklimlendirme']!;

  // KESIF TIPLERI
  final Map<String, String> kesifTipleri = const {
    'ges': 'GES – Güneş Enerjisi Sistemi',
    'sarj': 'Elektrikli Araç Şarj İstasyonu',
    'multi': 'Multi Klima',
    'isi-pompasi': 'Isı Pompası',
    'kaset': 'Kaset Tipi Klima',
    'vrf': 'VRF Sistem',
    'kurumsal': 'Kurumsal – Toplu / Proje Teklifi',
  };

  String seciliKategori = 'iklimlendirme';
  String seciliAltKategori = 'Klima Sistemleri';
  String satisTipi = 'direkt'; // direkt | kesif
  String kesifTipi = 'ges';
  XFile? secilenResim;
  Uint8List? resimBytes;
  bool yukleniyor = false;
  bool aktif = true;

  // BANNER (COZUM ORTAGI - ANA SAYFA + HUG MARKET)
  String bannerKategori = 'iklimlendirme'; // '' = kategorisiz
  String bannerGosterimYeri = 'ikisi'; // ana_sayfa | hug_market | ikisi
  XFile? bannerResim;
  Uint8List? bannerBytes;
  bool bannerYukleniyor = false;
  bool bannerAktif = true;

  // YENI: KATEGORI BANNERI (KATEGORI SAYFASININ EN USTU)
  String kategoriBannerKategori = 'iklimlendirme';
  XFile? kategoriBannerResim;
  Uint8List? kategoriBannerBytes;
  bool kategoriBannerYukleniyor = false;
  bool kategoriBannerAktif = true;

  Minio _minioClient() {
    final endpoint = Env.r2FlutterEndpoint;
    final host = endpoint.replaceAll('https://', '').replaceAll('http://', '').split('/').first.trim();
    return Minio(endPoint: host, accessKey: Env.r2FlutterAccessKey, secretKey: Env.r2FlutterSecretKey, useSSL: true, region: 'auto');
  }

  String _contentTypeFromName(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'application/octet-stream';
  }

  String _sayiYaz(dynamic v) {
    final n = (v as num?) ?? 0;
    if (n == 0) return '';
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }

  // YENI: ORTAK FIRMA BILGILERI KAYDET
  Future<void> ortakKaydet() async {
    final firma = ortakFirmaController.text.trim();
    if (firma.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Firma adi zorunlu kanka'))); return; }
    if (ortakUnvanController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ticari unvan zorunlu kanka'))); return; }

    setState(() => ortakYukleniyor = true);
    try {
      final slug = duzenlenenOrtakId ?? slugify(firma, lowercase: true, delimiter: '-');
      await FirebaseFirestore.instance.collection('hug_market_cozum_ortaklari').doc(slug).set({
        'firmaAdi': firma,
        'unvan': ortakUnvanController.text.trim(),
        'adres': ortakAdresController.text.trim(),
        'vergiDairesi': ortakVergiDairesiController.text.trim(),
        'vergiNo': ortakVergiNoController.text.trim(),
        'telefon': ortakTelefonController.text.trim(),
        'email': ortakEmailController.text.trim(),
        'iban': ortakIbanController.text.trim().replaceAll(' ', ''),
        'yetkili': ortakYetkiliController.text.trim(),
        'slug': slug,
        'guncellemeTarihi': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(duzenlenenOrtakId != null ? 'ORTAK GUNCELLENDI: $firma OK' : 'ORTAK KAYDEDILDI: $firma OK')));
      setState(() => duzenlenenOrtakId = null);
    } catch (e, s) {
      print('ORTAK HATA: $e $s');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e'), duration: const Duration(seconds: 5)));
    }
    if (mounted) setState(() => ortakYukleniyor = false);
  }

  void ortakFormaDoldur(String docId, Map<String, dynamic> d) {
    setState(() {
      duzenlenenOrtakId = docId;
      ortakFirmaController.text = (d['firmaAdi'] ?? '').toString();
      ortakUnvanController.text = (d['unvan'] ?? '').toString();
      ortakAdresController.text = (d['adres'] ?? '').toString();
      ortakVergiDairesiController.text = (d['vergiDairesi'] ?? '').toString();
      ortakVergiNoController.text = (d['vergiNo'] ?? '').toString();
      ortakTelefonController.text = (d['telefon'] ?? '').toString();
      ortakEmailController.text = (d['email'] ?? '').toString();
      ortakIbanController.text = (d['iban'] ?? '').toString();
      ortakYetkiliController.text = (d['yetkili'] ?? '').toString();
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ortak duzenleme modunda, yukaridaki form doldu')));
  }

  void ortakDuzenlemeIptal() {
    setState(() {
      duzenlenenOrtakId = null;
      ortakFirmaController.clear(); ortakUnvanController.clear(); ortakAdresController.clear();
      ortakVergiDairesiController.clear(); ortakVergiNoController.clear(); ortakTelefonController.clear();
      ortakEmailController.clear(); ortakIbanController.clear(); ortakYetkiliController.clear();
    });
  }

  Future<void> ortakSil(String docId) async {
    final confirm = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Silinsin mi?'), content: const Text('Bu cozum ortagi kaydi silinecek'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Iptal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))]));
    if (confirm != true) return;
    await FirebaseFirestore.instance.collection('hug_market_cozum_ortaklari').doc(docId).delete();
    if (duzenlenenOrtakId == docId) ortakDuzenlemeIptal();
  }

  Future<String?> resimYukle() async {
    if (secilenResim == null || resimBytes == null) return null;
    final minio = _minioClient();
    final yol = 'images/urunler/${secilenResim!.name}';
    await minio.putObject('ustam-gelsin-medya', yol, Stream.value(resimBytes!), size: resimBytes!.length, metadata: {'Content-Type': _contentTypeFromName(secilenResim!.name)});
    return yol;
  }

  void bannerFormaDoldur(String docId, Map<String, dynamic> d) {
    setState(() {
      duzenlenenBannerId = docId;
      bannerKategori = (d['kategori'] ?? '').toString().isEmpty ? '' : (kategoriler.containsKey(d['kategori']) ? d['kategori'] : (kategoriler.containsKey(docId) ? docId : 'iklimlendirme'));
      bannerFirmaController.text = (d['firma'] ?? '').toString();
      bannerAltBaslikController.text = (d['altBaslik'] ?? '').toString();
      bannerGosterimYeri = ['ana_sayfa', 'hug_market', 'ikisi'].contains(d['gosterimYeri']) ? d['gosterimYeri'] : 'ikisi';
      bannerSiraController.text = (d['sira'] ?? 1).toString();
      bannerAktif = d['aktif'] == true;
      mevcutBannerResimUrl = (d['imageUrl'] ?? '').toString();
      mevcutBannerResimPath = (d['imagePath'] ?? '').toString();
      bannerResim = null; bannerBytes = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Banner duzenleme modunda, form doldu')));
  }

  void bannerDuzenlemeIptal() {
    setState(() {
      duzenlenenBannerId = null; mevcutBannerResimUrl = ''; mevcutBannerResimPath = '';
      bannerFirmaController.clear(); bannerAltBaslikController.clear(); bannerSiraController.text = "1";
      bannerResim = null; bannerBytes = null; bannerAktif = true; bannerGosterimYeri = 'ikisi';
    });
  }

  Future<void> bannerKaydet() async {
    if (bannerResim == null && duzenlenenBannerId == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Once banner resmini sec kanka'))); return; }
    setState(() => bannerYukleniyor = true);
    try {
      final String bannerDocId = bannerKategori.isNotEmpty
          ? bannerKategori
          : (duzenlenenBannerId != null && !kategoriler.containsKey(duzenlenenBannerId)
          ? duzenlenenBannerId!
          : 'kategorisiz-${DateTime.now().millisecondsSinceEpoch}');
      String yol = mevcutBannerResimPath;
      if (bannerResim != null && bannerBytes != null) {
        final minio = _minioClient();
        yol = 'images/bannerlar/$bannerDocId-${DateTime.now().millisecondsSinceEpoch}-${bannerResim!.name}';
        await minio.putObject('ustam-gelsin-medya', yol, Stream.value(bannerBytes!), size: bannerBytes!.length, metadata: {'Content-Type': _contentTypeFromName(bannerResim!.name)});
      }

      await FirebaseFirestore.instance.collection('hug_market_bannerlar').doc(bannerDocId).set({
        'kategori': bannerKategori,
        'firma': bannerFirmaController.text.trim(),
        'altBaslik': bannerAltBaslikController.text.trim(),
        'gosterimYeri': bannerGosterimYeri,
        'sira': int.tryParse(bannerSiraController.text) ?? 1,
        'imagePath': yol,
        'imageUrl': 'https://cdn.hemenustamgelsin.com/$yol',
        'aktif': bannerAktif,
        'tarih': FieldValue.serverTimestamp(),
      });
      if (duzenlenenBannerId != null && duzenlenenBannerId != bannerDocId) {
        await FirebaseFirestore.instance.collection('hug_market_bannerlar').doc(duzenlenenBannerId).delete();
      }

      if (!mounted) return;
      final bannerAdi = bannerKategori.isEmpty ? 'Kategorisiz' : kategoriler[bannerKategori];
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(duzenlenenBannerId != null ? 'BANNER GUNCELLENDI: $bannerAdi OK' : 'BANNER YAYINDA: $bannerAdi OK')));
      bannerDuzenlemeIptal();
    } catch (e, s) {
      print('BANNER HATA: $e $s');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e'), duration: const Duration(seconds: 5)));
    }
    if (mounted) setState(() => bannerYukleniyor = false);
  }

  Future<void> bannerToggle(String docId, bool current) async {
    await FirebaseFirestore.instance.collection('hug_market_bannerlar').doc(docId).update({'aktif': !current});
  }

  Future<void> bannerSil(String docId) async {
    final confirm = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Silinsin mi?'), content: const Text('Bu banner silinecek, eski banner geri gelecek'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Iptal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))]));
    if (confirm != true) return;
    await FirebaseFirestore.instance.collection('hug_market_bannerlar').doc(docId).delete();
    if (duzenlenenBannerId == docId) bannerDuzenlemeIptal();
  }

  void kategoriBannerFormaDoldur(String docId, Map<String, dynamic> d) {
    setState(() {
      duzenlenenKategoriBannerId = docId;
      kategoriBannerKategori = kategoriler.containsKey(d['kategori']) ? d['kategori'] : (kategoriler.containsKey(docId) ? docId : 'iklimlendirme');
      kategoriBannerAktif = d['aktif'] == true;
      mevcutKategoriBannerResimUrl = (d['imageUrl'] ?? '').toString();
      mevcutKategoriBannerResimPath = (d['imagePath'] ?? '').toString();
      kategoriBannerResim = null; kategoriBannerBytes = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kategori banneri duzenleme modunda, form doldu')));
  }

  void kategoriBannerDuzenlemeIptal() {
    setState(() {
      duzenlenenKategoriBannerId = null; mevcutKategoriBannerResimUrl = ''; mevcutKategoriBannerResimPath = '';
      kategoriBannerResim = null; kategoriBannerBytes = null; kategoriBannerAktif = true;
    });
  }

  // YENI: KATEGORI BANNERI KAYDET (KATEGORI SAYFASININ EN USTU)
  Future<void> kategoriBannerKaydet() async {
    if (kategoriBannerResim == null && duzenlenenKategoriBannerId == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Once kategori banner resmini sec'))); return; }
    setState(() => kategoriBannerYukleniyor = true);
    try {
      String yol = mevcutKategoriBannerResimPath;
      if (kategoriBannerResim != null && kategoriBannerBytes != null) {
        final minio = _minioClient();
        yol = 'images/kategori-bannerlar/$kategoriBannerKategori-${DateTime.now().millisecondsSinceEpoch}-${kategoriBannerResim!.name}';
        await minio.putObject('ustam-gelsin-medya', yol, Stream.value(kategoriBannerBytes!), size: kategoriBannerBytes!.length, metadata: {'Content-Type': _contentTypeFromName(kategoriBannerResim!.name)});
      }

      await FirebaseFirestore.instance.collection('hug_market_kategori_bannerlar').doc(kategoriBannerKategori).set({
        'kategori': kategoriBannerKategori,
        'imagePath': yol,
        'imageUrl': 'https://cdn.hemenustamgelsin.com/$yol',
        'aktif': kategoriBannerAktif,
        'tarih': FieldValue.serverTimestamp(),
      });
      if (duzenlenenKategoriBannerId != null && duzenlenenKategoriBannerId != kategoriBannerKategori) {
        await FirebaseFirestore.instance.collection('hug_market_kategori_bannerlar').doc(duzenlenenKategoriBannerId).delete();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(duzenlenenKategoriBannerId != null ? 'KATEGORI BANNERI GUNCELLENDI: ${kategoriler[kategoriBannerKategori]} OK' : 'KATEGORI BANNERI YAYINDA: ${kategoriler[kategoriBannerKategori]} OK')));
      kategoriBannerDuzenlemeIptal();
    } catch (e, s) {
      print('KATEGORI BANNER HATA: $e $s');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e'), duration: const Duration(seconds: 5)));
    }
    if (mounted) setState(() => kategoriBannerYukleniyor = false);
  }

  Future<void> kategoriBannerToggle(String docId, bool current) async {
    await FirebaseFirestore.instance.collection('hug_market_kategori_bannerlar').doc(docId).update({'aktif': !current});
  }

  Future<void> kategoriBannerSil(String docId) async {
    final confirm = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Silinsin mi?'), content: const Text('Bu kategori banneri silinecek'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Iptal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))]));
    if (confirm != true) return;
    await FirebaseFirestore.instance.collection('hug_market_kategori_bannerlar').doc(docId).delete();
    if (duzenlenenKategoriBannerId == docId) kategoriBannerDuzenlemeIptal();
  }

  void urunFormaDoldur(String docId, Map<String, dynamic> d) {
    setState(() {
      duzenlenenUrunId = docId;
      adController.text = (d['ad'] ?? '').toString();
      markaController.text = (d['marka'] ?? '').toString();
      cozumOrtagiController.text = (d['cozumOrtagi'] ?? '').toString();
      detayController.text = (d['detay'] ?? '').toString();
      fiyatController.text = _sayiYaz(d['fiyat']);
      komisyonController.text = _sayiYaz(d['komisyon']);
      siraController.text = (d['sira'] ?? 1).toString();
      seciliKategori = kategoriler.containsKey(d['kategori']) ? d['kategori'] : 'iklimlendirme';
      final liste = altKategoriler[seciliKategori] ?? altKategoriler['iklimlendirme']!;
      seciliAltKategori = liste.contains(d['altKategori']) ? d['altKategori'] : liste.first;
      satisTipi = d['satisTipi'] == 'kesif' ? 'kesif' : 'direkt';
      kesifTipi = kesifTipleri.containsKey(d['kesifTipi']) ? d['kesifTipi'] : 'ges';
      aktif = d['aktif'] == true;
      mevcutUrunResimUrl = (d['imageUrl'] ?? '').toString();
      mevcutUrunResimPath = (d['imagePath'] ?? '').toString();
      secilenResim = null; resimBytes = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Urun duzenleme modunda, en ustteki form doldu')));
  }

  void urunDuzenlemeIptal() {
    setState(() {
      duzenlenenUrunId = null; mevcutUrunResimUrl = ''; mevcutUrunResimPath = '';
      adController.clear(); markaController.clear(); cozumOrtagiController.clear(); detayController.clear();
      fiyatController.clear(); komisyonController.clear(); siraController.text = "1";
      secilenResim = null; resimBytes = null; aktif = true;
    });
  }

  Future<void> urunKaydet() async {
    if (secilenResim == null && duzenlenenUrunId == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Once resim sec kanka'))); return; }
    if (adController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Baslik zorunlu kanka'))); return; }
    if (satisTipi == 'direkt' && fiyatController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fiyat zorunlu kanka'))); return; }
    if (satisTipi == 'kesif' && cozumOrtagiController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cozum ortagi adi zorunlu kanka'))); return; }

    setState(() => yukleniyor = true);
    try {
      final ad = adController.text.trim();
      final slug = duzenlenenUrunId ?? (slugify(ad, lowercase: true, delimiter: '-') + '-${DateTime.now().millisecondsSinceEpoch}');
      String? imagePath = mevcutUrunResimPath.isNotEmpty ? mevcutUrunResimPath : null;
      if (secilenResim != null) {
        imagePath = await resimYukle();
        if (imagePath == null) throw Exception('Resim yuklenemedi');
      }
      if (imagePath == null) throw Exception('Resim yuklenemedi');

      await FirebaseFirestore.instance.collection('hug_market_urunler').doc(slug).set({
        'ad': ad,
        'marka': markaController.text.trim(),
        'cozumOrtagi': cozumOrtagiController.text.trim(),
        'detay': detayController.text.trim(),
        'satisTipi': satisTipi,
        'kesifTipi': satisTipi == 'kesif' ? kesifTipi : '',
        'fiyat': satisTipi == 'direkt' ? (num.tryParse(fiyatController.text.trim().replaceAll('.', '').replaceAll(',', '.')) ?? 0) : 0,
        'komisyon': num.tryParse(komisyonController.text.trim().replaceAll('.', '').replaceAll(',', '.')) ?? 0,
        'kategori': seciliKategori,
        'altKategori': seciliAltKategori,
        'slug': slug,
        'imagePath': imagePath,
        'imageUrl': 'https://cdn.hemenustamgelsin.com/$imagePath',
        'sira': int.tryParse(siraController.text) ?? 0,
        'aktif': aktif,
        if (duzenlenenUrunId == null) 'tarih': FieldValue.serverTimestamp(),
        'guncellemeTarihi': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(duzenlenenUrunId != null ? 'URUN GUNCELLENDI: $ad OK' : 'URUN YAYINDA: $ad OK')));
      urunDuzenlemeIptal();
    } catch (e, s) {
      print('URUN HATA: $e $s');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e'), duration: const Duration(seconds: 5)));
    }
    if (mounted) setState(() => yukleniyor = false);
  }

  Future<void> toggleAktif(String docId, bool current) async {
    await FirebaseFirestore.instance.collection('hug_market_urunler').doc(docId).update({'aktif': !current});
  }

  Future<void> silUrun(String docId) async {
    final confirm = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Silinsin mi?'), content: const Text('Bu urun kaydi silinecek'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Iptal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))]));
    if (confirm != true) return;
    await FirebaseFirestore.instance.collection('hug_market_urunler').doc(docId).delete();
    if (duzenlenenUrunId == docId) urunDuzenlemeIptal();
  }

  InputDecoration _dec(String label, String hint) => InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
    hintStyle: const TextStyle(color: Colors.white38),
    filled: true,
    fillColor: const Color(0xFF0F0F0F),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Colors.white24)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Colors.orange)),
  );

  Widget _vazgecButonu(VoidCallback onPressed) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: OutlinedButton(onPressed: onPressed, style: OutlinedButton.styleFrom(foregroundColor: Colors.white, backgroundColor: const Color(0xFF0B1F3A), side: const BorderSide(color: Colors.white24), minimumSize: const Size(double.infinity, 48)), child: const Text('VAZGEÇ - YENİ KAYIT MODUNA DÖN', style: TextStyle(fontWeight: FontWeight.bold))),
  );

  Widget _kayitKarti({
    required Widget leading,
    required String title,
    required String subtitle,
    required bool secili,
    required VoidCallback onTap,
    required List<Widget> actions,
    Color? subtitleColor,
    Color background = const Color(0xFF0F0F0F),
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12), border: Border.all(color: secili ? Colors.orange : Colors.white12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  leading,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(subtitle, style: TextStyle(color: subtitleColor ?? Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ikonButon(IconData icon, Color color, VoidCallback onPressed) {
    return IconButton(icon: Icon(icon, color: color), onPressed: onPressed, visualDensity: VisualDensity.compact, padding: const EdgeInsets.all(6), constraints: const BoxConstraints());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(14), border: Border.all(color: duzenlenenUrunId != null ? Colors.orange : Colors.white12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(duzenlenenUrunId != null ? 'Ürün Düzenle' : 'Yeni Ürün Ekle', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 14),

                      InkWell(
                        onTap: () async {
                          final r = await ImagePicker().pickImage(source: ImageSource.gallery);
                          if (r != null) {
                            final b = await r.readAsBytes();
                            setState(() { secilenResim = r; resimBytes = b; });
                          }
                        },
                        child: Container(
                          height: 200,
                          decoration: BoxDecoration(color: const Color(0xFF0F0F0F), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.orange.withOpacity(0.6))),
                          child: resimBytes != null
                              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(resimBytes!, fit: BoxFit.contain, width: double.infinity))
                              : mevcutUrunResimUrl.isNotEmpty
                              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(mevcutUrunResimUrl, fit: BoxFit.contain, width: double.infinity, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54)))
                              : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate_outlined, color: Colors.orange, size: 42), SizedBox(height: 8), Text('ÜRÜN RESMİ SEÇ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
                        ),
                      ),
                      if (secilenResim != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(secilenResim!.name, style: const TextStyle(color: Colors.white54, fontSize: 12), overflow: TextOverflow.ellipsis)),
                      if (secilenResim == null && duzenlenenUrunId != null) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Resme dokunmazsan eski resim kalır, değiştirmek için resme bas', style: TextStyle(color: Colors.white54, fontSize: 12))),
                      const SizedBox(height: 14),

                      TextField(controller: adController, style: const TextStyle(color: Colors.white), decoration: _dec('ÜRÜN BAŞLIĞI *', 'Örn: 9000 BTU Inverter Klima A++')),
                      const SizedBox(height: 12),

                      TextField(controller: markaController, style: const TextStyle(color: Colors.white), decoration: _dec('MARKA / FİRMA', 'Ürün markası')),
                      const SizedBox(height: 12),

                      TextField(controller: cozumOrtagiController, style: const TextStyle(color: Colors.white), decoration: _dec('ÇÖZÜM ORTAĞI ADI', 'Formda ve üründe görünecek firma adı')),
                      const SizedBox(height: 12),

                      DropdownButtonFormField<String>(
                        value: seciliKategori,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF1A1A1A),
                        style: const TextStyle(color: Colors.white),
                        decoration: _dec('KATEGORİ', ''),
                        items: kategoriler.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(color: Colors.white)))).toList(),
                        onChanged: (v) => setState(() {
                          seciliKategori = v ?? 'iklimlendirme';
                          seciliAltKategori = (altKategoriler[seciliKategori] ?? altKategoriler['iklimlendirme']!).first;
                        }),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey(seciliKategori),
                        value: seciliAltKategoriler.contains(seciliAltKategori) ? seciliAltKategori : seciliAltKategoriler.first,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF1A1A1A),
                        style: const TextStyle(color: Colors.white),
                        decoration: _dec('ALT KATEGORİ', ''),
                        items: seciliAltKategoriler.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(color: Colors.white)))).toList(),
                        onChanged: (v) => setState(() => seciliAltKategori = v ?? seciliAltKategoriler.first),
                      ),
                      const SizedBox(height: 12),

                      TextField(controller: detayController, maxLines: 4, style: const TextStyle(color: Colors.white), decoration: _dec('ÜRÜN AÇIKLAMASI / ÖZELLİKLERİ', 'Örn: 9000 BTU • A++ • WiFi • Montaj dahil')),
                      const SizedBox(height: 12),

                      // SATIS TIPI
                      const Text('SATIŞ TİPİ', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: ChoiceChip(label: const Text('Direkt Satış'), selected: satisTipi == 'direkt', selectedColor: Colors.orange, onSelected: (_) => setState(() => satisTipi = 'direkt'))),
                        const SizedBox(width: 8),
                        Expanded(child: ChoiceChip(label: const Text('Keşif ile Fiyatlandır'), selected: satisTipi == 'kesif', selectedColor: Colors.orange, onSelected: (_) => setState(() => satisTipi = 'kesif'))),
                      ]),
                      const SizedBox(height: 12),

                      if (satisTipi == 'kesif') ...[
                        DropdownButtonFormField<String>(
                          value: kesifTipi,
                          isExpanded: true,
                          dropdownColor: const Color(0xFF1A1A1A),
                          style: const TextStyle(color: Colors.white),
                          decoration: _dec('KEŞİF FORMU TİPİ *', ''),
                          items: kesifTipleri.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(color: Colors.white)))).toList(),
                          onChanged: (v) => setState(() => kesifTipi = v ?? 'ges'),
                        ),
                        const SizedBox(height: 12),
                        const Text('Bu üründe fiyat gösterilmeyecek, müşteriye Keşif Formu Doldur butonu çıkacak.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                        const SizedBox(height: 12),
                      ],

                      Row(children: [
                        if (satisTipi == 'direkt') ...[
                          Expanded(flex: 2, child: TextField(controller: fiyatController, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold), decoration: _dec('FİYAT TL *', 'Örn: 24500'))),
                          const SizedBox(width: 12),
                        ],
                        Expanded(child: TextField(controller: siraController, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: _dec('SIRA', '1 en üst'))),
                      ]),
                      const SizedBox(height: 12),
                      TextField(controller: komisyonController, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold), decoration: _dec('KOMİSYONUMUZ TL (adet başı)', 'Örn: split klima 2000 - müşteriye görünmez')),
                      const SizedBox(height: 8),
                      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Aktif (sitede görünsün)', style: TextStyle(color: Colors.white)), value: aktif, activeColor: Colors.orange, onChanged: (v) => setState(() => aktif = v)),
                      const SizedBox(height: 10),
                      yukleniyor
                          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
                          : ElevatedButton(onPressed: urunKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: Text(duzenlenenUrunId != null ? 'ÜRÜNÜ GÜNCELLE' : 'ÜRÜNÜ YAYINLA', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                      if (duzenlenenUrunId != null) _vazgecButonu(urunDuzenlemeIptal),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // YENI: COZUM ORTAGI FIRMA BILGILERI (SATICI)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.orange.withOpacity(0.5))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(duzenlenenOrtakId != null ? 'Çözüm Ortağı Düzenle' : 'Çözüm Ortağı Firma Bilgileri (Satıcı)', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 6),
                      const Text('Bu bilgiler ödeme ekranında satıcı olarak ve mesafeli satış sözleşmesinde görünür. Firma adı, üründeki Çözüm Ortağı Adı ile aynı olmalı.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 14),
                      TextField(controller: ortakFirmaController, style: const TextStyle(color: Colors.white), decoration: _dec('FİRMA ADI (KISA) *', 'Örn: EGELAM')),
                      const SizedBox(height: 12),
                      TextField(controller: ortakUnvanController, style: const TextStyle(color: Colors.white), decoration: _dec('TAM TİCARİ UNVAN *', 'Örn: EGELAM MÜHENDİSLİK LİMİTED ŞİRKETİ')),
                      const SizedBox(height: 12),
                      TextField(controller: ortakAdresController, maxLines: 2, style: const TextStyle(color: Colors.white), decoration: _dec('ADRES', 'Mahalle, cadde, no, ilçe / il')),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: TextField(controller: ortakVergiDairesiController, style: const TextStyle(color: Colors.white), decoration: _dec('VERGİ DAİRESİ', 'Örn: Turgutlu'))),
                        const SizedBox(width: 12),
                        Expanded(child: TextField(controller: ortakVergiNoController, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: _dec('VERGİ NO', '10 haneli'))),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: TextField(controller: ortakTelefonController, keyboardType: TextInputType.phone, style: const TextStyle(color: Colors.white), decoration: _dec('TELEFON', 'Sözleşmede görünecek'))),
                        const SizedBox(width: 12),
                        Expanded(child: TextField(controller: ortakEmailController, keyboardType: TextInputType.emailAddress, style: const TextStyle(color: Colors.white), decoration: _dec('E-POSTA', 'Sözleşmede görünecek'))),
                      ]),
                      const SizedBox(height: 12),
                      TextField(controller: ortakIbanController, style: const TextStyle(color: Colors.white), decoration: _dec('IBAN', 'Parayı göndereceğimiz hesap')),
                      const SizedBox(height: 12),
                      TextField(controller: ortakYetkiliController, style: const TextStyle(color: Colors.white), decoration: _dec('YETKİLİ KİŞİ', 'Sözleşmeyi imzalayan')),
                      const SizedBox(height: 14),
                      ortakYukleniyor
                          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
                          : ElevatedButton(onPressed: ortakKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: Text(duzenlenenOrtakId != null ? 'ORTAĞI GÜNCELLE' : 'ORTAK BİLGİLERİNİ KAYDET', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                      if (duzenlenenOrtakId != null) _vazgecButonu(ortakDuzenlemeIptal),
                      const SizedBox(height: 16),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance.collection('hug_market_cozum_ortaklari').snapshots(),
                        builder: (context, snap) {
                          if (!snap.hasData) return const SizedBox.shrink();
                          final docs = snap.data!.docs;
                          if (docs.isEmpty) return const Text('Henüz ortak kaydı yok', style: TextStyle(color: Colors.white54));
                          return Column(
                            children: docs.map((doc) {
                              final d = doc.data() as Map<String, dynamic>;
                              final eksik = (d['vergiNo'] ?? '').toString().isEmpty || (d['telefon'] ?? '').toString().isEmpty || (d['iban'] ?? '').toString().isEmpty;
                              return _kayitKarti(
                                leading: Icon(Icons.business_outlined, color: eksik ? Colors.red : Colors.green, size: 36),
                                title: (d['firmaAdi'] ?? doc.id).toString(),
                                subtitle: eksik ? 'EKSİK BİLGİ VAR - düzenlemek için dokun' : (d['unvan'] ?? '').toString(),
                                subtitleColor: eksik ? Colors.red : null,
                                secili: duzenlenenOrtakId == doc.id,
                                onTap: () => ortakFormaDoldur(doc.id, d),
                                actions: [
                                  _ikonButon(Icons.edit, Colors.orange, () => ortakFormaDoldur(doc.id, d)),
                                  _ikonButon(Icons.delete, Colors.red, () => ortakSil(doc.id)),
                                ],
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // COZUM ORTAGI BANNERI (ANA SAYFA + HUG MARKET)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.orange.withOpacity(0.5))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(duzenlenenBannerId != null ? 'Kategori Bannerı Düzenle (Çözüm Ortağı)' : 'Kategori Bannerı (Çözüm Ortağı)', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 6),
                      const Text('Seçtiğin kategorinin sayfasındaki eski bannerın yerine bu görsel çıkar. Kapatırsan eski banner geri gelir.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: bannerKategori,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF1A1A1A),
                        style: const TextStyle(color: Colors.white),
                        decoration: _dec('BANNER KATEGORİSİ', ''),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Kategorisiz (Sadece Banner)', style: TextStyle(color: Colors.white))),
                          ...kategoriler.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(color: Colors.white)))),
                        ],
                        onChanged: (v) => setState(() => bannerKategori = v ?? ''),
                      ),
                      const SizedBox(height: 12),
                      TextField(controller: bannerFirmaController, style: const TextStyle(color: Colors.white), decoration: _dec('FİRMA ADI', 'Örn: EGELAM Elektrik Aydınlatma')),
                      const SizedBox(height: 12),
                      TextField(controller: bannerAltBaslikController, style: const TextStyle(color: Colors.white), decoration: _dec('ALT BAŞLIK (SEKTÖR)', 'Örn: Isıtma, Soğutma & İklimlendirme')),
                      const SizedBox(height: 12),
                      const Text('GÖSTERİM YERİ', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: ChoiceChip(label: const Text('Ana Sayfa'), selected: bannerGosterimYeri == 'ana_sayfa', selectedColor: Colors.orange, onSelected: (_) => setState(() => bannerGosterimYeri = 'ana_sayfa'))),
                        const SizedBox(width: 8),
                        Expanded(child: ChoiceChip(label: const Text('HUG Market'), selected: bannerGosterimYeri == 'hug_market', selectedColor: Colors.orange, onSelected: (_) => setState(() => bannerGosterimYeri = 'hug_market'))),
                        const SizedBox(width: 8),
                        Expanded(child: ChoiceChip(label: const Text('İkisi de'), selected: bannerGosterimYeri == 'ikisi', selectedColor: Colors.orange, onSelected: (_) => setState(() => bannerGosterimYeri = 'ikisi'))),
                      ]),
                      const SizedBox(height: 12),
                      TextField(controller: bannerSiraController, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: _dec('SIRA', '1 en üst')),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () async {
                          final r = await ImagePicker().pickImage(source: ImageSource.gallery);
                          if (r != null) {
                            final b = await r.readAsBytes();
                            setState(() { bannerResim = r; bannerBytes = b; });
                          }
                        },
                        child: Container(
                          height: 160,
                          decoration: BoxDecoration(color: const Color(0xFF0F0F0F), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.orange.withOpacity(0.6))),
                          child: bannerBytes != null
                              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(bannerBytes!, fit: BoxFit.contain, width: double.infinity))
                              : mevcutBannerResimUrl.isNotEmpty
                              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(mevcutBannerResimUrl, fit: BoxFit.contain, width: double.infinity, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54)))
                              : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.view_carousel_outlined, color: Colors.orange, size: 42), SizedBox(height: 8), Text('BANNER RESMİ SEÇ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
                        ),
                      ),
                      if (bannerResim != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(bannerResim!.name, style: const TextStyle(color: Colors.white54, fontSize: 12), overflow: TextOverflow.ellipsis)),
                      if (bannerResim == null && duzenlenenBannerId != null) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Resme dokunmazsan eski resim kalır, değiştirmek için resme bas', style: TextStyle(color: Colors.white54, fontSize: 12))),
                      const SizedBox(height: 8),
                      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Aktif (sitede görünsün)', style: TextStyle(color: Colors.white)), value: bannerAktif, activeColor: Colors.orange, onChanged: (v) => setState(() => bannerAktif = v)),
                      const SizedBox(height: 10),
                      bannerYukleniyor
                          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
                          : ElevatedButton(onPressed: bannerKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: Text(duzenlenenBannerId != null ? 'BANNERI GÜNCELLE' : 'BANNERI YAYINLA', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                      if (duzenlenenBannerId != null) _vazgecButonu(bannerDuzenlemeIptal),
                      const SizedBox(height: 16),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance.collection('hug_market_bannerlar').snapshots(),
                        builder: (context, snap) {
                          if (!snap.hasData) return const SizedBox.shrink();
                          final docs = snap.data!.docs;
                          if (docs.isEmpty) return const Text('Henüz banner yok', style: TextStyle(color: Colors.white54));
                          return Column(
                            children: docs.map((doc) {
                              final d = doc.data() as Map<String, dynamic>;
                              return _kayitKarti(
                                leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(d['imageUrl'] ?? '', width: 80, height: 44, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54))),
                                title: kategoriler[doc.id] ?? ((d['kategori'] ?? '').toString().isEmpty ? 'Kategorisiz' : doc.id),
                                subtitle: '${(d['firma'] ?? '').toString()} | ${(d['altBaslik'] ?? '').toString()} | ${(d['gosterimYeri'] ?? '').toString()} | Sıra: ${(d['sira'] ?? '').toString()}',
                                secili: duzenlenenBannerId == doc.id,
                                onTap: () => bannerFormaDoldur(doc.id, d),
                                actions: [
                                  _ikonButon(Icons.edit, Colors.orange, () => bannerFormaDoldur(doc.id, d)),
                                  _ikonButon(d['aktif'] == true ? Icons.visibility : Icons.visibility_off, d['aktif'] == true ? Colors.green : Colors.grey, () => bannerToggle(doc.id, d['aktif'] == true)),
                                  _ikonButon(Icons.delete, Colors.red, () => bannerSil(doc.id)),
                                ],
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Mevcut Ürünler', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('hug_market_urunler').orderBy('sira').snapshots(),
                  builder: (context, snap) {
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: Colors.orange));
                    final docs = snap.data!.docs;
                    if (docs.isEmpty) return const Text('Henüz ürün yok', style: TextStyle(color: Colors.white54));
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: docs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final d = docs[i].data() as Map<String, dynamic>;
                        final id = docs[i].id;
                        final kesifMi = d['satisTipi'] == 'kesif';
                        final komisyon = (d['komisyon'] as num? ?? 0);
                        return _kayitKarti(
                          background: const Color(0xFF1A1A1A),
                          leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(d['imageUrl'] ?? '', width: 60, height: 60, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54))),
                          title: (d['ad'] ?? '').toString(),
                          subtitle: kesifMi ? '${d['altKategori']} | KEŞİF: ${d['kesifTipi']} | ${d['cozumOrtagi'] ?? ''} | Komisyon: $komisyon TL | Sıra: ${d['sira']}' : '${d['altKategori']} | ${d['fiyat']} TL | Komisyon: $komisyon TL | Sıra: ${d['sira']}',
                          secili: duzenlenenUrunId == id,
                          onTap: () => urunFormaDoldur(id, d),
                          actions: [
                            _ikonButon(Icons.edit, Colors.orange, () => urunFormaDoldur(id, d)),
                            _ikonButon(d['aktif'] == true ? Icons.visibility : Icons.visibility_off, d['aktif'] == true ? Colors.green : Colors.grey, () => toggleAktif(id, d['aktif'] == true)),
                            _ikonButon(Icons.delete, Colors.red, () => silUrun(id)),
                          ],
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 24),

                // YENI: KATEGORI BANNERI (KATEGORI SAYFASININ EN USTU)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.orange.withOpacity(0.5))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(duzenlenenKategoriBannerId != null ? 'Kategori Bannerı Düzenle (Sayfanın En Üstü)' : 'Kategori Bannerı (Sayfanın En Üstü)', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 6),
                      const Text('Seçtiğin kategorinin sayfasına girince en üstte bu görsel çıkar. Çözüm ortağı bannerından ayrıdır. Resim alana otomatik sığar, ölçü ayarlaman gerekmez.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: kategoriBannerKategori,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF1A1A1A),
                        style: const TextStyle(color: Colors.white),
                        decoration: _dec('KATEGORİ', ''),
                        items: kategoriler.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(color: Colors.white)))).toList(),
                        onChanged: (v) => setState(() => kategoriBannerKategori = v ?? 'iklimlendirme'),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () async {
                          final r = await ImagePicker().pickImage(source: ImageSource.gallery);
                          if (r != null) {
                            final b = await r.readAsBytes();
                            setState(() { kategoriBannerResim = r; kategoriBannerBytes = b; });
                          }
                        },
                        child: Container(
                          height: 160,
                          decoration: BoxDecoration(color: const Color(0xFF0F0F0F), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.orange.withOpacity(0.6))),
                          child: kategoriBannerBytes != null
                              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(kategoriBannerBytes!, fit: BoxFit.contain, width: double.infinity))
                              : mevcutKategoriBannerResimUrl.isNotEmpty
                              ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(mevcutKategoriBannerResimUrl, fit: BoxFit.contain, width: double.infinity, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54)))
                              : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.image_outlined, color: Colors.orange, size: 42), SizedBox(height: 8), Text('KATEGORİ BANNER RESMİ SEÇ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
                        ),
                      ),
                      if (kategoriBannerResim != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(kategoriBannerResim!.name, style: const TextStyle(color: Colors.white54, fontSize: 12), overflow: TextOverflow.ellipsis)),
                      if (kategoriBannerResim == null && duzenlenenKategoriBannerId != null) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Resme dokunmazsan eski resim kalır, değiştirmek için resme bas', style: TextStyle(color: Colors.white54, fontSize: 12))),
                      const SizedBox(height: 8),
                      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Aktif (sitede görünsün)', style: TextStyle(color: Colors.white)), value: kategoriBannerAktif, activeColor: Colors.orange, onChanged: (v) => setState(() => kategoriBannerAktif = v)),
                      const SizedBox(height: 10),
                      kategoriBannerYukleniyor
                          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
                          : ElevatedButton(onPressed: kategoriBannerKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: Text(duzenlenenKategoriBannerId != null ? 'KATEGORİ BANNERINI GÜNCELLE' : 'KATEGORİ BANNERINI YAYINLA', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                      if (duzenlenenKategoriBannerId != null) _vazgecButonu(kategoriBannerDuzenlemeIptal),
                      const SizedBox(height: 16),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance.collection('hug_market_kategori_bannerlar').snapshots(),
                        builder: (context, snap) {
                          if (!snap.hasData) return const SizedBox.shrink();
                          final docs = snap.data!.docs;
                          if (docs.isEmpty) return const Text('Henüz kategori bannerı yok', style: TextStyle(color: Colors.white54));
                          return Column(
                            children: docs.map((doc) {
                              final d = doc.data() as Map<String, dynamic>;
                              return _kayitKarti(
                                leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(d['imageUrl'] ?? '', width: 80, height: 44, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54))),
                                title: kategoriler[doc.id] ?? doc.id,
                                subtitle: d['aktif'] == true ? 'Aktif' : 'Kapalı',
                                secili: duzenlenenKategoriBannerId == doc.id,
                                onTap: () => kategoriBannerFormaDoldur(doc.id, d),
                                actions: [
                                  _ikonButon(Icons.edit, Colors.orange, () => kategoriBannerFormaDoldur(doc.id, d)),
                                  _ikonButon(d['aktif'] == true ? Icons.visibility : Icons.visibility_off, d['aktif'] == true ? Colors.green : Colors.grey, () => kategoriBannerToggle(doc.id, d['aktif'] == true)),
                                  _ikonButon(Icons.delete, Colors.red, () => kategoriBannerSil(doc.id)),
                                ],
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
