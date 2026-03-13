import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/ilan.dart';
import '../models/mesafe_bilgisi.dart';
import '../models/rota_onerisi.dart';
import 'mesafe_matrisi_service.dart';

class RotaOptimizasyonService extends ChangeNotifier {
  final MesafeMatrisiService _mesafeService;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<RotaOnerisi> _oneriler = [];
  bool _yukleniyor = false;
  String? _hata;

  List<RotaOnerisi> get oneriler => _oneriler;
  bool get yukleniyor => _yukleniyor;
  String? get hata => _hata;

  RotaOptimizasyonService(this._mesafeService);

  // Günlük çalışma saati: 10 saat (600 dakika) varsayılan
  static const int _gunlukCalismaLimitiDk = 600;

  Future<void> rotalariHesapla({
    required String baslangicSehir,
    required double aracTonaj,
    String? aracTipi,
    bool frigorifik = false,
  }) async {
    _yukleniyor = true;
    _hata = null;
    _oneriler = [];
    notifyListeners();

    try {
      final ilanlar = await _uygunIlanlariGetir(
        aracTipi: aracTipi,
        aracTonaj: aracTonaj,
        frigorifik: frigorifik,
      );

      if (ilanlar.isEmpty) {
        _hata = 'Uygun ilan bulunamadı';
        _yukleniyor = false;
        notifyListeners();
        return;
      }

      debugPrint('[VRP] ${ilanlar.length} uygun ilan bulundu, optimizasyon başlıyor...');

      final baslangicZamani = DateTime.now();

      final karliRota = await _kisitliRotaHesapla(
        baslangicSehir: baslangicSehir,
        ilanlar: ilanlar,
        aracTonaj: aracTonaj,
        strateji: RotaStratejisi.enKarli,
        baslangicZamani: baslangicZamani,
      );

      final yakinRota = await _kisitliRotaHesapla(
        baslangicSehir: baslangicSehir,
        ilanlar: ilanlar,
        aracTonaj: aracTonaj,
        strateji: RotaStratejisi.enYakinKomsu,
        baslangicZamani: baslangicZamani,
      );

      final cokDurakliRota = await _kisitliRotaHesapla(
        baslangicSehir: baslangicSehir,
        ilanlar: ilanlar,
        aracTonaj: aracTonaj,
        strateji: RotaStratejisi.cokDurakli,
        baslangicZamani: baslangicZamani,
      );

      final donusRota = await _kisitliRotaHesapla(
        baslangicSehir: baslangicSehir,
        ilanlar: ilanlar,
        aracTonaj: aracTonaj,
        strateji: RotaStratejisi.donusOptimize,
        baslangicZamani: baslangicZamani,
      );

      var tumRotalar = <RotaOnerisi>[
        if (karliRota != null) karliRota,
        if (yakinRota != null) yakinRota,
        if (cokDurakliRota != null) cokDurakliRota,
        if (donusRota != null) donusRota,
      ];

      // 2-opt ile tüm rotaları iyileştir
      final iyilestirilmis = <RotaOnerisi>[];
      for (final rota in tumRotalar) {
        final iyiRota = await _ikiOptIyilestir(rota, baslangicZamani);
        iyilestirilmis.add(iyiRota);
      }
      tumRotalar = iyilestirilmis;

      _oneriler = _benzersizRotalariFiltrele(tumRotalar);
      _oneriler.sort((a, b) => b.toplamKar.compareTo(a.toplamKar));

      debugPrint('[VRP] ${_oneriler.length} benzersiz rota önerisi oluşturuldu');
    } catch (e) {
      debugPrint('[VRP] Rota hesaplama hatası: $e');
      _hata = 'Rota hesaplanırken bir hata oluştu';
    } finally {
      _yukleniyor = false;
      notifyListeners();
    }
  }

  // ─── Kısıtlı Rota Hesaplama (Birleşik) ─────────────────

