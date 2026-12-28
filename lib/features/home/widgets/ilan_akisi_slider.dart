// lib/features/home/widgets/ilan_akisi_slider.dart - TAMAMEN FIXLENDI
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ustam_gelsin/core/models/ilan_model.dart';
import 'package:ustam_gelsin/core/services/ad_service.dart';
import 'package:ustam_gelsin/core/constants/meslekler_data.dart';
import 'package:ustam_gelsin/features/usta/screens/usta_auth_page.dart';

class IlanAkisiSlider extends StatelessWidget {
  final double? ustaLat;
  final double? ustaLng;
  const IlanAkisiSlider({super.key, this.ustaLat, this.ustaLng});

  String? _getKategoriResmi(String kategori) {
    try {
      final meslek = MesleklerData.hizmetlerDetayli.firstWhere((m) => m.isim.toUpperCase() == kategori.toUpperCase());
      return meslek.resimYolu;
    } catch (_) { return null; }
  }

  @override
  Widget build(BuildContext context) {
    final isWeb = MediaQuery.of(context).size.width > 600;
    return StreamBuilder<List<IlanModel>>(
      stream: AdService().getAktifIlanlar(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text("Hata oluştu."));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData || snapshot.data!.isEmpty) return const Center(child: Text("İlan bulunmuyor."));

        List<IlanModel> ilanlar = snapshot.data!.where((i){
          bool acil1 = i.isAcil == true;
          bool acil2 = i.teknikDetaylar['isAcil'] == true;
          return!acil1 &&!acil2;
        }).toList()..sort((a,b)=> b.tarih.compareTo(a.tarih));
        ilanlar = ilanlar.take(6).toList();
        if (ilanlar.isEmpty) return const SizedBox.shrink();

        // WEB'DE YATAY, MOBIL'DE DIKEY - TAKILMA BITTI
        if (isWeb) {
          return ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {PointerDeviceKind.touch}, scrollbars: false),
            child: SizedBox(
              height: 256,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                cacheExtent: 1000,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: ilanlar.length,
                itemBuilder: (context, index)=> SizedBox(width: 380, child: _ilanKarti(context, ilanlar[index])),
              ),
            ),
          );
        } else {
          return Column(
            children: ilanlar.map((e)=> _ilanKarti(context, e)).toList(),
          );
        }
      },
    );
  }

  Widget _ilanKarti(BuildContext context, IlanModel ilan) {
    final kategoriResim = _getKategoriResmi(ilan.kategori);
    final detaylar = ilan.teknikDetaylar.values.where((e)=> e!=null && e.toString().isNotEmpty && e.toString()!="false").take(2).map((e)=> e.toString()).join('  •  ');
    return RepaintBoundary(
      child: GestureDetector(
        onTap: ()=> Navigator.push(context, MaterialPageRoute(builder: (_)=> const UstaAuthPage(role: "usta"))),
        child: Container(
          margin: const EdgeInsets.only(bottom:12, right: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.10), blurRadius: 18, offset: const Offset(0, 8))]),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(children:[
              SizedBox(
                width: double.infinity,
                height: 240,
                child: (ilan.resimler.isNotEmpty && ilan.resimler.first.isNotEmpty)
                    ? CachedNetworkImage(imageUrl: ilan.resimler.first, fit: BoxFit.cover, memCacheWidth: 760,
                    errorWidget: (_,__,___)=> kategoriResim!=null? Image.asset(kategoriResim, fit:BoxFit.cover) : Container(color: const Color(0xFF111111), child: const Icon(Icons.build, color: Colors.white24, size: 40)))
                    : (kategoriResim!=null? Image.asset(kategoriResim, fit:BoxFit.cover) : Container(color: const Color(0xFF111111), child: const Icon(Icons.build, color: Colors.white24, size: 40))),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.65), borderRadius: BorderRadius.circular(20)),
                  child: Text("${ilan.teklifSayisi} Teklif", style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ),
              Positioned(
                left: 0, right: 0, bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black.withOpacity(0.88)],
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
                        Container(width: 28, height: 2, color: const Color(0xFFDC143C)),
                        const SizedBox(height: 8),
                        Text(ilan.kategori, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17), maxLines:1, overflow:TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Row(children:[
                          const Icon(Icons.location_on, size: 13, color: Color(0xFFDC143C)),
                          const SizedBox(width: 4),
                          Flexible(child: Text(ilan.sehirIlceMetni??"Konum yok", style: TextStyle(fontSize: 11.5, color: Colors.white.withOpacity(0.88)), maxLines:1, overflow:TextOverflow.ellipsis)),
                        ]),
                        if (detaylar.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(detaylar, style: TextStyle(fontSize: 10.5, color: Colors.white.withOpacity(0.65)), maxLines:1, overflow:TextOverflow.ellipsis),
                        ],
                      ])),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: ()=> Navigator.push(context, MaterialPageRoute(builder: (_)=> const UstaAuthPage(role: "usta"))),
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC143C), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), elevation: 0),
                        child: const Text("Teklif Ver", style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}