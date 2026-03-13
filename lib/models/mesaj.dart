import 'package:cloud_firestore/cloud_firestore.dart';

class MesajKonusu {
  final String id;
  final String ilanId;
  final String yukSahibiId;
  final String tasiyiciId;
  final List<String> katilimciIds;
  final String sonMesaj;
  final String sonMesajGonderenId;
  final DateTime sonMesajTarihi;
  final DateTime olusturmaTarihi;
  final String? cikisSehir;
  final String? varisSehir;
  final String? tasiyiciAd;
  final String? yukSahibiAd;

  MesajKonusu({
    required this.id,
    required this.ilanId,
    required this.yukSahibiId,
    required this.tasiyiciId,
    required this.katilimciIds,
    required this.sonMesaj,
    required this.sonMesajGonderenId,
    required this.sonMesajTarihi,
    DateTime? olusturmaTarihi,
    this.cikisSehir,
    this.varisSehir,
    this.tasiyiciAd,
    this.yukSahibiAd,
  }) : olusturmaTarihi = olusturmaTarihi ?? DateTime.now();

  static DateTime _tarihOku(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.parse(value);
    return DateTime.now();
  }

  factory MesajKonusu.fromMap(Map<String, dynamic> map, String id) {
    return MesajKonusu(
      id: id,
      ilanId: (map['ilanId'] ?? '').toString(),
      yukSahibiId: (map['yukSahibiId'] ?? '').toString(),
      tasiyiciId: (map['tasiyiciId'] ?? '').toString(),
      katilimciIds: ((map['katilimciIds'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      sonMesaj: (map['sonMesaj'] ?? '').toString(),
      sonMesajGonderenId: (map['sonMesajGonderenId'] ?? '').toString(),
      sonMesajTarihi: _tarihOku(map['sonMesajTarihi']),
      olusturmaTarihi: _tarihOku(map['olusturmaTarihi']),
      cikisSehir: map['cikisSehir']?.toString(),
      varisSehir: map['varisSehir']?.toString(),
      tasiyiciAd: map['tasiyiciAd']?.toString(),
      yukSahibiAd: map['yukSahibiAd']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ilanId': ilanId,
      'yukSahibiId': yukSahibiId,
      'tasiyiciId': tasiyiciId,
      'katilimciIds': katilimciIds,
      'sonMesaj': sonMesaj,
      'sonMesajGonderenId': sonMesajGonderenId,
      'sonMesajTarihi': sonMesajTarihi.toIso8601String(),
      'olusturmaTarihi': olusturmaTarihi.toIso8601String(),
      'cikisSehir': cikisSehir,
      'varisSehir': varisSehir,
      'tasiyiciAd': tasiyiciAd,
      'yukSahibiAd': yukSahibiAd,
    };
  }
}

class Mesaj {
  final String id;
  final String gonderenId;
  final String metin;
  final DateTime olusturmaTarihi;
  final bool okunduMu;

  Mesaj({
    required this.id,
    required this.gonderenId,
    required this.metin,
    DateTime? olusturmaTarihi,
    this.okunduMu = false,
  }) : olusturmaTarihi = olusturmaTarihi ?? DateTime.now();

  static DateTime _tarihOku(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.parse(value);
    return DateTime.now();
  }

  factory Mesaj.fromMap(Map<String, dynamic> map, String id) {
    return Mesaj(
      id: id,
      gonderenId: (map['gonderenId'] ?? '').toString(),
      metin: (map['metin'] ?? '').toString(),
      olusturmaTarihi: _tarihOku(map['olusturmaTarihi']),
      okunduMu: map['okunduMu'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'gonderenId': gonderenId,
      'metin': metin,
      'olusturmaTarihi': olusturmaTarihi.toIso8601String(),
      'okunduMu': okunduMu,
    };
  }
}