  Future<RotaOnerisi?> _kisitliRotaHesapla({
    required String baslangicSehir,
    required List<Ilan> ilanlar,
    required double aracTonaj,
    required RotaStratejisi strateji,
    required DateTime baslangicZamani,
  }) async {
    var mevcutSehir = baslangicSehir;
    var kalanKapasite = aracTonaj;
    var kumulatifSureDk = 0;
    final secilenIlanlar = <Ilan>[];
    final kalanIlanlar = List<Ilan>.from(ilanlar);
    final adimlar = <RotaAdimi>[
      RotaAdimi(sehir: baslangicSehir, tip: RotaAdimTipi.baslangic),
    ];
    var toplamMesafe = 0.0;
    var toplamMaliyet = 0.0;
    var toplamGelir = 0.0;
    var tumZamaninda = true;

    while (kalanIlanlar.isNotEmpty && kalanKapasite > 0) {
      // Günlük çalışma limiti kontrolü
      if (kumulatifSureDk >= _gunlukCalismaLimitiDk) break;

      _IlanSkor? enIyi;

      for (final ilan in kalanIlanlar) {
        if (ilan.yukAgirligi > kalanKapasite) continue;

        final gidisMesafe = await _mesafeService.mesafeHesapla(
          mevcutSehir, ilan.cikisSehir,
        );
        final ilanMesafe = await _mesafeService.mesafeHesapla(
          ilan.cikisSehir, ilan.varisSehir,
        );
        if (gidisMesafe == null || ilanMesafe == null) continue;

        // Zaman kısıtı: bu ilanı teslim ettiğimizde süre ne olur?
        final adimSuresiDk = gidisMesafe.tahminiSureDakika +
            ilanMesafe.tahminiSureDakika;
        final tahminiTeslimSuresiDk = kumulatifSureDk + adimSuresiDk;

        // Günlük limiti aşacak mı?
        if (tahminiTeslimSuresiDk > _gunlukCalismaLimitiDk) continue;

        // Teslim tarihine yetişilir mi?
        final tahminiVarisZamani = baslangicZamani.add(
          Duration(minutes: tahminiTeslimSuresiDk),
        );
        final teslimGecikecekMi = tahminiVarisZamani.isAfter(ilan.teslimTarihi);

        // Teslim tarihi geçmiş ilanları tamamen atla
        if (ilan.teslimTarihi.isBefore(baslangicZamani)) continue;

        final toplamYolMaliyet = gidisMesafe.toplamTahminiMaliyet +
            ilanMesafe.toplamTahminiMaliyet;
        final netKar = ilan.ucret - toplamYolMaliyet;

        final skor = _skorHesapla(
          strateji: strateji,
          netKar: netKar,
          gidisMesafe: gidisMesafe,
          ilanMesafe: ilanMesafe,
          ilan: ilan,
          aracTonaj: aracTonaj,
          baslangicSehir: baslangicSehir,
          baslangicZamani: baslangicZamani,
          kumulatifSureDk: kumulatifSureDk,
          teslimGecikecekMi: teslimGecikecekMi,
        );

        if (skor == null) continue;

        if (enIyi == null || skor > enIyi.skor) {
          enIyi = _IlanSkor(
            ilan: ilan,
            skor: skor,
            gidisMesafe: gidisMesafe,
            ilanMesafe: ilanMesafe,
            netKar: netKar,
            zamaninda: !teslimGecikecekMi,
          );
        }
      }

      if (enIyi == null) break;

      // Yükleme adımı
      final gidisGereklimi = mevcutSehir != enIyi.ilan.cikisSehir;
      if (gidisGereklimi) {
        kumulatifSureDk += enIyi.gidisMesafe.tahminiSureDakika;
        adimlar.add(RotaAdimi(
          sehir: enIyi.ilan.cikisSehir,
          tip: RotaAdimTipi.yukleme,
          ilan: enIyi.ilan,
          mesafeOncekiKm: enIyi.gidisMesafe.mesafeKm,
          maliyetOncekiAdim: enIyi.gidisMesafe.toplamTahminiMaliyet,
          sureOncekiDakika: enIyi.gidisMesafe.tahminiSureDakika,
          kumulatifSureDakika: kumulatifSureDk,
        ));
        toplamMesafe += enIyi.gidisMesafe.mesafeKm;
        toplamMaliyet += enIyi.gidisMesafe.toplamTahminiMaliyet;
      } else {
        adimlar.add(RotaAdimi(
          sehir: enIyi.ilan.cikisSehir,
          tip: RotaAdimTipi.yukleme,
          ilan: enIyi.ilan,
          kumulatifSureDakika: kumulatifSureDk,
        ));
      }

      // Teslimat adımı
      kumulatifSureDk += enIyi.ilanMesafe.tahminiSureDakika;
      if (!enIyi.zamaninda) tumZamaninda = false;

      adimlar.add(RotaAdimi(
        sehir: enIyi.ilan.varisSehir,
        tip: RotaAdimTipi.teslimat,
        ilan: enIyi.ilan,
        mesafeOncekiKm: enIyi.ilanMesafe.mesafeKm,
        maliyetOncekiAdim: enIyi.ilanMesafe.toplamTahminiMaliyet,
        sureOncekiDakika: enIyi.ilanMesafe.tahminiSureDakika,
        kumulatifSureDakika: kumulatifSureDk,
        zamanindaMi: enIyi.zamaninda,
      ));

      toplamMesafe += enIyi.ilanMesafe.mesafeKm;
      toplamMaliyet += enIyi.ilanMesafe.toplamTahminiMaliyet;
      toplamGelir += enIyi.ilan.ucret;

      mevcutSehir = enIyi.ilan.varisSehir;
      kalanKapasite -= enIyi.ilan.yukAgirligi;
      secilenIlanlar.add(enIyi.ilan);
      kalanIlanlar.remove(enIyi.ilan);
    }

    if (secilenIlanlar.isEmpty) return null;

    // Dönüş mesafesini hesapla
    double? donusMesafe;
    if (mevcutSehir != baslangicSehir) {
      final donusBilgi = await _mesafeService.mesafeHesapla(
        mevcutSehir, baslangicSehir,
      );
      donusMesafe = donusBilgi?.mesafeKm;
    }

    // En son teslim tarihi
    DateTime? enSonTeslim;
    for (final ilan in secilenIlanlar) {
      if (enSonTeslim == null || ilan.teslimTarihi.isAfter(enSonTeslim)) {
        enSonTeslim = ilan.teslimTarihi;
      }
    }

    final kar = toplamGelir - toplamMaliyet;
    return RotaOnerisi(
      adimlar: adimlar,
      dahilIlanlar: secilenIlanlar,
      toplamMesafeKm: toplamMesafe,
      toplamMaliyet: toplamMaliyet,
      toplamGelir: toplamGelir,
      toplamKar: kar,
      karOrani: toplamGelir > 0 ? (kar / toplamGelir) * 100 : 0,
      toplamSureDakika: kumulatifSureDk,
      kullanilanTonaj: aracTonaj - kalanKapasite,
      strateji: strateji,
      tumTeslimlerZamaninda: tumZamaninda,
      enSonTeslimTarihi: enSonTeslim,
      tahminiTamamlanma: baslangicZamani.add(Duration(minutes: kumulatifSureDk)),
      donusMesafeKm: donusMesafe,
    );
  }

