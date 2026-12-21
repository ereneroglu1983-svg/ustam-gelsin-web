import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:minio/minio.dart';
import 'package:ustam_gelsin/env.dart';
import 'package:slugify/slugify.dart';

// lib/features/admin/screens/urun_ekle_view.dart - V7 KESIF + COZUM ORTAGI + BANNER + ORTAK FIRMA BILGILERI + KOMISYON + KATEGORI BANNERI
// Sira: Resim -> Baslik -> Marka -> Cozum Ortagi -> Kategori -> Aciklama -> Satis Tipi -> Fiyat/Kesif -> Komisyon
// Cozum Ortgi Banneri: hug_market_bannerlar/{kategoriSlug} -> imageUrl, firma, aktif (ana sayfa + hug market)
// Kategori Banneri: hug_market_kategori_bannerlar/{kategoriSlug} -> imageUrl, aktif (kategori sayfasinin en ustu)
// Ortak: hug_market_cozum_ortaklari/{slug} -> firmaAdi, unvan, adres, vergiDairesi, vergiNo, telefon, email, iban, yetkili
// Komisyon: urunde 'komisyon' alani, adet basina bize kalacak sabit tutar (orn: split klima 2000)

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

  final List<String> iklimAltKategoriler = const [
    'Klima Sistemleri',
    'Isı Pompası Sistemleri',
    'Kombi & Kazan Sistemleri',
    'Yerden Isıtma',
    'Radyatör & Panel Sistemleri',
    'Havalandırma Sistemleri',
    'VRF & Merkezi Sistemler',
    'İklimlendirme Otomasyonu',
  ];

  // KESIF TIPLERI
  final Map<String, String> kesifTipleri = const {
    'ges': 'GES – Güneş Enerjisi Sistemi',
    'sarj': 'Elektrikli Araç Şarj İstasyonu',
    'multi': 'Multi Klima',
    'isi-pompasi': 'Isı Pompası',
    'kaset': 'Kaset Tipi Klima',
    'vrf': 'VRF Sistem',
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
  String bannerKategori = 'iklimlendirme';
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

  // YENI: ORTAK FIRMA BILGILERI KAYDET
  Future<void> ortakKaydet() async {
    final firma = ortakFirmaController.text.trim();
    if (firma.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Firma adi zorunlu kanka'))); return; }
    if (ortakUnvanController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ticari unvan zorunlu kanka'))); return; }

    setState(() => ortakYukleniyor = true);
    try {
      final slug = slugify(firma, lowercase: true, delimiter: '-');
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ORTAK KAYDEDILDI: $firma OK')));
    } catch (e, s) {
      print('ORTAK HATA: $e $s');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e'), duration: const Duration(seconds: 5)));
    }
    if (mounted) setState(() => ortakYukleniyor = false);
  }

  void ortakFormaDoldur(Map<String, dynamic> d) {
    setState(() {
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
  }

  Future<void> ortakSil(String docId) async {
    final confirm = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Silinsin mi?'), content: const Text('Bu cozum ortagi kaydi silinecek'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Iptal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil'))]));
    if (confirm != true) return;
    await FirebaseFirestore.instance.collection('hug_market_cozum_ortaklari').doc(docId).delete();
  }

  Future<String?> resimYukle() async {
    if (secilenResim == null || resimBytes == null) return null;
    final minio = _minioClient();
    final yol = 'images/urunler/${secilenResim!.name}';
    await minio.putObject('ustam-gelsin-medya', yol, Stream.value(resimBytes!), size: resimBytes!.length, metadata: {'Content-Type': _contentTypeFromName(secilenResim!.name)});
    return yol;
  }

  Future<void> bannerKaydet() async {
    if (bannerResim == null || bannerBytes == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Once banner resmini sec kanka'))); return; }
    setState(() => bannerYukleniyor = true);
    try {
      final minio = _minioClient();
      final yol = 'images/bannerlar/$bannerKategori-${DateTime.now().millisecondsSinceEpoch}-${bannerResim!.name}';
      await minio.putObject('ustam-gelsin-medya', yol, Stream.value(bannerBytes!), size: bannerBytes!.length, metadata: {'Content-Type': _contentTypeFromName(bannerResim!.name)});

      await FirebaseFirestore.instance.collection('hug_market_bannerlar').doc(bannerKategori).set({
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

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('BANNER YAYINDA: ${kategoriler[bannerKategori]} OK')));
      setState(() { bannerResim = null; bannerBytes = null; });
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
  }

  // YENI: KATEGORI BANNERI KAYDET (KATEGORI SAYFASININ EN USTU)
  Future<void> kategoriBannerKaydet() async {
    if (kategoriBannerResim == null || kategoriBannerBytes == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Once kategori banner resmini sec'))); return; }
    setState(() => kategoriBannerYukleniyor = true);
    try {
      final minio = _minioClient();
      final yol = 'images/kategori-bannerlar/$kategoriBannerKategori-${DateTime.now().millisecondsSinceEpoch}-${kategoriBannerResim!.name}';
      await minio.putObject('ustam-gelsin-medya', yol, Stream.value(kategoriBannerBytes!), size: kategoriBannerBytes!.length, metadata: {'Content-Type': _contentTypeFromName(kategoriBannerResim!.name)});

      await FirebaseFirestore.instance.collection('hug_market_kategori_bannerlar').doc(kategoriBannerKategori).set({
        'kategori': kategoriBannerKategori,
        'imagePath': yol,
        'imageUrl': 'https://cdn.hemenustamgelsin.com/$yol',
        'aktif': kategoriBannerAktif,
        'tarih': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('KATEGORI BANNERI YAYINDA: ${kategoriler[kategoriBannerKategori]} OK')));
      setState(() { kategoriBannerResim = null; kategoriBannerBytes = null; });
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
  }

  Future<void> urunKaydet() async {
    if (secilenResim == null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Once resim sec kanka'))); return; }
    if (adController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Baslik zorunlu kanka'))); return; }
    if (satisTipi == 'direkt' && fiyatController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fiyat zorunlu kanka'))); return; }
    if (satisTipi == 'kesif' && cozumOrtagiController.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cozum ortagi adi zorunlu kanka'))); return; }

    setState(() => yukleniyor = true);
    try {
      final ad = adController.text.trim();
      final slug = slugify(ad, lowercase: true, delimiter: '-') + '-${DateTime.now().millisecondsSinceEpoch}';
      final imagePath = await resimYukle();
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
        'tarih': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('URUN YAYINDA: $ad OK')));
      adController.clear(); markaController.clear(); detayController.clear(); fiyatController.clear(); komisyonController.clear(); siraController.text = "1";
      setState(() { secilenResim = null; resimBytes = null; });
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
                  decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Yeni Ürün Ekle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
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
                              : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate_outlined, color: Colors.orange, size: 42), SizedBox(height: 8), Text('ÜRÜN RESMİ SEÇ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
                        ),
                      ),
                      if (secilenResim != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(secilenResim!.name, style: const TextStyle(color: Colors.white54, fontSize: 12), overflow: TextOverflow.ellipsis)),
                      const SizedBox(height: 14),

                      TextField(controller: adController, style: const TextStyle(color: Colors.white), decoration: _dec('ÜRÜN BAŞLIĞI *', 'Örn: 9000 BTU Inverter Klima A++')),
                      const SizedBox(height: 12),

                      TextField(controller: markaController, style: const TextStyle(color: Colors.white), decoration: _dec('MARKA / FİRMA', 'Ürün markası')),
                      const SizedBox(height: 12),

                      TextField(controller: cozumOrtagiController, style: const TextStyle(color: Colors.white), decoration: _dec('ÇÖZÜM ORTAĞI ADI', 'Formda ve üründe görünecek firma adı')),
                      const SizedBox(height: 12),

                      DropdownButtonFormField<String>(
                        value: seciliKategori,
                        dropdownColor: const Color(0xFF1A1A1A),
                        style: const TextStyle(color: Colors.white),
                        decoration: _dec('KATEGORİ', ''),
                        items: kategoriler.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(color: Colors.white)))).toList(),
                        onChanged: (v) => setState(() => seciliKategori = v ?? 'iklimlendirme'),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: seciliAltKategori,
                        dropdownColor: const Color(0xFF1A1A1A),
                        style: const TextStyle(color: Colors.white),
                        decoration: _dec('ALT KATEGORİ', ''),
                        items: iklimAltKategoriler.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(color: Colors.white)))).toList(),
                        onChanged: (v) => setState(() => seciliAltKategori = v ?? 'Klima Sistemleri'),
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
                          : ElevatedButton(onPressed: urunKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: const Text('ÜRÜNÜ YAYINLA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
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
                      const Text('Çözüm Ortağı Firma Bilgileri (Satıcı)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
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
                          : ElevatedButton(onPressed: ortakKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: const Text('ORTAK BİLGİLERİNİ KAYDET', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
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
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(color: const Color(0xFF0F0F0F), borderRadius: BorderRadius.circular(12), border: Border.all(color: eksik ? Colors.red.withOpacity(0.6) : Colors.white12)),
                                child: ListTile(
                                  onTap: () => ortakFormaDoldur(d),
                                  leading: Icon(Icons.business_outlined, color: eksik ? Colors.red : Colors.green),
                                  title: Text((d['firmaAdi'] ?? doc.id).toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                  subtitle: Text(eksik ? 'EKSİK BİLGİ VAR - düzenlemek için dokun' : (d['unvan'] ?? '').toString(), style: TextStyle(color: eksik ? Colors.red : Colors.white54, fontSize: 12)),
                                  trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => ortakSil(doc.id)),
                                ),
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
                      const Text('Kategori Bannerı (Çözüm Ortağı)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 6),
                      const Text('Seçtiğin kategorinin sayfasındaki eski bannerın yerine bu görsel çıkar. Kapatırsan eski banner geri gelir.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: bannerKategori,
                        dropdownColor: const Color(0xFF1A1A1A),
                        style: const TextStyle(color: Colors.white),
                        decoration: _dec('BANNER KATEGORİSİ', ''),
                        items: kategoriler.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(color: Colors.white)))).toList(),
                        onChanged: (v) => setState(() => bannerKategori = v ?? 'iklimlendirme'),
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
                              : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.view_carousel_outlined, color: Colors.orange, size: 42), SizedBox(height: 8), Text('BANNER RESMİ SEÇ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
                        ),
                      ),
                      if (bannerResim != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(bannerResim!.name, style: const TextStyle(color: Colors.white54, fontSize: 12), overflow: TextOverflow.ellipsis)),
                      const SizedBox(height: 8),
                      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Aktif (sitede görünsün)', style: TextStyle(color: Colors.white)), value: bannerAktif, activeColor: Colors.orange, onChanged: (v) => setState(() => bannerAktif = v)),
                      const SizedBox(height: 10),
                      bannerYukleniyor
                          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
                          : ElevatedButton(onPressed: bannerKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: const Text('BANNERI YAYINLA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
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
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(color: const Color(0xFF0F0F0F), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white12)),
                                child: ListTile(
                                  leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(d['imageUrl'] ?? '', width: 80, height: 44, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54))),
                                  title: Text(kategoriler[doc.id] ?? doc.id, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                  subtitle: Text('${(d['firma'] ?? '').toString()} | ${(d['altBaslik'] ?? '').toString()} | ${(d['gosterimYeri'] ?? '').toString()} | Sıra: ${(d['sira'] ?? '').toString()}', style: const TextStyle(color: Colors.white54)),
                                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                    IconButton(icon: Icon(d['aktif'] == true ? Icons.visibility : Icons.visibility_off, color: d['aktif'] == true ? Colors.green : Colors.grey), onPressed: () => bannerToggle(doc.id, d['aktif'] == true)),
                                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => bannerSil(doc.id)),
                                  ]),
                                ),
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
                        return Container(
                          decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white12)),
                          child: ListTile(
                            leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(d['imageUrl'] ?? '', width: 60, height: 60, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54))),
                            title: Text(d['ad'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            subtitle: Text(kesifMi ? '${d['altKategori']} | KEŞİF: ${d['kesifTipi']} | ${d['cozumOrtagi'] ?? ''} | Komisyon: $komisyon TL | Sıra: ${d['sira']}' : '${d['altKategori']} | ${d['fiyat']} TL | Komisyon: $komisyon TL | Sıra: ${d['sira']}', style: const TextStyle(color: Colors.white54)),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(icon: Icon(d['aktif'] == true ? Icons.visibility : Icons.visibility_off, color: d['aktif'] == true ? Colors.green : Colors.grey), onPressed: () => toggleAktif(id, d['aktif'] == true)),
                              IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => silUrun(id)),
                            ]),
                          ),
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
                      const Text('Kategori Bannerı (Sayfanın En Üstü)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(height: 6),
                      const Text('Seçtiğin kategorinin sayfasına girince en üstte bu görsel çıkar. Çözüm ortağı bannerından ayrıdır. Resim alana otomatik sığar, ölçü ayarlaman gerekmez.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: kategoriBannerKategori,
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
                              : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.image_outlined, color: Colors.orange, size: 42), SizedBox(height: 8), Text('KATEGORİ BANNER RESMİ SEÇ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
                        ),
                      ),
                      if (kategoriBannerResim != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(kategoriBannerResim!.name, style: const TextStyle(color: Colors.white54, fontSize: 12), overflow: TextOverflow.ellipsis)),
                      const SizedBox(height: 8),
                      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Aktif (sitede görünsün)', style: TextStyle(color: Colors.white)), value: kategoriBannerAktif, activeColor: Colors.orange, onChanged: (v) => setState(() => kategoriBannerAktif = v)),
                      const SizedBox(height: 10),
                      kategoriBannerYukleniyor
                          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
                          : ElevatedButton(onPressed: kategoriBannerKaydet, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: const Text('KATEGORİ BANNERINI YAYINLA', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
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
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(color: const Color(0xFF0F0F0F), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white12)),
                                child: ListTile(
                                  leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(d['imageUrl'] ?? '', width: 80, height: 44, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54))),
                                  title: Text(kategoriler[doc.id] ?? doc.id, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                  subtitle: Text(d['aktif'] == true ? 'Aktif' : 'Kapalı', style: const TextStyle(color: Colors.white54)),
                                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                    IconButton(icon: Icon(d['aktif'] == true ? Icons.visibility : Icons.visibility_off, color: d['aktif'] == true ? Colors.green : Colors.grey), onPressed: () => kategoriBannerToggle(doc.id, d['aktif'] == true)),
                                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => kategoriBannerSil(doc.id)),
                                  ]),
                                ),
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