import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/bildirim.dart';

class BildirimService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<BildirimModel>> kullaniciBildirimleriniGetir(String kullaniciId) {
    return _firestore
        .collection('bildirimler')
        .where('kullaniciId', isEqualTo: kullaniciId)
        .orderBy('olusturmaTarihi', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => BildirimModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  Stream<int> okunmamisBildirimSayisiGetir(String kullaniciId) {
    return kullaniciBildirimleriniGetir(kullaniciId).map(
      (bildirimler) => bildirimler.where((b) => !b.okunduMu).length,
    );
  }

  Future<void> bildirimOlustur({
    required String kullaniciId,
    required BildirimTipi tip,
    required String baslik,
    required String icerik,
    String? ilgiId,
    String? hedefTur,
  }) async {
    await _firestore.collection('bildirimler').add(
      BildirimModel(
        id: '',
        kullaniciId: kullaniciId,
        tip: tip,
        baslik: baslik,
        icerik: icerik,
        ilgiId: ilgiId,
        hedefTur: hedefTur,
      ).toMap(),
    );
  }

  Future<void> bildirimOkunduYap(String bildirimId) async {
    await _firestore.collection('bildirimler').doc(bildirimId).update({
      'okunduMu': true,
    });
  }

  Future<void> tumunuOkunduYap(String kullaniciId) async {
    final snapshot = await _firestore
        .collection('bildirimler')
        .where('kullaniciId', isEqualTo: kullaniciId)
        .get();

    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'okunduMu': true});
    }
    await batch.commit();
  }
}
