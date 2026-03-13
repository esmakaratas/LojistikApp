import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../models/ilan.dart';

class IlanService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<Ilan> _ilanlar = [];
  bool _yukleniyor = false;

  List<Ilan> get ilanlar => _ilanlar;
  bool get yukleniyor => _yukleniyor;

  /// Build sırasında notifyListeners çağrısını güvenli hale getirir
  void _guvenliNotifyListeners() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // Build aşamasındayız, frame sonrasına ertele
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  Future<String?> ilanOlustur(Ilan ilan) async {
    try {
      _yukleniyor = true;
      _guvenliNotifyListeners();

      await _firestore.collection('ilanlar').add(ilan.toMap());
      return null;
    } catch (e) {
      debugPrint('İlan oluşturma hatası: $e');
      if (e.toString().contains('PERMISSION_DENIED')) {
        return 'Firestore erişim izni yok. Firebase Console\'dan Firestore Database\'i etkinleştirin.';
      }
      if (e.toString().contains('not been used') ||
          e.toString().contains('disabled')) {
        return 'Firestore API etkin değil. Firebase Console\'dan Firestore Database oluşturun.';
      }
      return 'İlan oluşturulamadı: $e';
    } finally {
      _yukleniyor = false;
      _guvenliNotifyListeners();
    }
  }

  Future<void> ilanlariGetir({
    String? sehirFiltre,
    String? aracTipiFiltre,
    double? aracTonajFiltre,
    bool? frigorifFiltre,
    bool sadaceUygunlar = false,
  }) async {
    debugPrint('[İlan] ilanlariGetir BAŞLADI — sehir: "$sehirFiltre", aracFiltre: $sadaceUygunlar');
    try {
      _yukleniyor = true;
      _guvenliNotifyListeners();

      final sehirFiltreVar = sehirFiltre != null && sehirFiltre.isNotEmpty;

      if (!sehirFiltreVar) {
        try {
          final snapshot = await _firestore
              .collection('ilanlar')
              .where('durum', isEqualTo: IlanDurumu.aktif.name)
              .orderBy('olusturmaTarihi', descending: true)
              .get()
              .timeout(const Duration(seconds: 15));
          _ilanlar = _docsToIlanlar(snapshot.docs);
          if (sadaceUygunlar) {
            _ilanlar = _aracFiltreUygula(
              _ilanlar, aracTipiFiltre, aracTonajFiltre, frigorifFiltre ?? false,
            );
          }
          return;
        } catch (e) {
          debugPrint('[İlan] Basit sorgu hata verdi, güvenli yola geçiliyor: $e');
        }
      }

      final snapshot = await _firestore
          .collection('ilanlar')
          .get()
          .timeout(const Duration(seconds: 15));

      var list = _docsToIlanlar(snapshot.docs)
          .where((i) => i.durum == IlanDurumu.aktif)
          .toList();

      if (sehirFiltreVar) {
        final sehirNorm = _sehirNormalize(sehirFiltre);
        list = list.where((i) => _sehirNormalize(i.cikisSehir) == sehirNorm).toList();
      }

      if (sadaceUygunlar) {
        list = _aracFiltreUygula(list, aracTipiFiltre, aracTonajFiltre, frigorifFiltre ?? false);
      }

      list.sort((a, b) => b.olusturmaTarihi.compareTo(a.olusturmaTarihi));
      _ilanlar = list;
      debugPrint('[İlan] ilanlariGetir BİTTİ — ${_ilanlar.length} ilan');
    } catch (e, st) {
      debugPrint('[İlan] İlanlar getirilirken HATA: $e');
      debugPrint('[İlan] StackTrace: $st');
      _ilanlar = [];
    } finally {
      _yukleniyor = false;
      _guvenliNotifyListeners();
    }
  }

  List<Ilan> _aracFiltreUygula(
    List<Ilan> ilanlar,
    String? aracTipi,
    double? aracTonaj,
    bool frigorifik,
  ) {
    return ilanlar.where((ilan) {
      return ilan.aracUygunMu(
        aracTipi: aracTipi,
        aracTonaj: aracTonaj,
        frigorifik: frigorifik,
      );
    }).toList();
  }

  /// Şehir adını karşılaştırma için normalize eder (trim + küçük harf).
  String _sehirNormalize(String s) => s.trim().toLowerCase();

  /// Dokümanları Ilan listesine çevirir; parse hatası olanları atlayıp loglar.
  List<Ilan> _docsToIlanlar(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final sonuc = <Ilan>[];
    for (final doc in docs) {
      try {
        sonuc.add(Ilan.fromMap(doc.data(), doc.id));
      } catch (e) {
        debugPrint(
          '[İlan] Doküman parse hatası (id: ${doc.id}), atlanıyor. Hata: $e. '
          'data: ${doc.data()}',
        );
      }
    }
    return sonuc;
  }

  Future<void> kullaniciIlanlariniGetir(String kullaniciId) async {
    debugPrint('[İlan] kullaniciIlanlariniGetir BAŞLADI — kullaniciId: "$kullaniciId"');
    try {
      _yukleniyor = true;
      _guvenliNotifyListeners();

      // Önce index'li sorguyu dene
      try {
        final snapshot = await _firestore
            .collection('ilanlar')
            .where('yukSahibiId', isEqualTo: kullaniciId)
            .orderBy('olusturmaTarihi', descending: true)
            .get()
            .timeout(const Duration(seconds: 15));

        _ilanlar = _docsToIlanlar(snapshot.docs);
        debugPrint('[İlan] Index\'li sorgu başarılı, ilan sayısı: ${_ilanlar.length}');
        return;
      } catch (e) {
        debugPrint('[İlan] Index\'li sorgu hata verdi, güvenli yola geçiliyor: $e');
      }

      // Güvenli yol: tüm ilanları çek, bellekte filtrele
      debugPrint('[İlan] Tüm ilanlar çekiliyor (güvenli yol)...');
      final snapshot = await _firestore
          .collection('ilanlar')
          .get()
          .timeout(const Duration(seconds: 15));
      debugPrint('[İlan] Koleksiyondan gelen ham doküman sayısı: ${snapshot.docs.length}');

      var list = _docsToIlanlar(snapshot.docs);
      debugPrint('[İlan] Parse edilen toplam ilan: ${list.length}');

      list = list.where((i) => i.yukSahibiId == kullaniciId).toList();
      debugPrint('[İlan] Kullanıcıya ait ilan sayısı: ${list.length}');

      list.sort((a, b) => b.olusturmaTarihi.compareTo(a.olusturmaTarihi));
      _ilanlar = list;
      debugPrint('[İlan] kullaniciIlanlariniGetir BİTTİ — son liste: ${_ilanlar.length}');
    } catch (e, st) {
      debugPrint('[İlan] Kullanıcı ilanları getirilirken HATA: $e');
      debugPrint('[İlan] StackTrace: $st');
      _ilanlar = [];
    } finally {
      _yukleniyor = false;
      _guvenliNotifyListeners();
    }
  }

  Future<String?> ilanDurumGuncelle(String ilanId, IlanDurumu yeniDurum) async {
    try {
      await _firestore.collection('ilanlar').doc(ilanId).update({
        'durum': yeniDurum.name,
      });
      return null;
    } catch (e) {
      return 'Durum güncellenirken hata: $e';
    }
  }

  Future<String?> ilaniKabulEt(String ilanId, String tasiyiciId) async {
    try {
      await _firestore.collection('ilanlar').doc(ilanId).update({
        'durum': IlanDurumu.tpiAlindi.name,
        'tasiyiciId': tasiyiciId,
      });
      return null;
    } catch (e) {
      return 'İlan kabul edilirken hata: $e';
    }
  }

  /// İlan bilgilerini günceller. Sadece yük sahibi kendi ilanını güncelleyebilir.
  Future<String?> ilanGuncelle(Ilan ilan) async {
    try {
      _yukleniyor = true;
      _guvenliNotifyListeners();

      await _firestore.collection('ilanlar').doc(ilan.id).update(ilan.toMap());
      return null;
    } catch (e) {
      debugPrint('İlan güncelleme hatası: $e');
      if (e.toString().contains('PERMISSION_DENIED')) {
        return 'Bu ilanı güncelleme yetkiniz yok.';
      }
      return 'İlan güncellenirken hata: $e';
    } finally {
      _yukleniyor = false;
      _guvenliNotifyListeners();
    }
  }

  /// İlanı iptal eder (soft delete — durum iptal olur, kayıt kalır).
  Future<String?> ilanIptalEt(String ilanId) async {
    try {
      await _firestore.collection('ilanlar').doc(ilanId).update({
        'durum': IlanDurumu.iptal.name,
      });
      return null;
    } catch (e) {
      debugPrint('İlan iptal hatası: $e');
      return 'İlan iptal edilirken hata: $e';
    }
  }

  /// İlanı kalıcı olarak Firestore'dan siler. Dikkatli kullanılmalı.
  Future<String?> ilanKaliciSil(String ilanId) async {
    try {
      _yukleniyor = true;
      _guvenliNotifyListeners();

      await _firestore.collection('ilanlar').doc(ilanId).delete();
      _ilanlar.removeWhere((i) => i.id == ilanId);
      _guvenliNotifyListeners();
      return null;
    } catch (e) {
      debugPrint('İlan silme hatası: $e');
      return 'İlan silinirken hata: $e';
    } finally {
      _yukleniyor = false;
      _guvenliNotifyListeners();
    }
  }
}
