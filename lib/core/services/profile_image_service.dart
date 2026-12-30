// lib/core/services/profile_image_service.dart
// R2 SISTEMI - Resim R2'ye, yolu Firebase'e. Web + mobil calisir.

import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:minio/minio.dart';
import 'package:ustam_gelsin/env.dart';

class ProfileImageService {
  final ImagePicker _picker = ImagePicker();

  static const String _bucket = 'ustam-gelsin-medya';
  static const String cdnBase = 'https://cdn.hemenustamgelsin.com';

  Minio _minioClient() {
    final endpoint = Env.r2FlutterEndpoint;
    final host = endpoint
        .replaceAll('https://', '')
        .replaceAll('http://', '')
        .split('/')
        .first
        .trim();
    return Minio(
      endPoint: host,
      accessKey: Env.r2FlutterAccessKey,
      secretKey: Env.r2FlutterSecretKey,
      useSSL: true,
      region: 'auto',
    );
  }

  // Yolu gosterilebilir adrese cevirir
  static String urlCevir(String? path) {
    if (path == null) return '';
    var p = path.trim();
    if (p.isEmpty) return '';
    const oldR2 = 'https://pub-27a42c3abc764860b54d06b5cf79567f.r2.dev';
    p = p.replaceAll(oldR2, cdnBase);
    p = p.replaceAll('$cdnBase/$_bucket/', '$cdnBase/');
    p = p.replaceAll('/$_bucket/', '/');
    p = p.replaceAll('$_bucket/', '');
    if (p.startsWith('http')) return p;
    if (p.startsWith('/')) return '$cdnBase$p';
    return '$cdnBase/$p';
  }

  String _uzanti(XFile dosya) {
    final ad = dosya.name.toLowerCase();
    if (ad.endsWith('.png')) return 'png';
    if (ad.endsWith('.webp')) return 'webp';
    return 'jpg';
  }

  String _icerikTipi(String uzanti) {
    if (uzanti == 'png') return 'image/png';
    if (uzanti == 'webp') return 'image/webp';
    return 'image/jpeg';
  }

  // Resim sectirir, webde de mobilde de calisir
  Future<XFile?> resimSec(ImageSource source) async {
    try {
      return await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1200,
      );
    } catch (e) {
      debugPrint("Resim secme hatasi: $e");
      rethrow;
    }
  }

  Future<String> _r2yeYukle(XFile dosya, String yol) async {
    final bytes = await dosya.readAsBytes();
    final minio = _minioClient();
    await minio.putObject(
      _bucket,
      yol,
      Stream.value(bytes),
      size: bytes.length,
      metadata: {'Content-Type': _icerikTipi(_uzanti(dosya))},
    );
    return yol;
  }

  // Profil resmini R2'ye yukler, yolunu doner
  Future<String> profilResmiYukle(XFile dosya) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw 'Oturum bulunamadi';
    final ts = DateTime.now().millisecondsSinceEpoch;
    final yol = 'images/ustalar/profil/${user.uid}-$ts.${_uzanti(dosya)}';
    return _r2yeYukle(dosya, yol);
  }

  // Is fotografini R2'ye yukler, yolunu doner
  Future<String> isFotografiYukle(XFile dosya) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw 'Oturum bulunamadi';
    final ts = DateTime.now().millisecondsSinceEpoch;
    final yol = 'images/ustalar/isler/${user.uid}/$ts.${_uzanti(dosya)}';
    return _r2yeYukle(dosya, yol);
  }

  // Sectir + profil resmi olarak yukle, yolu doner. Vazgecerse null.
  Future<String?> secVeProfilYukle() async {
    final dosya = await resimSec(ImageSource.gallery);
    if (dosya == null) return null;
    return profilResmiYukle(dosya);
  }
}