// lib/core/providers/grok_provider.dart - FINAL V7 - MALZEME DAHIL + LABEL CEVIRI + IL ADI
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../services/grok_service.dart';

class GrokProvider {
  final GrokService _grokService = GrokService();

  // ID -> Turkce label cevirisi. Bilinmeyen id oldugu gibi gider, sistem bozulmaz.
  static const Map<String, String> _labelSozlugu = {
    'yapi_cesidi': 'Uygulama yapılacak yapı çeşidi',
    'oda_sayisi': 'Oda sayısı',
    'alan_kademe': 'Tahmini uygulama alanı (TABAN m², mekanın brüt alanı; boyanacak duvar alanı değildir)',
    'mekan_durumu': 'Mekanın eşya durumu',
    'tavan_boyasi': 'Tavan boyası yapılacak mı',
    'zemin_durumu': 'Mevcut DUVARLARIN durumu (tamir/bakım gerekli mi)',
    'ekstra_islemler': 'Gerekli görülen tamirat ve renk detayları',
    'boya_tip': 'Tercih edilen boya türü',
    'isAcil': 'Acil iş mi',
  };

  // Plaka kodu -> il adi. BOLGE kodu ilId olarak geliyor, LLM koddan anlamiyor.
  static const List<String> _iller = [
    '', 'Adana', 'Adıyaman', 'Afyonkarahisar', 'Ağrı', 'Amasya', 'Ankara', 'Antalya', 'Artvin', 'Aydın', 'Balıkesir',
    'Bilecik', 'Bingöl', 'Bitlis', 'Bolu', 'Burdur', 'Bursa', 'Çanakkale', 'Çankırı', 'Çorum', 'Denizli',
    'Diyarbakır', 'Edirne', 'Elazığ', 'Erzincan', 'Erzurum', 'Eskişehir', 'Gaziantep', 'Giresun', 'Gümüşhane', 'Hakkari',
    'Hatay', 'Isparta', 'Mersin', 'İstanbul', 'İzmir', 'Kars', 'Kastamonu', 'Kayseri', 'Kırklareli', 'Kırşehir',
    'Kocaeli', 'Konya', 'Kütahya', 'Malatya', 'Manisa', 'Kahramanmaraş', 'Mardin', 'Muğla', 'Muş', 'Nevşehir',
    'Niğde', 'Ordu', 'Rize', 'Sakarya', 'Samsun', 'Siirt', 'Sinop', 'Sivas', 'Tekirdağ', 'Tokat',
    'Trabzon', 'Tunceli', 'Şanlıurfa', 'Uşak', 'Van', 'Yozgat', 'Zonguldak', 'Aksaray', 'Bayburt', 'Karaman',
    'Kırıkkale', 'Batman', 'Şırnak', 'Bartın', 'Ardahan', 'Iğdır', 'Yalova', 'Karabük', 'Kilis', 'Osmaniye', 'Düzce',
  ];

  String _ilAdiBul(Map<String, dynamic>? detaylar) {
    final kod = detaylar?['BOLGE']?.toString() ?? detaylar?['bolgeKodu']?.toString() ?? '';
    final plaka = int.tryParse(kod.trim());
    if (plaka != null && plaka >= 1 && plaka < _iller.length) return _iller[plaka];
    return kod.isNotEmpty && plaka == null ? kod : 'Belirtilmedi';
  }

  String _detaylariCevir(Map<String, dynamic>? detaylar) {
    if (detaylar == null || detaylar.isEmpty) return 'Belirtilmedi';
    const atlanacaklar = {'BOLGE', 'bolgeKodu', 'kategoriId', 'kategoriAdi'};
    final satirlar = <String>[];
    for (final e in detaylar.entries) {
      if (atlanacaklar.contains(e.key)) continue;
      final label = _labelSozlugu[e.key] ?? e.key;
      final deger = e.value is List ? (e.value as List).join(', ') : e.value.toString();
      satirlar.add('- $label: $deger');
    }
    return satirlar.isEmpty ? 'Belirtilmedi' : satirlar.join('\n');
  }

