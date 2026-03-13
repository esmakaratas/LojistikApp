import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/ilan.dart';
import '../models/bildirim.dart';
import '../models/mesaj.dart';
import 'bildirim_service.dart';

class MesajService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BildirimService _bildirimService = BildirimService();

  String konuIdOlustur(String ilanId, String tasiyiciId) {
    return '${ilanId}_$tasiyiciId';
  }

  Stream<List<MesajKonusu>> kullaniciKonulariniGetir(String kullaniciId) {
    return _firestore
        .collection('mesajKonulari')
        .where('katilimciIds', arrayContains: kullaniciId)
        .orderBy('sonMesajTarihi', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => MesajKonusu.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  Stream<List<Mesaj>> konuMesajlariniGetir(String konuId) {
    return _firestore
        .collection('mesajKonulari')
        .doc(konuId)
        .collection('mesajlar')
        .orderBy('olusturmaTarihi')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Mesaj.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  Future<MesajKonusu?> konuGetir(String konuId) async {
    final doc = await _firestore.collection('mesajKonulari').doc(konuId).get();
    if (!doc.exists || doc.data() == null) return null;
    return MesajKonusu.fromMap(doc.data()!, doc.id);
  }

  Future<void> mesajGonder({
    required Ilan ilan,
    required String tasiyiciId,
    required String gonderenId,
    required String metin,
    required String tasiyiciAd,
    required String yukSahibiAd,
  }) async {
    final temizMetin = metin.trim();
    if (temizMetin.isEmpty) return;

    final konuId = konuIdOlustur(ilan.id, tasiyiciId);
    final konuRef = _firestore.collection('mesajKonulari').doc(konuId);
    final mesajRef = konuRef.collection('mesajlar').doc();
    final simdi = DateTime.now();

    final batch = _firestore.batch();

    final konu = MesajKonusu(
      id: konuId,
      ilanId: ilan.id,
      yukSahibiId: ilan.yukSahibiId,
      tasiyiciId: tasiyiciId,
      katilimciIds: [ilan.yukSahibiId, tasiyiciId],
      sonMesaj: temizMetin,
      sonMesajGonderenId: gonderenId,
      sonMesajTarihi: simdi,
      olusturmaTarihi: simdi,
      cikisSehir: ilan.cikisSehir,
      varisSehir: ilan.varisSehir,
      tasiyiciAd: tasiyiciAd,
      yukSahibiAd: yukSahibiAd,
    );

    batch.set(konuRef, konu.toMap(), SetOptions(merge: true));
    batch.set(
      mesajRef,
      Mesaj(
        id: mesajRef.id,
        gonderenId: gonderenId,
        metin: temizMetin,
        olusturmaTarihi: simdi,
      ).toMap(),
    );

    await batch.commit();
    await _bildirimService.bildirimOlustur(
      kullaniciId: ilan.yukSahibiId,
      tip: BildirimTipi.yeniMesaj,
      baslik: 'Yeni mesaj',
      icerik: '${tasiyiciAd.isNotEmpty ? tasiyiciAd : 'Taşıyıcı'} size mesaj gönderdi',
      ilgiId: konuId,
      hedefTur: 'konu',
    );
    debugPrint('[Mesaj] Gönderildi — konu: $konuId');
  }

  Future<void> mesajaCevapGonder({
    required MesajKonusu konu,
    required String gonderenId,
    required String metin,
  }) async {
    final temizMetin = metin.trim();
    if (temizMetin.isEmpty) return;

    final konuRef = _firestore.collection('mesajKonulari').doc(konu.id);
    final mesajRef = konuRef.collection('mesajlar').doc();
    final simdi = DateTime.now();

    final batch = _firestore.batch();
    batch.set(
      konuRef,
      {
        'sonMesaj': temizMetin,
        'sonMesajGonderenId': gonderenId,
        'sonMesajTarihi': simdi.toIso8601String(),
      },
      SetOptions(merge: true),
    );
    batch.set(
      mesajRef,
      Mesaj(
        id: mesajRef.id,
        gonderenId: gonderenId,
        metin: temizMetin,
        olusturmaTarihi: simdi,
      ).toMap(),
    );

    await batch.commit();
    final aliciId = gonderenId == konu.yukSahibiId
        ? konu.tasiyiciId
        : konu.yukSahibiId;
    final gonderenEtiketi = gonderenId == konu.yukSahibiId
        ? (konu.yukSahibiAd?.isNotEmpty == true ? konu.yukSahibiAd! : 'İlan Sahibi')
        : (konu.tasiyiciAd?.isNotEmpty == true ? konu.tasiyiciAd! : 'Taşıyıcı');
    await _bildirimService.bildirimOlustur(
      kullaniciId: aliciId,
      tip: BildirimTipi.yeniMesaj,
      baslik: 'Yeni mesaj',
      icerik: '$gonderenEtiketi size yeni bir mesaj gönderdi',
      ilgiId: konu.id,
      hedefTur: 'konu',
    );
    debugPrint('[Mesaj] Cevap gönderildi — konu: ${konu.id}');
  }
}
