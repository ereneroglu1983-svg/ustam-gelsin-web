import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:minio/minio.dart';
import 'package:ustam_gelsin/env.dart';

// lib/features/hug_market/kesif_formu.dart - V3 SISTEM MESAJLARINA DUSER
// Urun: satisTipi=kesif, kesifTipi=ges|sarj|multi|isi-pompasi|kaset|vrf|kurumsal
// Aralik yok: mahal/arac/oda/kat/kisi/cihaz/kWh/mesafe net sayi yazilir.
// Talep kesif_talepleri + admin_messages (Sistem Mesajlari) ikisine de yazilir.
// KURUMSAL: urun yok, musteri ihtiyacini text yazar, EGELAM alternatifli fiyat doner.

class KesifFormu extends StatefulWidget {
  final Map<String, dynamic> urun;
  const KesifFormu({super.key, required this.urun});
  @override
  State<KesifFormu> createState() => _KesifFormuState();
}

class _KesifFormuState extends State<KesifFormu> {
  final ad = TextEditingController(), tel = TextEditingController(), mail = TextEditingController();
  final il = TextEditingController(), ilce = TextEditingController(), adres = TextEditingController();
  final zaman = TextEditingController(), aciklama = TextEditingController();
  String projeTuru = 'Bireysel', projeDurumu = 'Mevcut yapı';
  bool onay = false, gonderiliyor = false;
  final Map<String, String> cevap = {};
  final Map<String, TextEditingController> metin = {};
  final List<Map<String, TextEditingController>> odalar = [];
  final List<TextEditingController> mahaller = [];
  final List<XFile> fotolar = [];
  final List<Uint8List> fotoBytes = [];

  String get tip => widget.urun['kesifTipi'] ?? 'ges';
  String get ortak => (widget.urun['cozumOrtagi'] ?? '').toString();
  bool get kurumsal => tip == 'kurumsal';

  static const Map<String, String> basliklar = {
    'ges': 'GES – Güneş Enerjisi Sistemi',
    'sarj': 'Elektrikli Araç Şarj İstasyonu',
    'multi': 'Multi Klima',
    'isi-pompasi': 'Isı Pompası',
    'kaset': 'Kaset Tipi Klima',
    'vrf': 'VRF Sistem',
    'kurumsal': 'Kurumsala Özel Ürün ve Hizmet Tedariki',
  };

