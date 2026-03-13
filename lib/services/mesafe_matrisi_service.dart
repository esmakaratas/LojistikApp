import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/sabitler.dart';
import '../config/sehir_koordinatlari.dart';
import '../models/mesafe_bilgisi.dart';

class MesafeMatrisiService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Bellekteki önbellek — uygulama açık kaldığı sürece tekrar API çağrılmaz
  final Map<String, MesafeBilgisi> _onbellek = {};

  /// İki şehir arası mesafe bilgisini hesaplar.
  /// Öncelik sırası: bellek önbellek → Firestore önbellek → OSRM API → Haversine tahmini
  Future<MesafeBilgisi?> mesafeHesapla(String cikisSehir, String varisSehir) async {
    if (cikisSehir.isEmpty || varisSehir.isEmpty) return null;

    final anahtar = _onbellekAnahtari(cikisSehir, varisSehir);

    // 1. Bellek önbellek
    if (_onbellek.containsKey(anahtar)) {
      return _onbellek[anahtar];
    }

    // 2. Firestore önbellek
    final firestoreSonuc = await _firestoreOnbellekOku(cikisSehir, varisSehir);
    if (firestoreSonuc != null) {
      _onbellek[anahtar] = firestoreSonuc;
      return firestoreSonuc;
    }

    // 3. OSRM API
    final osrmSonuc = await _osrmMesafeHesapla(cikisSehir, varisSehir);
    if (osrmSonuc != null) {
      _onbellek[anahtar] = osrmSonuc;
      _firestoreOnbellekYaz(osrmSonuc);
      return osrmSonuc;
    }

    // 4. Haversine tahmini (fallback)
    final tahmini = _haversineMesafeHesapla(cikisSehir, varisSehir);
    if (tahmini != null) {
      _onbellek[anahtar] = tahmini;
      _firestoreOnbellekYaz(tahmini);
    }
    return tahmini;
  }

  /// Birden fazla şehir çifti için toplu mesafe hesabı (VRP matrisi için)
  Future<Map<String, MesafeBilgisi>> topluMesafeHesapla(
    List<String> sehirler,
  ) async {
    final sonuclar = <String, MesafeBilgisi>{};

    for (int i = 0; i < sehirler.length; i++) {
      for (int j = 0; j < sehirler.length; j++) {
        if (i == j) continue;

        final bilgi = await mesafeHesapla(sehirler[i], sehirler[j]);
        if (bilgi != null) {
          final anahtar = _onbellekAnahtari(sehirler[i], sehirler[j]);
          sonuclar[anahtar] = bilgi;
        }
      }
    }

    return sonuclar;
  }

  /// Bir ilanın tahmini nakliye maliyetini hesaplar
  Future<double?> ilanMaliyetHesapla(String cikisSehir, String varisSehir) async {
    final mesafe = await mesafeHesapla(cikisSehir, varisSehir);
    return mesafe?.toplamTahminiMaliyet;
  }

  /// Bir ilanın karlılığını hesaplar (ücret - maliyet)
  Future<Map<String, double>?> karlilikHesapla({
    required String cikisSehir,
    required String varisSehir,
    required double ucret,
  }) async {
    final mesafe = await mesafeHesapla(cikisSehir, varisSehir);
    if (mesafe == null) return null;

    final kar = ucret - mesafe.toplamTahminiMaliyet;
    final karOrani = ucret > 0 ? (kar / ucret) * 100 : 0.0;

    return {
      'mesafeKm': mesafe.mesafeKm,
      'yakitMaliyeti': mesafe.tahminiBenzinMaliyeti,
      'otoyolMaliyeti': mesafe.tahminiOtoyolMaliyeti,
      'toplamMaliyet': mesafe.toplamTahminiMaliyet,
      'ucret': ucret,
      'kar': kar,
      'karOrani': karOrani,
      'sureDakika': mesafe.tahminiSureDakika.toDouble(),
    };
  }

  // ─── OSRM API ────────────────────────────────────────────

  Future<MesafeBilgisi?> _osrmMesafeHesapla(
    String cikisSehir,
    String varisSehir,
  ) async {
    final cikisKoord = SehirKoordinatlari.getir(cikisSehir);
    final varisKoord = SehirKoordinatlari.getir(varisSehir);

    if (cikisKoord == null || varisKoord == null) return null;

    try {
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${cikisKoord.lng},${cikisKoord.lat};'
        '${varisKoord.lng},${varisKoord.lat}'
        '?overview=false',
      );

      final response = await http
          .get(url, headers: {'User-Agent': 'LojistikApp/1.0'})
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['code'] == 'Ok' && data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final route = data['routes'][0];
          final mesafeM = (route['distance'] as num).toDouble();
          final sureSn = (route['duration'] as num).toDouble();

          final mesafeKm = mesafeM / 1000.0;
          final sureDk = (sureSn / 60.0).round();

          return _mesafeBilgisiOlustur(
            cikisSehir: cikisSehir,
            varisSehir: varisSehir,
            mesafeKm: mesafeKm,
            sureDakika: sureDk,
            kaynak: MesafeKaynagi.osrm,
          );
        }
      }

      debugPrint('[Mesafe] OSRM API başarısız: ${response.statusCode}');
    } catch (e) {
      debugPrint('[Mesafe] OSRM API hatası: $e');
    }

    return null;
  }

  // ─── Haversine (Kuş Uçuşu + Düzeltme Faktörü) ──────────

  MesafeBilgisi? _haversineMesafeHesapla(
    String cikisSehir,
    String varisSehir,
  ) {
    final cikisKoord = SehirKoordinatlari.getir(cikisSehir);
    final varisKoord = SehirKoordinatlari.getir(varisSehir);

    if (cikisKoord == null || varisKoord == null) return null;

    final kusUcusuKm = _haversineFormulu(
      cikisKoord.lat, cikisKoord.lng,
      varisKoord.lat, varisKoord.lng,
    );

    // Türkiye'nin dağlık yapısı nedeniyle kuş uçuşunu 1.35 ile çarp
    final tahminiYolKm = kusUcusuKm * 1.35;
    final tahminiSureDk = (tahminiYolKm / 70.0 * 60.0).round(); // ~70 km/h ortalama

    return _mesafeBilgisiOlustur(
      cikisSehir: cikisSehir,
      varisSehir: varisSehir,
      mesafeKm: tahminiYolKm,
      sureDakika: tahminiSureDk,
      kaynak: MesafeKaynagi.tahmini,
    );
  }

  double _haversineFormulu(double lat1, double lng1, double lat2, double lng2) {
    const R = 6371.0; // Dünya yarıçapı (km)
    final dLat = _derece2Radyan(lat2 - lat1);
    final dLng = _derece2Radyan(lng2 - lng1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_derece2Radyan(lat1)) *
            cos(_derece2Radyan(lat2)) *
            sin(dLng / 2) *
            sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return R * c;
  }

  double _derece2Radyan(double derece) => derece * pi / 180.0;

  // ─── Maliyet Hesabı ──────────────────────────────────────

  MesafeBilgisi _mesafeBilgisiOlustur({
    required String cikisSehir,
    required String varisSehir,
    required double mesafeKm,
    required int sureDakika,
    required MesafeKaynagi kaynak,
  }) {
    // L/100km → L/km dönüşümü yaparak toplam yakıt hesapla
    final yakitLitre = mesafeKm * (Sabitler.varsayilanYakitTuketimi / 100.0);
    final benzinMaliyet = yakitLitre * Sabitler.varsayilanYakitFiyati;
    final otoyolMaliyet = mesafeKm * Sabitler.varsayilanOtoyolMaliyeti;
    final toplamMaliyet = benzinMaliyet + otoyolMaliyet;

    return MesafeBilgisi(
      cikisSehir: cikisSehir,
      varisSehir: varisSehir,
      mesafeKm: mesafeKm,
      tahminiBenzinMaliyeti: benzinMaliyet,
      tahminiOtoyolMaliyeti: otoyolMaliyet,
      toplamTahminiMaliyet: toplamMaliyet,
      tahminiSureDakika: sureDakika,
      kaynak: kaynak,
    );
  }

  // ─── Firestore Önbellek ──────────────────────────────────

  String _onbellekAnahtari(String cikis, String varis) =>
      '${cikis.trim()}_${varis.trim()}';

  String _firestoreDocId(String cikis, String varis) {
    final a = cikis.trim();
    final b = varis.trim();
    // Sıralı saklayarak A→B ve B→A için tek kayıt kullanılmasını önle
    // (mesafe simetrik ama yol aynı olmayabilir, bu yüzden yönlü saklıyoruz)
    return '${a}_$b';
  }

  Future<MesafeBilgisi?> _firestoreOnbellekOku(
    String cikisSehir,
    String varisSehir,
  ) async {
    try {
      final docId = _firestoreDocId(cikisSehir, varisSehir);
      final doc = await _firestore
          .collection('mesafeOnbellek')
          .doc(docId)
          .get()
          .timeout(const Duration(seconds: 5));

      if (doc.exists && doc.data() != null) {
        debugPrint('[Mesafe] Firestore önbellek bulundu: $docId');
        final bilgi = MesafeBilgisi.fromMap(doc.data()!);
        return MesafeBilgisi(
          cikisSehir: bilgi.cikisSehir,
          varisSehir: bilgi.varisSehir,
          mesafeKm: bilgi.mesafeKm,
          tahminiBenzinMaliyeti: bilgi.tahminiBenzinMaliyeti,
          tahminiOtoyolMaliyeti: bilgi.tahminiOtoyolMaliyeti,
          toplamTahminiMaliyet: bilgi.toplamTahminiMaliyet,
          tahminiSureDakika: bilgi.tahminiSureDakika,
          kaynak: MesafeKaynagi.onbellek,
        );
      }
    } catch (e) {
      debugPrint('[Mesafe] Firestore önbellek okuma hatası: $e');
    }
    return null;
  }

  Future<void> _firestoreOnbellekYaz(MesafeBilgisi bilgi) async {
    try {
      final docId = _firestoreDocId(bilgi.cikisSehir, bilgi.varisSehir);
      await _firestore.collection('mesafeOnbellek').doc(docId).set({
        ...bilgi.toMap(),
        'guncellenmeTarihi': FieldValue.serverTimestamp(),
      });
      debugPrint('[Mesafe] Firestore önbelleğe yazıldı: $docId');
    } catch (e) {
      debugPrint('[Mesafe] Firestore önbellek yazma hatası: $e');
    }
  }

  /// Tüm önbelleği temizler (test / debug için)
  void onbellekTemizle() {
    _onbellek.clear();
    debugPrint('[Mesafe] Bellek önbelleği temizlendi');
  }
}