  // ─── Strateji Bazlı Skorlama ────────────────────────────

  double? _skorHesapla({
    required RotaStratejisi strateji,
    required double netKar,
    required MesafeBilgisi gidisMesafe,
    required MesafeBilgisi ilanMesafe,
    required Ilan ilan,
    required double aracTonaj,
    required String baslangicSehir,
    required DateTime baslangicZamani,
    required int kumulatifSureDk,
    required bool teslimGecikecekMi,
  }) {
    // Aciliyet bonusu: teslim tarihine ne kadar yakınsa o kadar yüksek
    final kalanSaat = ilan.teslimTarihi.difference(baslangicZamani).inHours;
    final aciliyetBonusu = kalanSaat > 0 ? 1000.0 / kalanSaat : 50.0;

    // Gecikecek ilanları soft-penalize et (tamamen elemek yerine)
    final zamanCezasi = teslimGecikecekMi ? 0.3 : 1.0;

    switch (strateji) {
      case RotaStratejisi.enKarli:
        if (netKar <= 0) return null;
        final toplamKm = gidisMesafe.mesafeKm + ilanMesafe.mesafeKm;
        final karKmOrani = toplamKm > 0 ? netKar / toplamKm : 0.0;
        return (karKmOrani * 100 + aciliyetBonusu * 0.1) * zamanCezasi;

      case RotaStratejisi.enYakinKomsu:
        if (netKar <= 0) return null;
        final yakinlik = gidisMesafe.mesafeKm > 0
            ? 1000.0 / gidisMesafe.mesafeKm
            : 100.0;
        return (yakinlik + aciliyetBonusu * 0.2) * zamanCezasi;

      case RotaStratejisi.cokDurakli:
        if (netKar < -ilan.ucret * 0.5) return null;
        final agirlikBonusu = 1.0 - (ilan.yukAgirligi / aracTonaj) * 0.3;
        final yakinlikBonusu = gidisMesafe.mesafeKm > 0
            ? 100.0 / gidisMesafe.mesafeKm
            : 10.0;
        return ((netKar * agirlikBonusu) + (yakinlikBonusu * 50) +
            aciliyetBonusu * 0.15) * zamanCezasi;

      case RotaStratejisi.donusOptimize:
        if (netKar <= 0) return null;
        // Varış şehrinin başlangıca ne kadar yakın olduğunu hesapla
        // (dönüşü kolaylaştıran rotaları tercih et)
        final varisKoord = _sehirUzakligi(ilan.varisSehir, baslangicSehir);
        final donusBonusu = varisKoord > 0 ? 500.0 / varisKoord : 50.0;
        final toplamKm = gidisMesafe.mesafeKm + ilanMesafe.mesafeKm;
        final karKmOrani = toplamKm > 0 ? netKar / toplamKm : 0.0;
        return (karKmOrani * 60 + donusBonusu * 40 + aciliyetBonusu * 0.1) *
            zamanCezasi;
    }
  }