  static const Map<String, List<List<String>>> sorular = {
    'kurumsal': [],
    'ges': [
      ['Kurulum yapılacak yer', 'Çatı', 'Arazi', 'Otopark üstü', 'Diğer'],
      ['Kullanım alanı', 'Konut', 'Ticari işletme', 'Fabrika', 'Tarımsal sulama', 'Diğer'],
      ['Elektrik tüketimi (aylık kWh, net sayı)'],
      ['Aylık elektrik faturası (TL)'],
      ['Sistem tipi', 'On-grid (şebekeye bağlı)', 'Off-grid (akülü)', 'Hibrit', 'Bilmiyorum'],
      ['Akü ihtiyacı', 'Evet', 'Hayır', 'Emin değilim'],
      ['Kurulum alanı (m²)'],
      ['Çatı kaplaması', 'Kiremit', 'Trapez sac', 'Sandviç panel', 'Beton', 'Diğer', 'Bilmiyorum'],
      ['Çatının durumu', 'Yeni', 'Eski', 'Bilinmiyor'],
      ['Elektrik bağlantısı', 'Monofaze', 'Trifaze', 'Bilmiyorum'],
      ['Gölge durumu', 'Yok', 'Kısmi', 'Yoğun', 'Bilmiyorum'],
    ],
    'sarj': [
      ['Kullanım yeri', 'Ev', 'Apartman', 'Site', 'İşletme', 'Otopark', 'Filo', 'Halka açık alan'],
      ['Şarj edilecek araç sayısı (net sayı)'],
      ['Araç marka ve modeli'],
      ['Şarj cihazı tipi', 'AC', 'DC hızlı şarj', 'Bilmiyorum'],
      ['Şarj gücü tercihi (kW, net sayı veya Bilmiyorum)'],
      ['Montaj alanı', 'Duvar', 'Direk / ayaklı ünite', 'Otopark zemini', 'Kolon'],
      ['Kapalı / açık alan', 'Kapalı otopark', 'Açık otopark'],
      ['Elektrik altyapısı', 'Monofaze', 'Trifaze', 'Bilmiyorum'],
      ['Pano ile mesafe (metre, net sayı)'],
      ['Kullanım şekli', 'Kişisel', 'Personel', 'Müşteri', 'Ticari işletme'],
      ['Ücretli şarj / ödeme sistemi', 'İsteniyor', 'İstenmiyor', 'Kararsızım'],
      ['İnternet bağlantısı', 'Wi-Fi', 'Kablolu', 'Mobil bağlantı', 'Bilmiyorum'],
    ],
    'multi': [
      ['Mekan türü', 'Ev', 'Villa', 'Ofis', 'Mağaza', 'Diğer'],
      ['Kaç oda iklimlendirilecek? (net sayı)'],
      ['İç ünite tipi', 'Duvar tipi', 'Kaset tipi', 'Kanallı', 'Bilmiyorum'],
      ['Kullanım ihtiyacı', 'Soğutma', 'Isıtma', 'Her ikisi'],
      ['Dış ünite konumu', 'Balkon', 'Teras', 'Çatı', 'Dış cephe', 'Belirsiz'],
      ['Tesisat durumu', 'Hazır', 'Kısmen hazır', 'Yok'],
      ['Eş zamanlı kullanım', 'Tüm odalar', 'Bazı odalar', 'Değişken'],
    ],
    'isi-pompasi': [
      ['Yapı türü', 'Villa', 'Müstakil ev', 'Apartman', 'Ticari yapı', 'Otel', 'Fabrika'],
      ['Isıtılacak alan (m²)'],
      ['Kat sayısı (net sayı)'],
      ['Isı yalıtımı', 'İyi', 'Orta', 'Zayıf', 'Yok', 'Bilmiyorum'],
      ['Mevcut ısıtma tesisatı', 'Yerden ısıtma', 'Petek', 'Fan-coil', 'Yok', 'Diğer'],
      ['Kullanım amacı', 'Isıtma', 'Soğutma', 'Isıtma + soğutma', 'Sıcak su dahil'],
      ['Kullanım sıcak suyu', 'Var', 'Yok'],
      ['Kişi sayısı (net sayı)'],
      ['Banyo sayısı (net sayı)'],
      ['Mevcut sistem / enerji kaynağı', 'Doğalgaz kombi', 'Kazan', 'Elektrikli ısıtma', 'Kömür', 'Odun', 'Yok', 'Diğer'],
      ['Bina durumu', 'Yeni yapı', 'Mevcut yapı'],
      ['Elektrik altyapısı', 'Monofaze', 'Trifaze', 'Bilmiyorum'],
      ['Dış ünite konumu', 'Bahçe', 'Balkon', 'Teras', 'Teknik alan', 'Belirsiz'],
    ],
    'kaset': [
      ['Mekan türü', 'Ofis', 'Mağaza', 'Restoran', 'Otel', 'Salon', 'Toplantı odası', 'Diğer'],
      ['Alan büyüklüğü (m²)'],
      ['Cihaz adedi (net sayı veya Bilmiyorum)'],
      ['Tavan yüksekliği (metre, net sayı)'],
      ['Asma tavan', 'Var', 'Yok', 'Yapılacak'],
      ['Tavan boşluğu', 'Yeterli', 'Yetersiz', 'Bilmiyorum'],
      ['Kullanım ihtiyacı', 'Soğutma', 'Isıtma', 'Her ikisi'],
      ['Çalışma yoğunluğu', 'Günlük', 'Haftalık', 'Sürekli'],
      ['Dış ünite konumu', 'Çatı', 'Balkon', 'Dış cephe', 'Teknik alan', 'Belirsiz'],
      ['Drenaj hattı', 'Var', 'Yeni hat çekilebilir', 'Yok', 'Bilmiyorum'],
      ['Tesisat durumu', 'Hazır', 'Kısmen hazır', 'Yok'],
    ],
    'vrf': [
      ['Proje türü', 'Otel', 'AVM', 'Ofis', 'Fabrika', 'Hastane', 'Mağaza', 'Konut', 'Diğer'],
      ['Toplam kapalı alan (m²)'],
      ['Kat sayısı (net sayı)'],
      ['İklimlendirilecek mahal sayısı (net sayı)'],
      ['Proje durumu', 'Yeni bina', 'Mevcut bina', 'Yenileme'],
      ['İç ünite tercihi', 'Kaset', 'Duvar', 'Kanallı', 'Tavan tipi', 'Karışık', 'Kararsızım'],
      ['Kullanım ihtiyacı', 'Soğutma', 'Isıtma', 'Her ikisi'],
      ['Merkezi kontrol', 'İsteniyor', 'İstenmiyor', 'Bilmiyorum'],
      ['Bağımsız oda kontrolü', 'Evet', 'Hayır', 'Bilmiyorum'],
      ['Dış ünite alanı', 'Çatı', 'Teknik alan', 'Bahçe', 'Dış cephe', 'Belirsiz'],
      ['Mevcut tesisat / sistem', 'Var', 'Yok', 'Kısmen'],
      ['Proje aşaması', 'Mimari proje', 'İnşaat devam ediyor', 'Kullanımda', 'Yenileme'],
    ],
  };