  Future<String> getFiyatTahmini({
    required String isAdi,
    required String kategoriAdi,
    required String kategoriId,
    Map<String, dynamic>? detaylar,
  }) async {
    final teknikDetaylar = _detaylariCevir(detaylar);
    final ilAdi = _ilAdiBul(detaylar);

    final prompt = """
Sen Türkiye'de inşaat, tadilat ve teknik hizmetlerin piyasa fiyatlarını bilen uzman bir maliyet analiz motorusun.

Kategori:
$kategoriAdi

İş Tanımı:
$isAdi

İşin Yapılacağı İl:
$ilAdi

Teknik Detaylar:
$teknikDetaylar

Görev:

Türkiye 2026 piyasa koşullarına göre, yukarıdaki ilin yerel piyasa fiyatlarıyla bu iş için tek bir gerçekçi ortalama fiyat hesapla.

Fiyatın Kapsamı:

- Fiyat, MALZEME + İŞÇİLİK dahil tahmini toplam maliyettir.
- Bu bir ön bilgilendirme tahminidir, nihai fiyatı işi yapacak usta yerinde belirler.
- Yerel usta/esnaf piyasasına göre hesapla. Büyük firma, kurumsal şirket veya AVM fiyatı kullanma.
- Fiyata komisyon, aracı payı veya platform ücreti ekleme.
- İstanbul fiyatı kullanma; işin yapılacağı ilin fiyat seviyesini kullan. İl belirtilmemişse Anadolu ortalaması kullan.
- Alan taban m² olarak verilmişse boyanacak/işlenecek yüzey alanını buna göre kendin tahmin et, taban alanını yüzey alanı sanma.
- Abartılı ve şişirilmiş fiyat verme; gerçek piyasada bu işin ortalama kaça yapıldığını ver.

Kurallar:

- Sadece Türkiye fiyatlarını kullan.
- USD, EUR veya yabancı piyasa kullanma.
- Açıklama yazma.
- Gerekçe yazma.
- Metin yazma.
- Tahmin aralığı verme.
- Sadece tek fiyat üret.
- Fiyat 1000 ile 100000000 arasında olmalı.

SADECE aşağıdaki JSON formatında döndür. price alanına hesapladığın fiyatı tam sayı olarak yaz.

{
  "price": <hesapladigin_tam_sayi_fiyat>
}
""";

    try {
      String rawText = await _grokService.sendPrompt(prompt: prompt);

      final data = jsonDecode(rawText) as Map<String, dynamic>;

      if (!data.containsKey("price")) {
        throw Exception("price alanı bulunamadı. Gelen JSON: $rawText");
      }

      final rawPrice = data["price"];
      final intPrice = rawPrice is num
          ? rawPrice.toInt()
          : (int.tryParse(
        rawPrice.toString().replaceAll(RegExp(r'[^0-9]'), ''),
      ) ??
          0);

      if (intPrice == 0) {
        throw Exception("price parse edilemedi: $rawPrice");
      }

      final priceStr = intPrice.toString();

      final formatli = _formatSafePrice(priceStr);
      if (formatli == null) {
        throw Exception("Grok geçersiz fiyat döndü: $rawText");
      }

      debugPrint("✅ [GROK PROVIDER BAŞARILI] $kategoriAdi -> $formatli");
      return formatli;
    } catch (e) {
      debugPrint("❌ GROK PROVIDER HATASI: $e");
      rethrow;
    }
  }

  String? _formatSafePrice(String text) {
    String cleaned = text.replaceAll(RegExp(r'[^0-9]'), '');
    int? price = int.tryParse(cleaned);
    if (price == null || price < 1000 || price > 100000000) return null;
    final formatter = NumberFormat("#,###", "tr_TR");
    return "${formatter.format(price).replaceAll(',', '.')} ₺";
  }
}