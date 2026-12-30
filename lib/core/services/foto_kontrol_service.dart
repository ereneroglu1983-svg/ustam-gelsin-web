// lib/core/services/foto_kontrol_service.dart
// Is fotografi yuklenmeden once Worker'a sorar:
// fotoda telefon / sosyal medya var mi? Telefon da web de ayni kontrol.

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

Future<bool> fotoTemizMi(XFile dosya) async {
  final baytlar = await dosya.readAsBytes();
  final ad = dosya.name.toLowerCase();
  final tip = ad.endsWith('.png')
      ? 'image/png'
      : ad.endsWith('.webp')
      ? 'image/webp'
      : 'image/jpeg';
  final cevap = await http
      .post(
    Uri.parse('https://hemenustamgelsin.com/api/foto-kontrol'),
    headers: {'Content-Type': tip},
    body: baytlar,
  )
      .timeout(const Duration(seconds: 60));
  if (cevap.statusCode != 200) {
    throw 'Fotoğraf kontrol edilemedi, tekrar deneyin.';
  }
  final veri = jsonDecode(cevap.body) as Map<String, dynamic>;
  return veri['temiz'] == true;
}