  List<List<String>> get kosullular {
    if (tip == 'ges' && cevap['Kurulum yapılacak yer'] == 'Arazi') return [['Arazi büyüklüğü (m²)'], ['İmar / kullanım durumu', 'İmarlı', 'Tarım arazisi', 'Bilmiyorum']];
    if (tip == 'sarj' && (int.tryParse(metin['Şarj edilecek araç sayısı (net sayı)']?.text.trim() ?? '') ?? 1) > 1) return [['Şarj noktası sayısı (net sayı)']];
    if (tip == 'sarj' && cevap['Kullanım şekli'] == 'Ticari işletme') return [['Kullanıcı yönetimi ihtiyacı', 'Evet', 'Hayır', 'Bilmiyorum']];
    if (tip == 'isi-pompasi' && cevap['Mevcut ısıtma tesisatı'] == 'Yerden ısıtma') return [['Kollektör ve tesisat durumu', 'Hazır', 'Kısmen hazır', 'Bilmiyorum']];
    if (tip == 'isi-pompasi' && cevap['Mevcut ısıtma tesisatı'] == 'Petek') return [['Petekler mevcut mu?', 'Evet', 'Hayır', 'Kısmen']];
    if (tip == 'kaset' && cevap['Asma tavan'] == 'Yok') return [['Tavan düzenlemesi yapılabilir mi?', 'Evet', 'Hayır', 'Bilmiyorum']];
    if (tip == 'vrf' && (cevap['Proje durumu'] == 'Mevcut bina' || cevap['Proje durumu'] == 'Yenileme')) return [['Mevcut sistem marka / modeli'], ['Mevcut tesisat durumu', 'Kullanılabilir', 'Yenilenecek', 'Bilmiyorum']];
    return [];
  }

