import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:minio/minio.dart';
import 'package:ustam_gelsin/env.dart';
import 'package:slugify/slugify.dart';

// lib/features/admin/screens/admin_reklam_board.dart
// Admin -> Reklam Board (HUG MARKET sag taraf icin)
// Sadece resim yuklenir, 5sn arayla reklam_board_slider.dart'ta doner
// Resim dosyasi HİÇBİR DEĞİŞİKLİK YAPILMADAN R2'ye yüklenir.
// Liste index istemeden cekilir, siralama kodda yapilir.
// cozumOrtagi=true olan afisler sliderda normal reklamlarla
// bir reklam bir cozum ortagi seklinde art arda dizilir.
// Ekran koyu temada da acilsa yazilar siyah: renkler sabit verildi.
// Oklar: liste 1,2,3 diye bastan numaralanir, ziplama olmaz.

class AdminReklamBoardScreen extends StatefulWidget {
  const AdminReklamBoardScreen({super.key});
  @override
  State<AdminReklamBoardScreen> createState() => _AdminReklamBoardScreenState();
}

class _AdminReklamBoardScreenState extends State<AdminReklamBoardScreen> {
  final baslikController = TextEditingController(); // sadece adminde gormek icin isim
  final linkController = TextEditingController(); // tiklayinca gidecegi link (opsiyonel)
  final siraController = TextEditingController(text: "1");
  XFile? secilenResim;
  bool yukleniyor = false;
  bool aktif = true;
  bool cozumOrtagi = false; // tikliyse cozum ortagi afisi

  Minio _minioClient() {
    final endpoint = Env.r2FlutterEndpoint;
    final host = endpoint.replaceAll('https://', '').replaceAll('http://', '').split('/').first.trim();
    return Minio(
      endPoint: host,
      accessKey: Env.r2FlutterAccessKey,
      secretKey: Env.r2FlutterSecretKey,
      useSSL: true,
      region: 'auto',
    );
  }

  String _contentTypeFromName(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    return 'application/octet-stream';
  }

  /// Seçilen dosyayı HİÇBİR değişikliğe uğratmadan R2'ye yükler.
  /// Dosya adı, uzantı ve format aynen korunur.
  Future<String?> resimYukle() async {
    if (secilenResim == null) return null;

    final minio = _minioClient();
    final bytes = await secilenResim!.readAsBytes();

    // Orijinal dosya adını olduğu gibi kullan
    final orijinalDosyaAdi = secilenResim!.name;
    final yol = 'images/reklam_board/$orijinalDosyaAdi';
    final contentType = _contentTypeFromName(orijinalDosyaAdi);

    await minio.putObject(
      'ustam-gelsin-medya',
      yol,
      Stream.value(bytes),
      size: bytes.length,
      metadata: {'Content-Type': contentType},
    );

    return yol;
  }

  Future<void> reklamKaydet() async {
    if (secilenResim == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Resim secmek zorunlu kanka')),
      );
      return;
    }

    setState(() => yukleniyor = true);

