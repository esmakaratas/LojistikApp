import 'package:cloud_firestore/cloud_firestore.dart';

enum BildirimTipi { yeniMesaj, sistem }

class BildirimModel {
  final String id;
  final String kullaniciId;
  final BildirimTipi tip;
  final String baslik;
  final String icerik;
  final String? ilgiId;
  final String? hedefTur;
  final bool okunduMu;
  final DateTime olusturmaTarihi;

  BildirimModel({
    required this.id,
    required this.kullaniciId,
    required this.tip,
    required this.baslik,
    required this.icerik,
    this.ilgiId,
    this.hedefTur,
    this.okunduMu = false,
    DateTime? olusturmaTarihi,
  }) : olusturmaTarihi = olusturmaTarihi ?? DateTime.now();

  static DateTime _tarihOku(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.parse(value);
    return DateTime.now();
  }

  factory BildirimModel.fromMap(Map<String, dynamic> map, String id) {
    return BildirimModel(
      id: id,
      kullaniciId: (map['kullaniciId'] ?? '').toString(),
      tip: BildirimTipi.values.firstWhere(
        (e) => e.name == map['tip']?.toString(),
        orElse: () => BildirimTipi.sistem,
      ),
      baslik: (map['baslik'] ?? '').toString(),
      icerik: (map['icerik'] ?? '').toString(),
      ilgiId: map['ilgiId']?.toString(),
      hedefTur: map['hedefTur']?.toString(),
      okunduMu: map['okunduMu'] == true,
      olusturmaTarihi: _tarihOku(map['olusturmaTarihi']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'kullaniciId': kullaniciId,
      'tip': tip.name,
      'baslik': baslik,
      'icerik': icerik,
      'ilgiId': ilgiId,
      'hedefTur': hedefTur,
      'okunduMu': okunduMu,
      'olusturmaTarihi': olusturmaTarihi.toIso8601String(),
    };
  }
}