  InputDecoration _dec(String l, {String? ipucu}) => InputDecoration(labelText: l, hintText: ipucu, hintStyle: const TextStyle(color: Colors.white38, fontSize: 13), alignLabelWithHint: true, labelStyle: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold), filled: true, fillColor: const Color(0xFF0F0F0F), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Colors.white24)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Colors.orange)));
  Widget _alan(TextEditingController c, String l, {int satir = 1, String? ipucu}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: c, maxLines: satir, onChanged: (_) => setState(() {}), style: const TextStyle(color: Colors.white), decoration: _dec(l, ipucu: ipucu)));
  Widget _secim(String soru, List<String> secenekler, String? deger, void Function(String) sec) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(soru, style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)), const SizedBox(height: 6),
    Wrap(spacing: 8, runSpacing: 8, children: secenekler.map((s) => ChoiceChip(label: Text(s), selected: deger == s, selectedColor: Colors.orange, onSelected: (_) => sec(s))).toList()),
  ]));
  Widget _soru(List<String> s) => s.length > 1
      ? _secim(s[0], s.sublist(1), cevap[s[0]], (v) => setState(() => cevap[s[0]] = v))
      : _alan(metin.putIfAbsent(s[0], () => TextEditingController()), s[0]);

  Future<List<String>> _fotolariYukle() async {
    final urls = <String>[];
    if (fotolar.isEmpty) return urls;
    final host = Env.r2FlutterEndpoint.replaceAll('https://', '').replaceAll('http://', '').split('/').first.trim();
    final minio = Minio(endPoint: host, accessKey: Env.r2FlutterAccessKey, secretKey: Env.r2FlutterSecretKey, useSSL: true, region: 'auto');
    for (var i = 0; i < fotolar.length; i++) {
      final yol = 'images/kesif/${DateTime.now().millisecondsSinceEpoch}_${fotolar[i].name}';
      await minio.putObject('ustam-gelsin-medya', yol, Stream.value(fotoBytes[i]), size: fotoBytes[i].length);
      urls.add('https://cdn.hemenustamgelsin.com/$yol');
    }
    return urls;
  }

  Future<void> gonder() async {
    if (ad.text.trim().isEmpty || tel.text.trim().isEmpty || il.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ad, telefon ve il zorunlu kanka'))); return; }
    if (kurumsal && aciklama.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('İhtiyacınızı yazın'))); return; }
    if (!onay) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Onay kutusunu isaretle kanka'))); return; }
    setState(() => gonderiliyor = true);
    try {
      final detaylar = <String, String>{...cevap};
      metin.forEach((k, v) { if (v.text.trim().isNotEmpty) detaylar[k] = v.text.trim(); });
      final odaListesi = odalar.map((o) => {'oda': o['oda']!.text.trim(), 'm2': o['m2']!.text.trim(), 'amac': o['amac']!.text.trim()}).toList();
      final mahalListesi = mahaller.map((m) => m.text.trim()).where((m) => m.isNotEmpty).toList();
      final fotoUrlleri = await _fotolariYukle();

      final talep = await FirebaseFirestore.instance.collection('kesif_talepleri').add({
        'urunAd': widget.urun['ad'] ?? '', 'urunSlug': widget.urun['slug'] ?? '',
        'marka': widget.urun['marka'] ?? '', 'cozumOrtagi': ortak, 'kesifTipi': tip,
        'adSoyadFirma': ad.text.trim(), 'telefon': tel.text.trim(), 'eposta': mail.text.trim(),
        'il': il.text.trim(), 'ilce': ilce.text.trim(), 'adres': adres.text.trim(),
        'projeTuru': kurumsal ? 'Kurumsal' : projeTuru, 'projeDurumu': projeDurumu, 'zaman': zaman.text.trim(),
        'detaylar': detaylar,
        'odalar': odaListesi,
        'mahaller': mahalListesi,
        'fotolar': fotoUrlleri,
        'aciklama': aciklama.text.trim(), 'durum': 'yeni', 'tarih': FieldValue.serverTimestamp(),
      });

      // SISTEM MESAJLARINA DUSUR
      final satirlar = <String>[
        kurumsal ? 'KURUMSAL TALEP: ${basliklar[tip]}' : 'KESIF TALEBI: ${basliklar[tip]}',
        if (!kurumsal) 'Urun: ${widget.urun['ad'] ?? ''}',
        if ((widget.urun['marka'] ?? '').toString().isNotEmpty) 'Marka: ${widget.urun['marka']}',
        if (ortak.isNotEmpty) 'Cozum ortagi: $ortak',
        '',
        'Ad Soyad / Firma: ${ad.text.trim()}',
        'Telefon: ${tel.text.trim()}',
        if (mail.text.trim().isNotEmpty) 'E-posta: ${mail.text.trim()}',
        'Il / Ilce: ${il.text.trim()} / ${ilce.text.trim()}',
        if (adres.text.trim().isNotEmpty) 'Adres: ${adres.text.trim()}',
        if (!kurumsal) 'Proje turu: $projeTuru',
        if (!kurumsal) 'Proje durumu: $projeDurumu',
        if (zaman.text.trim().isNotEmpty) 'Planlanan zaman: ${zaman.text.trim()}',
        '',
        ...detaylar.entries.map((e) => '${e.key}: ${e.value}'),
        if (odaListesi.isNotEmpty) '',
        ...odaListesi.map((o) => 'Oda: ${o['oda']} - ${o['m2']} m2 - ${o['amac']}'),
        if (mahalListesi.isNotEmpty) '',
        ...mahalListesi.map((m) => 'Mahal: $m'),
        if (aciklama.text.trim().isNotEmpty) '',
        if (aciklama.text.trim().isNotEmpty) kurumsal ? 'Ihtiyac: ${aciklama.text.trim()}' : 'Aciklama: ${aciklama.text.trim()}',
        if (fotoUrlleri.isNotEmpty) '',
        ...fotoUrlleri.map((f) => 'Foto: $f'),
        '',
        'Talep ID: ${talep.id}',
      ];

      await FirebaseFirestore.instance.collection('admin_messages').add({
        'msg': satirlar.join('\n'),
        'status': 'yeni',
        'isNotificationNeeded': true,
        'time': FieldValue.serverTimestamp(),
        'tip': kurumsal ? 'kurumsal' : 'kesif',
        'kesifTalepId': talep.id,
      });

      if (!mounted) return;
      showDialog(context: context, builder: (_) => AlertDialog(title: const Text('Talebiniz alındı'), content: Text(kurumsal
          ? 'İhtiyacınız bize ulaştı.\n\nSize özel fiyat ve ödeme seçenekleriyle dönüş yapacağız.'
          : '1) Talep değerlendirmesi\n2) Teknik ön değerlendirme\n3) Keşif ve fiyatlandırma\n\nGerekirse eksik bilgiler için sizinle iletişime geçilecek.'), actions: [FilledButton(onPressed: () { Navigator.pop(context); Navigator.pop(context); }, child: const Text('Tamam'))]));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
    }
    if (mounted) setState(() => gonderiliyor = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(backgroundColor: const Color(0xFF1A1A1A), title: Text(kurumsal ? 'Kurumsal Talep Formu' : 'Keşif Formu', style: const TextStyle(color: Colors.white))),
      // SafeArea: KESIF TALEBI GONDER butonu navi tuslari / home cizgisi ustunde kalir
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(kurumsal ? 'Kurumsala Özel Ürün ve Hizmet Tedariki' : 'HUG Market – İklimlendirme ve Enerji Çözümleri', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 6),
          Text(kurumsal
              ? 'Ofisiniz, oteliniz, restoranınız, şantiyeniz veya projeniz için toplu ürün mü lazım?\n\nKlimadan ısı pompasına, güneş enerjisinden araç şarj istasyonuna, buzdolabından televizyona, bilgisayardan cep telefonuna kadar ihtiyacınızı yazın, size özel fiyat ve ödeme seçenekleriyle dönelim.${ortak.isNotEmpty ? '\n\nÇözüm ortağımız $ortak ile birlikte değerlendirilecektir.' : ''}'
              : 'İhtiyacınıza uygun çözümü belirleyebilmemiz ve size özel fiyat teklifi hazırlayabilmemiz için aşağıdaki bilgileri paylaşın.${ortak.isNotEmpty ? '\nÇözüm ortağımız $ortak ile birlikte değerlendirilecektir.' : ''}', style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          if (!kurumsal) Text('${basliklar[tip]}  •  ${widget.urun['ad'] ?? ''}', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 16),
          _alan(ad, 'Ad Soyad / Firma Adı *'), _alan(tel, 'Telefon *'), _alan(mail, 'E-posta (isteğe bağlı)'),
          Row(children: [Expanded(child: _alan(il, kurumsal ? 'İl *' : 'Kurulum yapılacak il *')), const SizedBox(width: 12), Expanded(child: _alan(ilce, 'İlçe'))]),
          _alan(adres, 'Açık adres veya konum', satir: 2),
          if (!kurumsal) ...[
            _secim('Proje türü', ['Bireysel', 'Ticari', 'Endüstriyel'], projeTuru, (v) => setState(() => projeTuru = v)),
            _secim('Proje durumu', ['Yeni yapı', 'Mevcut yapı', 'Yenileme'], projeDurumu, (v) => setState(() => projeDurumu = v)),
            _alan(zaman, 'Planlanan uygulama zamanı'),
          ],
          const Divider(color: Colors.white24, height: 32),
          ...(sorular[tip] ?? []).map(_soru),
          ...kosullular.map(_soru),
          if (tip == 'multi') ...[
            const Text('Odalar', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)), const SizedBox(height: 8),
            ...odalar.asMap().entries.map((e) => Column(children: [
              Row(children: [Expanded(child: _alan(e.value['oda']!, 'Oda ${e.key + 1} adı (Salon, Yatak odası...)')), IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => setState(() => odalar.removeAt(e.key)))]),
              Row(children: [Expanded(child: _alan(e.value['m2']!, 'm²')), const SizedBox(width: 12), Expanded(child: _alan(e.value['amac']!, 'Kullanım amacı'))]),
            ])),
            OutlinedButton.icon(onPressed: () => setState(() => odalar.add({'oda': TextEditingController(), 'm2': TextEditingController(), 'amac': TextEditingController()})), icon: const Icon(Icons.add, color: Colors.orange), label: const Text('Oda ekle', style: TextStyle(color: Colors.orange))),
            const SizedBox(height: 12),
          ],
          if (tip == 'vrf') ...[
            const Text('Mahal listesi', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)), const SizedBox(height: 8),
            ...mahaller.asMap().entries.map((e) => Row(children: [Expanded(child: _alan(e.value, 'Mahal ${e.key + 1} (örn: Ofis 1 - 40 m²)')), IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => setState(() => mahaller.removeAt(e.key)))])),
            OutlinedButton.icon(onPressed: () => setState(() => mahaller.add(TextEditingController())), icon: const Icon(Icons.add, color: Colors.orange), label: const Text('Mahal ekle', style: TextStyle(color: Colors.orange))),
            const SizedBox(height: 12),
          ],
          if (!kurumsal) ...[
            const Divider(color: Colors.white24, height: 32),
            const Text('Ek bilgi ve dosyalar (zorunlu değil)', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Proje / tavan / otopark / pano / çatı fotoğrafı, fatura, plan veya mevcut cihaz fotoğrafı ekleyebilirsiniz.', style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () async {
              final secilenler = await ImagePicker().pickMultiImage();
              for (final f in secilenler) { fotolar.add(f); fotoBytes.add(await f.readAsBytes()); }
              setState(() {});
            }, icon: const Icon(Icons.add_photo_alternate_outlined, color: Colors.orange), label: Text('Fotoğraf ekle (${fotolar.length})', style: const TextStyle(color: Colors.orange))),
            const SizedBox(height: 12),
          ],
          kurumsal
              ? _alan(aciklama, 'İhtiyacınızı yazın *', satir: 6, ipucu: 'Örn: 55 inç TV, 20 adet. Otel odaları için, montaj dahil fiyat istiyoruz.')
              : _alan(aciklama, 'Ek açıklama', satir: 3),
          CheckboxListTile(contentPadding: EdgeInsets.zero, activeColor: Colors.orange, value: onay, onChanged: (v) => setState(() => onay = v ?? false),
              title: Text(kurumsal
                  ? 'Paylaştığım bilgilerin teklif hazırlama amacıyla değerlendirilmesini kabul ediyorum.'
                  : 'Paylaştığım bilgilerin ön keşif ve teklif hazırlama amacıyla değerlendirilmesini kabul ediyorum.', style: const TextStyle(color: Colors.white70, fontSize: 13))),
          const SizedBox(height: 10),
          gonderiliyor ? const Center(child: CircularProgressIndicator(color: Colors.orange))
              : ElevatedButton(onPressed: gonder, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 52)), child: Text(kurumsal ? 'TEKLİF TALEBİ GÖNDER' : 'KEŞİF TALEBİ GÖNDER', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
        ])))),
      ),
    );
  }
}