    try {
      final rawBaslik = baslikController.text.trim().isEmpty
          ? 'reklam-${DateTime.now().millisecondsSinceEpoch}'
          : baslikController.text.trim();

      // Firestore document ID için slug kullanıyoruz (sadece doc id, dosya adı değil)
      final slug = slugify(rawBaslik, lowercase: true, delimiter: '-') +
          '-${DateTime.now().millisecondsSinceEpoch}';

      // Resmi olduğu gibi yükle (isim/uzantı/format değişmez)
      final imagePath = await resimYukle();
      if (imagePath == null) throw Exception('Resim yuklenemedi');

      await FirebaseFirestore.instance.collection('reklam_board').doc(slug).set({
        'baslik': rawBaslik,
        'slug': slug,
        'imagePath': imagePath,
        'imageUrl': 'https://cdn.hemenustamgelsin.com/$imagePath',
        'link': linkController.text.trim(),
        'sira': int.tryParse(siraController.text) ?? 0,
        'sure': 5,
        'aktif': aktif,
        'cozumOrtagi': cozumOrtagi,
        'tarih': FieldValue.serverTimestamp(),
        'tiklama': 0,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('YAYINDA: $slug OK')),
      );
      baslikController.clear();
      linkController.clear();
      siraController.text = "1";
      setState(() {
        secilenResim = null;
        cozumOrtagi = false;
      });
    } catch (e, s) {
      print('❌ REKLAM HATA: $e $s');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e'), duration: const Duration(seconds: 5)),
        );
      }
    }

    if (mounted) setState(() => yukleniyor = false);
  }

  Future<void> toggleAktif(String docId, bool current) async {
    await FirebaseFirestore.instance
        .collection('reklam_board')
        .doc(docId)
        .update({'aktif': !current});
  }

  Future<void> toggleCozumOrtagi(String docId, bool current) async {
    await FirebaseFirestore.instance
        .collection('reklam_board')
        .doc(docId)
        .update({'cozumOrtagi': !current});
  }

  // Reklami bir adim yukari/asagi tasir, sonra TUM listeyi
  // 1,2,3 diye bastan numaralar. Sira degerleri ayni olsa bile
  // ziplama olmaz.
  Future<void> siraTasi(List<QueryDocumentSnapshot> docs, int index, int yon) async {
    final hedef = index + yon;
    if (hedef < 0 || hedef >= docs.length) return;
    final yeni = List<QueryDocumentSnapshot>.from(docs);
    final tasinan = yeni.removeAt(index);
    yeni.insert(hedef, tasinan);
    final col = FirebaseFirestore.instance.collection('reklam_board');
    final batch = FirebaseFirestore.instance.batch();
    for (int i = 0; i < yeni.length; i++) {
      batch.update(col.doc(yeni[i].id), {'sira': i + 1});
    }
    await batch.commit();
  }

  Future<void> silReklam(String docId, String imagePath) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu reklam board kaydi silinecek'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Iptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      // R2'den silmeyi istersen buraya ekle, simdilik sadece firestore siliyoruz
      await FirebaseFirestore.instance.collection('reklam_board').doc(docId).delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Silindi')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Silme hata: $e')),
        );
      }
    }
  }

  // Koyu temada da okunsun diye renkler sabit
  InputDecoration _dekor(String etiket, {String? ipucu}) => InputDecoration(
    labelText: etiket,
    hintText: ipucu,
    labelStyle: const TextStyle(color: Colors.black87),
    hintStyle: const TextStyle(color: Colors.black45),
    filled: true,
    fillColor: Colors.white,
    border: const OutlineInputBorder(),
    enabledBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.black38)),
    focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.orange, width: 2)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111111),
      appBar: AppBar(
        title: const Text('Reklam Board - Admin'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // EKLEME FORMU
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  const Text(
                    'Yeni Reklam Ekle (Sadece Resim)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: baslikController,
                    style: const TextStyle(color: Colors.black),
                    decoration: _dekor('Reklam Adi (admin icin, orn: Marshall Banner)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: linkController,
                    style: const TextStyle(color: Colors.black),
                    decoration: _dekor('Tiklayinca Gidecek Link (opsiyonel)',
                        ipucu: '/kategori/boya veya https://...'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: siraController,
                          style: const TextStyle(color: Colors.black),
                          decoration: _dekor('Sira (1 en ust)'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SwitchListTile(
                          title: const Text('Aktif', style: TextStyle(color: Colors.black)),
                          value: aktif,
                          onChanged: (v) => setState(() => aktif = v),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    title: const Text('Çözüm Ortağı Afişi', style: TextStyle(color: Colors.black)),
                    subtitle: const Text(
                        'Tiklenirse bir reklam bir çözüm ortağı şeklinde art arda gösterilir',
                        style: TextStyle(color: Colors.black54)),
                    value: cozumOrtagi,
                    onChanged: (v) => setState(() => cozumOrtagi = v),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: () async {
                          // imageQuality KULLANILMIYOR → dosya olduğu gibi alınır
                          final r = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                          );
                          if (r != null) setState(() => secilenResim = r);
                        },
                        icon: const Icon(Icons.image),
                        label: Text(
                          secilenResim == null ? 'Resim Sec' : 'Resim Secildi ✓',
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (secilenResim != null)
                        Expanded(
                          child: Text(
                            secilenResim!.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.black),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  yukleniyor
                      ? const CircularProgressIndicator()
                      : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: reklamKaydet,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      child: const Text(
                        'REKLAMI YAYINLA',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Divider(color: Colors.white24),
            const SizedBox(height: 12),
            const Text(
              'Mevcut Reklamlar (5sn arayla doner)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
            ),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot>(
              // orderBy YOK: index istemez, eski kayitlar da dusmez.
              // Siralama asagida kodda yapiliyor.
              stream: FirebaseFirestore.instance
                  .collection('reklam_board')
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Text('Liste okunamadi: ${snap.error}',
                      style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs.toList()
                  ..sort((a, b) {
                    final sa = (((a.data() as Map)['sira'] ?? 9999) as num).toInt();
                    final sb = (((b.data() as Map)['sira'] ?? 9999) as num).toInt();
                    if (sa != sb) return sa.compareTo(sb);
                    return a.id.compareTo(b.id);
                  });
                if (docs.isEmpty) {
                  return const Text('Henuz reklam yok', style: TextStyle(color: Colors.white));
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final d = docs[i].data() as Map<String, dynamic>;
                    final id = docs[i].id;
                    final ortakMi = d['cozumOrtagi'] == true;
                    final aktifMi = d['aktif'] == true;
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: aktifMi ? Colors.white : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: ortakMi ? Colors.blue : Colors.grey.shade300,
                            width: ortakMi ? 1.5 : 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CachedNetworkImage(
                                  imageUrl: d['imageUrl'] ??
                                      'https://cdn.hemenustamgelsin.com/${d['imagePath']}',
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  fadeInDuration: Duration.zero,
                                  placeholder: (_, __) => const SizedBox(
                                      width: 60, height: 60,
                                      child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                                  errorWidget: (_, __, ___) =>
                                  const Icon(Icons.broken_image, color: Colors.black54),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${d['baslik'] ?? ''}${ortakMi ? '  •  ÇÖZÜM ORTAĞI' : ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: aktifMi ? Colors.black : Colors.grey.shade700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Sira: ${d['sira']} | Sure: ${d['sure']}sn | Link: ${d['link'] ?? '-'}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.black54, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          // Butonlar alt satirda: basligi sikistirmaz
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                tooltip: 'Yukari al',
                                icon: const Icon(Icons.arrow_upward, color: Colors.black87),
                                onPressed: i == 0 ? null : () => siraTasi(docs, i, -1),
                              ),
                              IconButton(
                                tooltip: 'Asagi al',
                                icon: const Icon(Icons.arrow_downward, color: Colors.black87),
                                onPressed: i == docs.length - 1 ? null : () => siraTasi(docs, i, 1),
                              ),
                              IconButton(
                                tooltip: 'Cozum ortagi afisi yap/kaldir',
                                icon: Icon(
                                  Icons.handshake,
                                  color: ortakMi ? Colors.blue : Colors.grey,
                                ),
                                onPressed: () => toggleCozumOrtagi(id, ortakMi),
                              ),
                              IconButton(
                                tooltip: 'Gorunur/gorunmez',
                                icon: Icon(
                                  aktifMi ? Icons.visibility : Icons.visibility_off,
                                  color: aktifMi ? Colors.green : Colors.grey,
                                ),
                                onPressed: () => toggleAktif(id, aktifMi),
                              ),
                              IconButton(
                                tooltip: 'Sil',
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () =>
                                    silReklam(id, d['imagePath'] ?? ''),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}