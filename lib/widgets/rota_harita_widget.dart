import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../config/sehir_koordinatlari.dart';
import '../config/tema.dart';
import '../models/rota_onerisi.dart';

/// VRP rotasını harita üzerinde gösteren widget.
/// Hem mini (kart içi) hem de tam ekran modunda kullanılır.
class RotaHaritaWidget extends StatelessWidget {
  final List<RotaAdimi> adimlar;
  final bool interaktif;
  final double? height;

  const RotaHaritaWidget({
    super.key,
    required this.adimlar,
    this.interaktif = false,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final noktalar = _noktalarOlustur();
    if (noktalar.isEmpty) {
      return SizedBox(
        height: height ?? 180,
        child: const Center(
          child: Text('Harita verisi yok', style: TextStyle(color: AppTema.textSecondary)),
        ),
      );
    }

    final bounds = LatLngBounds.fromPoints(noktalar.map((n) => n.konum).toList());

    return SizedBox(
      height: height ?? 180,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: FlutterMap(
          options: MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: bounds,
              padding: const EdgeInsets.all(32),
            ),
            interactionOptions: InteractionOptions(
              flags: interaktif
                  ? InteractiveFlag.all
                  : InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.lojistikapp',
            ),
            PolylineLayer(polylines: _polylineOlustur(noktalar)),
            MarkerLayer(markers: _markerlarOlustur(noktalar)),
          ],
        ),
      ),
    );
  }

  List<_HaritaNokta> _noktalarOlustur() {
    final noktalar = <_HaritaNokta>[];
    final eklenenSehirler = <String>{};

    for (final adim in adimlar) {
      if (eklenenSehirler.contains(adim.sehir) && adim.tip != RotaAdimTipi.baslangic) {
        continue;
      }

      final koord = SehirKoordinatlari.getir(adim.sehir);
      if (koord == null) continue;

      noktalar.add(_HaritaNokta(
        konum: LatLng(koord.lat, koord.lng),
        sehir: adim.sehir,
        tip: adim.tip,
      ));
      eklenenSehirler.add(adim.sehir);
    }

    return noktalar;
  }

  List<Polyline> _polylineOlustur(List<_HaritaNokta> noktalar) {
    if (noktalar.length < 2) return [];

    return [
      Polyline(
        points: noktalar.map((n) => n.konum).toList(),
        color: AppTema.primary.withValues(alpha: 0.8),
        strokeWidth: 3.0,
      ),
    ];
  }

  List<Marker> _markerlarOlustur(List<_HaritaNokta> noktalar) {
    return noktalar.map((nokta) {
      final (renk, ikon) = switch (nokta.tip) {
        RotaAdimTipi.baslangic => (AppTema.primary, Icons.my_location),
        RotaAdimTipi.yukleme => (AppTema.accent, Icons.inventory_2),
        RotaAdimTipi.teslimat => (AppTema.success, Icons.where_to_vote),
      };

      return Marker(
        point: nokta.konum,
        width: 90,
        height: 48,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                nokta.sehir,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: renk,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: renk,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: renk.withValues(alpha: 0.4),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(ikon, size: 12, color: Colors.white),
            ),
          ],
        ),
      );
    }).toList();
  }
}

/// İki şehir arası basit harita (ilan detayı için).
class IlanHaritaWidget extends StatelessWidget {
  final String cikisSehir;
  final String varisSehir;
  final double? height;
  final bool interaktif;

  const IlanHaritaWidget({
    super.key,
    required this.cikisSehir,
    required this.varisSehir,
    this.height,
    this.interaktif = false,
  });

  @override
  Widget build(BuildContext context) {
    final cikisKoord = SehirKoordinatlari.getir(cikisSehir);
    final varisKoord = SehirKoordinatlari.getir(varisSehir);

    if (cikisKoord == null || varisKoord == null) {
      return SizedBox(
        height: height ?? 160,
        child: const Center(
          child: Text('Harita verisi yok', style: TextStyle(color: AppTema.textSecondary)),
        ),
      );
    }

    final cikisLatLng = LatLng(cikisKoord.lat, cikisKoord.lng);
    final varisLatLng = LatLng(varisKoord.lat, varisKoord.lng);
    final bounds = LatLngBounds.fromPoints([cikisLatLng, varisLatLng]);

    return SizedBox(
      height: height ?? 160,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: FlutterMap(
          options: MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: bounds,
              padding: const EdgeInsets.all(40),
            ),
            interactionOptions: InteractionOptions(
              flags: interaktif
                  ? InteractiveFlag.all
                  : InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.lojistikapp',
            ),
            PolylineLayer(
              polylines: [
                Polyline(
                  points: [cikisLatLng, varisLatLng],
                  color: AppTema.primary.withValues(alpha: 0.7),
                  strokeWidth: 2.5,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                _sehirMarker(cikisLatLng, cikisSehir, AppTema.success, Icons.circle),
                _sehirMarker(varisLatLng, varisSehir, AppTema.danger, Icons.location_on),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Marker _sehirMarker(LatLng konum, String sehir, Color renk, IconData ikon) {
    return Marker(
      point: konum,
      width: 90,
      height: 48,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Text(
              sehir,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: renk,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: renk,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: renk.withValues(alpha: 0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(ikon, size: 12, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _HaritaNokta {
  final LatLng konum;
  final String sehir;
  final RotaAdimTipi tip;

  const _HaritaNokta({
    required this.konum,
    required this.sehir,
    required this.tip,
  });
}