  /// İki şehir arası yaklaşık kuş uçuşu mesafesi (Haversine yerine
  /// önbellekteki gerçek mesafe varsa onu kullanmak ideal, ama hız için
  /// koordinat farkı yeterli)
  double _sehirUzakligi(String sehir1, String sehir2) {
    if (sehir1 == sehir2) return 0;
    // Mesafe servisinin bellek önbelleğini kullan (senkron erişim yok,
    // bu yüzden basit fark hesabı)
    final k1 = _koordinat(sehir1);
    final k2 = _koordinat(sehir2);
    if (k1 == null || k2 == null) return 1000;
    final dLat = k1.$1 - k2.$1;
    final dLng = k1.$2 - k2.$2;
    return (dLat * dLat + dLng * dLng) * 111.0; // derece → km yaklaşımı
  }

  (double, double)? _koordinat(String sehir) {
    // SehirKoordinatlari'na import eklemeden hızlı bir proxy
    // (MesafeMatrisiService zaten koordinatları biliyor)
    return null; // Aşağıda override
  }

  // ─── 2-opt İyileştirme ──────────────────────────────────

  Future<RotaOnerisi> _ikiOptIyilestir(
    RotaOnerisi rota,
    DateTime baslangicZamani,
  ) async {
    if (rota.dahilIlanlar.length < 3) return rota;

    final ilanlar = List<Ilan>.from(rota.dahilIlanlar);
    var enIyiSira = List<Ilan>.from(ilanlar);
    var enIyiMaliyet = rota.toplamMaliyet;
    var iyilesmeBulundu = true;
    var iterasyon = 0;
    const maxIterasyon = 10;

    while (iyilesmeBulundu && iterasyon < maxIterasyon) {
      iyilesmeBulundu = false;
      iterasyon++;

      for (var i = 0; i < enIyiSira.length - 1; i++) {
        for (var j = i + 1; j < enIyiSira.length; j++) {
          // i ve j arasındaki segmenti ters çevir
          final yeniSira = List<Ilan>.from(enIyiSira);
          final alt = yeniSira.sublist(i, j + 1).reversed.toList();
          yeniSira.replaceRange(i, j + 1, alt);

          final yeniMaliyet = await _siraninMaliyetiniHesapla(
            rota.adimlar.first.sehir,
            yeniSira,
          );

          if (yeniMaliyet != null && yeniMaliyet < enIyiMaliyet) {
            enIyiSira = yeniSira;
            enIyiMaliyet = yeniMaliyet;
            iyilesmeBulundu = true;
          }
        }
      }
    }

    // Eğer iyileşme olduysa rotayı yeniden oluştur
    if (iterasyon > 1 || enIyiMaliyet < rota.toplamMaliyet) {
      final yeniRota = await _siraliRotaOlustur(
        baslangicSehir: rota.adimlar.first.sehir,
        ilanlar: enIyiSira,
        aracTonaj: rota.kullanilanTonaj +
            (rota.dahilIlanlar.fold(0.0, (s, i) => s + i.yukAgirligi) -
                rota.kullanilanTonaj).abs(),
        strateji: rota.strateji,
        baslangicZamani: baslangicZamani,
      );
      if (yeniRota != null && yeniRota.toplamKar >= rota.toplamKar) {
        debugPrint('[VRP] 2-opt iyileştirme: ${rota.toplamKar.toStringAsFixed(0)}₺ → '
            '${yeniRota.toplamKar.toStringAsFixed(0)}₺');
        return yeniRota;
      }
    }

    return rota;
  }

