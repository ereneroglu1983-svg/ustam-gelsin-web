// lib/features/admin/screens/system_messages_view.dart - V3 FIRMA ODEME TAKIBI - TAM
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class SystemMessagesView extends StatefulWidget {
  const SystemMessagesView({super.key});

  @override
  State<SystemMessagesView> createState() => _SystemMessagesViewState();
}

class _SystemMessagesViewState extends State<SystemMessagesView> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final Color primaryRed = const Color(0xFFDC143C);
  final Color cardBg = const Color(0xFF1A1A1A);
  final Color primaryOrange = const Color(0xFFFF7A00);

  Future<void> _markAsRead(String docId) async {
    await _firestore.collection('admin_messages').doc(docId).update({
      'status': 'okundu',
      'isNotificationNeeded': false,
    });
  }

  Future<void> _markAllAsRead() async {
    final snap = await _firestore.collection('admin_messages').where('status', isEqualTo: 'yeni').get();
    for (var doc in snap.docs) {
      await doc.reference.update({'status': 'okundu', 'isNotificationNeeded': false});
    }
  }

  Future<void> _deleteMessage(String docId) async {
    await _firestore.collection('admin_messages').doc(docId).delete();
  }

  // === SIPARIS DURUM KUMANDASI ===
  static const Map<String, String> _durumlar = {
    'hazirlaniyor': 'Hazırlanıyor',
    'kargoda': 'Kargoda',
    'teslim_edildi': 'Teslim Edildi',
    'iptal': 'İptal',
  };

  Future<void> _siparisDurumGuncelle(String siparisId, String durum) async {
    await _firestore.collection('hug_market_siparisler').doc(siparisId).update({
      'durum': durum,
      'durumGuncellemeTarihi': FieldValue.serverTimestamp(),
      // YENI: teslim damgasi, firma odeme tarihi buradan +7 gun
      if (durum == 'teslim_edildi') 'teslimTarihi': FieldValue.serverTimestamp(),
    });
  }

  // === YENI: FIRMA ODEME TAKIBI ===
  Future<void> _firmaOdendiIsaretle(String siparisId, List<dynamic> kirilim, int index, bool odendi) async {
    final yeni = kirilim.map((f) => Map<String, dynamic>.from(f as Map)).toList();
    yeni[index]['odendi'] = odendi;
    yeni[index]['odemeTarihi'] = odendi ? Timestamp.now() : null;
    final hepsiOdendi = yeni.every((f) => f['odendi'] == true);
    await _firestore.collection('hug_market_siparisler').doc(siparisId).update({
      'firmaKirilim': yeni,
      'firmaOdemeDurumu': hepsiOdendi ? 'odendi' : 'bekliyor',
      'firmaOdemeGuncellemeTarihi': FieldValue.serverTimestamp(),
    });
  }

  Widget _firmaOdemeTakibi(String siparisId, Map<String, dynamic> sData) {
    final kirilim = (sData['firmaKirilim'] as List?) ?? [];
    if (kirilim.isEmpty) return const SizedBox();
    final teslim = (sData['teslimTarihi'] is Timestamp) ? (sData['teslimTarihi'] as Timestamp).toDate() : null;
    final odemeGunu = teslim?.add(const Duration(days: 7));

    // odenmemisler ustte
    final sirali = List<int>.generate(kirilim.length, (i) => i)
      ..sort((a, b) {
        final aOdendi = (kirilim[a] as Map)['odendi'] == true;
        final bOdendi = (kirilim[b] as Map)['odendi'] == true;
        if (aOdendi == bOdendi) return a.compareTo(b);
        return aOdendi ? 1 : -1;
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        const Text("FİRMAYA ÖDEME", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(
          odemeGunu != null
              ? "Ödeme günü: ${DateFormat('dd.MM.yyyy').format(odemeGunu)} (teslim + 7 gün)"
              : "Teslim bekleniyor, ödeme günü teslimden 7 gün sonra",
          style: TextStyle(color: odemeGunu != null && DateTime.now().isAfter(odemeGunu) ? Colors.redAccent : Colors.white38, fontSize: 11),
        ),
        const SizedBox(height: 8),
        ...sirali.map((i) {
          final f = Map<String, dynamic>.from(kirilim[i] as Map);
          final odendi = f['odendi'] == true;
          final odemeTarihi = (f['odemeTarihi'] is Timestamp) ? (f['odemeTarihi'] as Timestamp).toDate() : null;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: odendi ? Colors.green.withOpacity(0.12) : Colors.redAccent.withOpacity(0.10),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: odendi ? Colors.green.withOpacity(0.5) : Colors.redAccent.withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text((f['firma'] ?? '').toString(), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold))),
                    Text("₺${(f['firmayaYatacak'] as num? ?? 0).toStringAsFixed(2)}",
                        style: TextStyle(color: odendi ? Colors.greenAccent : Colors.redAccent, fontSize: 13, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 2),
                Text("Tutar: ₺${(f['tutar'] as num? ?? 0).toStringAsFixed(2)}  •  Komisyonumuz: ₺${(f['komisyon'] as num? ?? 0).toStringAsFixed(2)}",
                    style: const TextStyle(color: Colors.white38, fontSize: 10)),
                if (odendi && odemeTarihi != null)
                  Text("Ödendi: ${DateFormat('dd.MM.yyyy HH:mm').format(odemeTarihi)}",
                      style: const TextStyle(color: Colors.greenAccent, fontSize: 10)),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: odendi ? Colors.white10 : Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: () => _firmaOdendiIsaretle(siparisId, kirilim, i, !odendi),
                    child: Text(odendi ? "ÖDENMEDİYE GERİ AL" : "ÖDENDİ İŞARETLE",
                        style: TextStyle(color: odendi ? Colors.white54 : Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
  // === YENI BITIS ===

  Widget _siparisDurumKumandasi(String siparisId) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _firestore.collection('hug_market_siparisler').doc(siparisId).snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox();
        if (!snap.data!.exists) {
          return const Text("Sipariş kaydı bulunamadı.", style: TextStyle(color: Colors.redAccent, fontSize: 11));
        }
        final sData = snap.data!.data() as Map<String, dynamic>;
        final mevcut = (sData['durum'] ?? 'hazirlaniyor').toString();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("SİPARİŞ DURUMU", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _durumlar.entries.map((e) {
                final secili = mevcut == e.key;
                return ChoiceChip(
                  label: Text(e.value, style: TextStyle(color: secili ? Colors.black : Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  selected: secili,
                  selectedColor: primaryOrange,
                  backgroundColor: Colors.white10,
                  side: BorderSide(color: secili ? primaryOrange : Colors.white24),
                  onSelected: (_) => _siparisDurumGuncelle(siparisId, e.key),
                );
              }).toList(),
            ),
            // YENI
            _firmaOdemeTakibi(siparisId, sData),
          ],
        );
      },
    );
  }

  void _showMessageDetail(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final msg = data['msg'] ?? '';
    final time = (data['time'] is Timestamp) ? (data['time'] as Timestamp).toDate() : (data['time'] as DateTime?);
    final status = data['status'] ?? 'yeni';
    final bool isSiparis = data['tip'] == 'siparis' || data['type'] == 'siparis';
    final String siparisId = (data['siparisId'] ?? data['paymentId'] ?? '').toString();

    if (status == 'yeni') _markAsRead(doc.id);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: primaryOrange, width: 1)),
        title: Row(
          children: [
            Icon(status == 'yeni' ? Icons.mark_email_unread : Icons.drafts, color: status == 'yeni' ? primaryOrange : Colors.white54, size: 18),
            const SizedBox(width: 8),
            Text(status == 'yeni' ? "YENİ MESAJ" : "SİSTEM MESAJI", style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (time != null)
                  Text(DateFormat('dd.MM.yyyy HH:mm').format(time), style: const TextStyle(color: Colors.white30, fontSize: 11)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(6)),
                  child: Text(msg, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
                ),
                if (isSiparis && siparisId.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _siparisDurumKumandasi(siparisId),
                ],
                const SizedBox(height: 12),
                Text("ID: ${doc.id}", style: const TextStyle(color: Colors.white24, fontSize: 9)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("KAPAT", style: TextStyle(fontSize: 11))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent.withOpacity(0.8)),
            onPressed: () { Navigator.pop(context); _deleteMessage(doc.id); },
            child: const Text("SİL", style: TextStyle(fontSize: 11)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primaryOrange),
            onPressed: () { _markAsRead(doc.id); Navigator.pop(context); },
            child: const Text("OKUNDU YAP", style: TextStyle(fontSize: 11, color: Colors.black)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Icon(Icons.mail_outline, color: primaryOrange, size: 18),
              const SizedBox(width: 8),
              const Text("SİSTEM MESAJLARI", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              const Spacer(),
              StreamBuilder<QuerySnapshot>(
                stream: _firestore.collection('admin_messages').where('status', isEqualTo: 'yeni').snapshots(),
                builder: (context, snap) {
                  int count = snap.hasData ? snap.data!.docs.length : 0;
                  if (count == 0) return const SizedBox();
                  return Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: primaryRed, borderRadius: BorderRadius.circular(10)),
                        child: Text("$count YENİ", style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                      TextButton(onPressed: _markAllAsRead, child: Text("TÜMÜNÜ OKUNDU YAP", style: TextStyle(color: primaryOrange, fontSize: 9, fontWeight: FontWeight.bold))),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('admin_messages').orderBy('time', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text("Hata: ${snapshot.error}", style: const TextStyle(color: Colors.white30, fontSize: 12)));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator(color: Colors.white30, strokeWidth: 2));
              }
              if (snapshot.data!.docs.isEmpty) {
                return const Center(child: Text("Henüz sistem mesajı yok.", style: TextStyle(color: Colors.white30, fontSize: 12)));
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  var doc = snapshot.data!.docs[index];
                  var data = doc.data() as Map<String, dynamic>;
                  String msg = data['msg'] ?? '';
                  String status = data['status'] ?? 'yeni';
                  DateTime? time;
                  try {
                    if (data['time'] is Timestamp) time = (data['time'] as Timestamp).toDate();
                    else if (data['time'] is DateTime) time = data['time'];
                  } catch (_) {}

                  bool isYeni = status == 'yeni';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: isYeni ? primaryOrange.withOpacity(0.12) : cardBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: isYeni ? primaryOrange.withOpacity(0.4) : Colors.white10, width: isYeni ? 1.2 : 1),
                    ),
                    child: ListTile(
                      dense: true,
                      onTap: () => _showMessageDetail(doc),
                      leading: Icon(isYeni ? Icons.mark_email_unread : Icons.drafts, color: isYeni ? primaryOrange : Colors.white38, size: 18),
                      title: Text(
                        msg.length > 60 ? "${msg.substring(0, 60)}..." : msg,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: isYeni ? Colors.white : Colors.white70, fontSize: 12, fontWeight: isYeni ? FontWeight.bold : FontWeight.normal),
                      ),
                      subtitle: Text(
                        time != null ? DateFormat('dd.MM HH:mm').format(time) : "",
                        style: const TextStyle(color: Colors.white30, fontSize: 10),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isYeni)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: primaryRed, borderRadius: BorderRadius.circular(4)),
                              child: const Text("YENİ", style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                            ),
                          const SizedBox(width: 6),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.white24, size: 16),
                            onPressed: () => _deleteMessage(doc.id),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}