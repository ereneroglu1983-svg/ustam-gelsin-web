import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../cozum_ortagi_page.dart';
import '../sepet_sayfasi.dart';
import '../kesif_formu.dart';

// lib/features/hug_market/kategoriler/kategori_genel.dart
// Gercek urun varsa bu sayfa, yoksa eski kategori sayfasi (fallback) acilir.
// Banner admin'den: hug_market_bannerlar/{slug} aktifse o, degilse eski banner.
// satisTipi=kesif ise fiyat yok, Kesif Formu Doldur butonu cikar.
// Resim boyutu aynen, kart yazisi alani doldurur.
// Devamini Oku SADECE yazi gercekten alana sigmazsa otomatik cikar.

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
  String? _seciliAlt;

  void _goBack() => Navigator.of(context).pop();
  void _goSepet() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SepetSayfasi()));
  void _goCozumOrtagi() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CozumOrtagiPage()));
  void _goKesif(Map<String, dynamic> urun) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KesifFormu(urun: urun)));

  void _devaminiOku(Map<String, dynamic> u) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text((u['ad'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        ]),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ((u['marka'] ?? '').toString().isNotEmpty) Text((u['marka']).toString(), style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black87)),
            if ((u['cozumOrtagi'] ?? '').toString().trim().isNotEmpty) Text('Çözüm ortağımız: ${u['cozumOrtagi']}', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0B3D91))),
            const SizedBox(height: 10),
            Text((u['detay'] ?? '').toString(), style: const TextStyle(fontSize: 14, height: 1.5)),
          ]),
        ),
      ),
    );
  }

  int _gridCount(double w) => w < 600 ? 2 : w < 1100 ? 3 : 4;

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

  Widget _altChip(String etiket, bool secili, ValueChanged<bool> onSec) {
    return ChoiceChip(
      label: Text(etiket),
      selected: secili,
      selectedColor: kColor,
      backgroundColor: Colors.white,
      checkmarkColor: Colors.white,
      side: const BorderSide(color: kColor, width: 1.2),
      labelStyle: TextStyle(color: secili ? Colors.white : Colors.black, fontWeight: FontWeight.w600),
      onSelected: onSec,
    );
  }

  Widget _banner() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('hug_market_bannerlar').doc(widget.slug).snapshots(),
      builder: (context, snap) {
        final data = snap.data?.data() as Map<String, dynamic>?;
        final url = (data?['imageUrl'] ?? '').toString();
        final aktifMi = data?['aktif'] == true && url.isNotEmpty;

        if (aktifMi) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(url, width: double.infinity, fit: BoxFit.cover, errorBuilder: (c, e, s) => const SizedBox.shrink()),
          );
        }

        return InkWell(
          onTap: _goCozumOrtagi,
          borderRadius: BorderRadius.circular(12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/hug_market/cozum_ortagi.png', width: double.infinity, fit: BoxFit.cover, errorBuilder: (c, e, s) => const SizedBox.shrink()),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('hug_market_urunler')
          .where('kategori', isEqualTo: widget.slug)
          .where('aktif', isEqualTo: true)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(backgroundColor: Color(0xFFF5F7F8), body: Center(child: CircularProgressIndicator(color: kColor)));
        }
        final docs = snap.data!.docs.toList()
          ..sort((a, b) {
            final sa = (a.data() as Map<String, dynamic>)['sira'] ?? 0;
            final sb = (b.data() as Map<String, dynamic>)['sira'] ?? 0;
            return (sa as num).compareTo(sb as num);
          });

        if (docs.isEmpty) return widget.fallback;

        final urunler = docs.map((d) => d.data() as Map<String, dynamic>).toList();
        final altlar = <String>{};
        for (final u in urunler) {
          final a = (u['altKategori'] ?? '').toString().trim();
          if (a.isNotEmpty) altlar.add(a);
        }
        final gosterilen = _seciliAlt == null ? urunler : urunler.where((u) => u['altKategori'] == _seciliAlt).toList();
        final w = MediaQuery.of(context).size.width;
        final isMobile = w < 600;

        return Scaffold(
          backgroundColor: const Color(0xFFF5F7F8),
          appBar: isMobile
              ? AppBar(
            backgroundColor: Colors.white,
            elevation: 1,
            leading: IconButton(onPressed: _goBack, icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 20)),
            title: Image.asset('assets/hug_market/hug_logo.png', height: 38, fit: BoxFit.contain, errorBuilder: (c, e, s) => const Text('HUG MARKET', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900))),
            centerTitle: true,
            actions: [IconButton(onPressed: _goSepet, icon: const Icon(Icons.shopping_cart_outlined, color: Colors.black87))],
          )
              : null,
          body: CustomScrollView(
            slivers: [
              if (!isMobile)
                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Stack(alignment: Alignment.center, children: [
                      Row(children: [IconButton(onPressed: _goBack, icon: const Icon(Icons.arrow_back_ios_new, size: 20)), const Spacer(), IconButton(onPressed: _goSepet, icon: const Icon(Icons.shopping_cart_outlined))]),
                      InkWell(onTap: _goBack, child: Image.asset('assets/hug_market/hug_logo.png', height: 46, fit: BoxFit.contain, errorBuilder: (c, e, s) => const Text('HUG MARKET', style: TextStyle(fontWeight: FontWeight.w900)))),
                    ]),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(isMobile ? 12 : 24, 12, isMobile ? 12 : 24, 4),
                  child: Text('ANA SAYFA > YAPI MARKET > ${widget.baslik.toUpperCase()}', style: const TextStyle(color: Colors.black, fontSize: 13.5, fontWeight: FontWeight.w700)),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: _banner(),
                ),
              ),
              if (altlar.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(isMobile ? 12 : 24, 12, isMobile ? 12 : 24, 0),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      _altChip('Tümü', _seciliAlt == null, (_) => setState(() => _seciliAlt = null)),
                      ...altlar.map((a) => _altChip(a, _seciliAlt == a, (v) => setState(() => _seciliAlt = v ? a : null))),
                    ]),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(isMobile ? 12 : 24, 10, isMobile ? 12 : 24, 8),
                  child: Text('${gosterilen.length} ÜRÜN SERGİLENMEKTEDİR...', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: Colors.black54)),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24, vertical: 8),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: _gridCount(w), childAspectRatio: isMobile ? 0.52 : 0.60, crossAxisSpacing: 10, mainAxisSpacing: 10),
                  delegate: SliverChildBuilderDelegate(
                        (context, i) {
                      final u = gosterilen[i];
                      final kesifMi = u['satisTipi'] == 'kesif';
                      final ortak = (u['cozumOrtagi'] ?? '').toString().trim();
                      final detay = (u['detay'] ?? '').toString();
                      return Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kColor, width: 1.5)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(flex: 4, child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(10.5)), child: Image.network((u['imageUrl'] ?? '').toString(), fit: BoxFit.cover, width: double.infinity, errorBuilder: (c, e, s) => const Center(child: Icon(Icons.image_not_supported_outlined, color: kColor, size: 28))))),
                          Expanded(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text((u['ad'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black, height: 1.1)),
                                const SizedBox(height: 2),
                                Expanded(child: _DetayAlani(detay: detay, onDevam: () => _devaminiOku(u))),
                                if ((u['marka'] ?? '').toString().isNotEmpty) Text((u['marka']).toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Colors.black87, fontWeight: FontWeight.w600)),
                                if (kesifMi && ortak.isNotEmpty) Text('Çözüm ortağımız: $ortak', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Color(0xFF0B3D91), fontWeight: FontWeight.w700)),
                                const SizedBox(height: 4),
                                Text(kesifMi ? 'Keşif ile fiyatlandırılır' : _fiyatFormat(u['fiyat']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.black)),
                                const SizedBox(height: 4),
                                SizedBox(width: double.infinity, height: 28, child: ElevatedButton(
                                  onPressed: kesifMi ? () => _goKesif(u) : _goCozumOrtagi,
                                  style: ElevatedButton.styleFrom(backgroundColor: kesifMi ? kColor : const Color(0xFF0B3D91), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: EdgeInsets.zero),
                                  child: Text(kesifMi ? 'Keşif Formu Doldur' : 'Çözüm Ortağı Ol', style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                                )),
                              ]),
                            ),
                          ),
                        ]),
                      );
                    },
                    childCount: gosterilen.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(12, 24, 12, 12), padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)), child: const Center(child: Text('Hemen Ustam Gelsin Her Hakkı Saklıdır © 2026', style: TextStyle(color: Colors.black54, fontSize: 11, fontWeight: FontWeight.w600)))),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ),
        );
      },
    );
  }
}

// Yazi gercekten alana sigiyor mu olcer, sigmazsa Devamini Oku gosterir.
class _DetayAlani extends StatelessWidget {
  final String detay;
  final VoidCallback onDevam;
  const _DetayAlani({required this.detay, required this.onDevam});

  static const TextStyle _stil = TextStyle(fontSize: 10, color: Colors.black54, height: 1.3);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const satirYuksekligi = 10 * 1.3;
        var satir = (c.maxHeight / satirYuksekligi).floor();
        if (satir < 1) satir = 1;
        if (satir > 6) satir = 6;

        final olcu = TextPainter(
          text: TextSpan(text: detay, style: _stil),
          maxLines: satir,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: c.maxWidth);

        if (!olcu.didExceedMaxLines) {
          return Text(detay, maxLines: satir, overflow: TextOverflow.ellipsis, style: _stil);
        }

        final gosterSatir = satir > 1 ? satir - 1 : 1;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(detay, maxLines: gosterSatir, overflow: TextOverflow.ellipsis, style: _stil),
          InkWell(
            onTap: onDevam,
            child: const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 2),
              child: Text('Devamını Oku', style: TextStyle(fontSize: 10, color: Color(0xFF0B3D91), fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
            ),
          ),
        ]);
      },
    );
  }
}