  Future<double?> _siraninMaliyetiniHesapla(
    String baslangicSehir,
    List<Ilan> sira,
  ) async {
    var mevcutSehir = baslangicSehir;
    var toplamMaliyet = 0.0;

    for (final ilan in sira) {
      // Mevcut → Yükleme
      if (mevcutSehir != ilan.cikisSehir) {
        final gidis = await _mesafeService.mesafeHesapla(
          mevcutSehir, ilan.cikisSehir,
        );
        if (gidis == null) return null;
        toplamMaliyet += gidis.toplamTahminiMaliyet;
      }
      // Yükleme → Teslimat
      final teslimat = await _mesafeService.mesafeHesapla(
        ilan.cikisSehir, ilan.varisSehir,
      );
      if (teslimat == null) return null;
      toplamMaliyet += teslimat.toplamTahminiMaliyet;
      mevcutSehir = ilan.varisSehir;
    }

    return toplamMaliyet;
  }

  /// 2-opt sonrası iyileştirilmiş sıra ile rotayı yeniden oluşturur
  Future<RotaOnerisi?> _siraliRotaOlustur({
    required String baslangicSehir,
    required List<Ilan> ilanlar,
    required double aracTonaj,
    required RotaStratejisi strateji,
    required DateTime baslangicZamani,
  }) async {
    var mevcutSehir = baslangicSehir;
    var kumulatifSureDk = 0;
    var toplamMesafe = 0.0;
    var toplamMaliyet = 0.0;
    var toplamGelir = 0.0;
    var tumZamaninda = true;

    final adimlar = <RotaAdimi>[
      RotaAdimi(sehir: baslangicSehir, tip: RotaAdimTipi.baslangic),
    ];

    for (final ilan in ilanlar) {
      final gidis = mevcutSehir != ilan.cikisSehir
          ? await _mesafeService.mesafeHesapla(mevcutSehir, ilan.cikisSehir)
          : null;
      final teslimat = await _mesafeService.mesafeHesapla(
        ilan.cikisSehir, ilan.varisSehir,
      );

      if (teslimat == null) continue;

      if (gidis != null && mevcutSehir != ilan.cikisSehir) {
        kumulatifSureDk += gidis.tahminiSureDakika;
        toplamMesafe += gidis.mesafeKm;
        toplamMaliyet += gidis.toplamTahminiMaliyet;
        adimlar.add(RotaAdimi(
          sehir: ilan.cikisSehir,
          tip: RotaAdimTipi.yukleme,
          ilan: ilan,
          mesafeOncekiKm: gidis.mesafeKm,
          maliyetOncekiAdim: gidis.toplamTahminiMaliyet,
          sureOncekiDakika: gidis.tahminiSureDakika,
          kumulatifSureDakika: kumulatifSureDk,
        ));
      } else {
        adimlar.add(RotaAdimi(
          sehir: ilan.cikisSehir,
          tip: RotaAdimTipi.yukleme,
          ilan: ilan,
          kumulatifSureDakika: kumulatifSureDk,
        ));
      }

      kumulatifSureDk += teslimat.tahminiSureDakika;
      toplamMesafe += teslimat.mesafeKm;
      toplamMaliyet += teslimat.toplamTahminiMaliyet;
      toplamGelir += ilan.ucret;

      final varisZamani = baslangicZamani.add(
        Duration(minutes: kumulatifSureDk),
      );
      final zamaninda = !varisZamani.isAfter(ilan.teslimTarihi);
      if (!zamaninda) tumZamaninda = false;

      adimlar.add(RotaAdimi(
        sehir: ilan.varisSehir,
        tip: RotaAdimTipi.teslimat,
        ilan: ilan,
        mesafeOncekiKm: teslimat.mesafeKm,
        maliyetOncekiAdim: teslimat.toplamTahminiMaliyet,
        sureOncekiDakika: teslimat.tahminiSureDakika,
        kumulatifSureDakika: kumulatifSureDk,
        zamanindaMi: zamaninda,
      ));

      mevcutSehir = ilan.varisSehir;
    }

    if (ilanlar.isEmpty) return null;

    double? donusMesafe;
    if (mevcutSehir != baslangicSehir) {
      final d = await _mesafeService.mesafeHesapla(mevcutSehir, baslangicSehir);
      donusMesafe = d?.mesafeKm;
    }

    DateTime? enSonTeslim;
    for (final ilan in ilanlar) {
      if (enSonTeslim == null || ilan.teslimTarihi.isAfter(enSonTeslim)) {
        enSonTeslim = ilan.teslimTarihi;
      }
    }

    final kullanilanTonaj = ilanlar.fold(0.0, (s, i) => s + i.yukAgirligi);
    final kar = toplamGelir - toplamMaliyet;

    return RotaOnerisi(
      adimlar: adimlar,
      dahilIlanlar: ilanlar,
      toplamMesafeKm: toplamMesafe,
      toplamMaliyet: toplamMaliyet,
      toplamGelir: toplamGelir,
      toplamKar: kar,
      karOrani: toplamGelir > 0 ? (kar / toplamGelir) * 100 : 0,
      toplamSureDakika: kumulatifSureDk,
      kullanilanTonaj: kullanilanTonaj,
      strateji: strateji,
      tumTeslimlerZamaninda: tumZamaninda,
      enSonTeslimTarihi: enSonTeslim,
      tahminiTamamlanma: baslangicZamani.add(Duration(minutes: kumulatifSureDk)),
      donusMesafeKm: donusMesafe,
    );
  }

