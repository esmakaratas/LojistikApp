import 'package:cloud_firestore/cloud_firestore.dart';

enum KullaniciTipi { yukSahibi, tasiyici }

class Kullanici {
  final String id;
  final String ad;
  final String email;
  final String telefon;
  final KullaniciTipi tip;
  final String? mevcutSehir;
  final String? aracTipi;
  final double? aracTonaj;
  final bool frigorifik;
  final DateTime olusturmaTarihi;

  Kullanici({
    required this.id,
    required this.ad,
    required this.email,
    required this.telefon,
    required this.tip,
    this.mevcutSehir,
    this.aracTipi,
    this.aracTonaj,
    this.frigorifik = false,
    DateTime? olusturmaTarihi,
  }) : olusturmaTarihi = olusturmaTarihi ?? DateTime.now();

  static DateTime _tarihOku(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.parse(value);
    return DateTime.now();
  }

  factory Kullanici.fromMap(Map<String, dynamic> map, String id) {
    return Kullanici(
      id: id,
      ad: map['ad'] ?? '',
      email: map['email'] ?? '',
      telefon: map['telefon'] ?? '',
      tip: map['tip'] == 'yukSahibi'
          ? KullaniciTipi.yukSahibi
          : KullaniciTipi.tasiyici,
      mevcutSehir: map['mevcutSehir']?.toString(),
      aracTipi: map['aracTipi']?.toString(),
      aracTonaj: (map['aracTonaj'] as num?)?.toDouble(),
      frigorifik: map['frigorifik'] == true,
      olusturmaTarihi: _tarihOku(map['olusturmaTarihi']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ad': ad,
      'email': email,
      'telefon': telefon,
      'tip': tip == KullaniciTipi.yukSahibi ? 'yukSahibi' : 'tasiyici',
      'mevcutSehir': mevcutSehir,
      'aracTipi': aracTipi,
      'aracTonaj': aracTonaj,
      'frigorifik': frigorifik,
      'olusturmaTarihi': olusturmaTarihi.toIso8601String(),
    };
  }

  Kullanici copyWith({
    String? ad,
    String? email,
    String? telefon,
    KullaniciTipi? tip,
    String? mevcutSehir,
    String? aracTipi,
    double? aracTonaj,
    bool? frigorifik,
  }) {
    return Kullanici(
      id: id,
      ad: ad ?? this.ad,
      email: email ?? this.email,
      telefon: telefon ?? this.telefon,
      tip: tip ?? this.tip,
      mevcutSehir: mevcutSehir ?? this.mevcutSehir,
      aracTipi: aracTipi ?? this.aracTipi,
      aracTonaj: aracTonaj ?? this.aracTonaj,
      frigorifik: frigorifik ?? this.frigorifik,
      olusturmaTarihi: olusturmaTarihi,
    );
  }
}