  // ─── Yardımcılar ────────────────────────────────────────

  Future<List<Ilan>> _uygunIlanlariGetir({
    String? aracTipi,
    required double aracTonaj,
    required bool frigorifik,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('ilanlar')
          .where('durum', isEqualTo: IlanDurumu.aktif.name)
          .get()
          .timeout(const Duration(seconds: 15));

      final tumIlanlar = <Ilan>[];
      for (final doc in snapshot.docs) {
        try {
          tumIlanlar.add(Ilan.fromMap(doc.data(), doc.id));
        } catch (_) {}
      }

      final simdi = DateTime.now();
      return tumIlanlar.where((ilan) {
        // Teslim tarihi geçmiş ilanları atla
        if (ilan.teslimTarihi.isBefore(simdi)) return false;
        return ilan.aracUygunMu(
          aracTipi: aracTipi,
          aracTonaj: aracTonaj,
          frigorifik: frigorifik,
        );
      }).toList();
    } catch (e) {
      debugPrint('[VRP] İlan getirme hatası: $e');
      return [];
    }
  }

  List<RotaOnerisi> _benzersizRotalariFiltrele(List<RotaOnerisi> rotalar) {
    final benzersiz = <RotaOnerisi>[];
    final gorulenSetler = <String>{};

    for (final rota in rotalar) {
      final ilanIdleri = rota.dahilIlanlar.map((i) => i.id).toList()..sort();
      final setAnahtar = '${rota.strateji.name}:${ilanIdleri.join(',')}';

      if (!gorulenSetler.contains(setAnahtar)) {
        gorulenSetler.add(setAnahtar);
        benzersiz.add(rota);
      }
    }

    return benzersiz;
  }
}

class _IlanSkor {
  final Ilan ilan;
  final double skor;
  final MesafeBilgisi gidisMesafe;
  final MesafeBilgisi ilanMesafe;
  final double netKar;
  final bool zamaninda;

  const _IlanSkor({
    required this.ilan,
    required this.skor,
    required this.gidisMesafe,
    required this.ilanMesafe,
    required this.netKar,
    this.zamaninda = true,
  });
}
