import 'package:cloud_firestore/cloud_firestore.dart';

enum IlanDurumu { aktif, tpiAlindi, tamamlandi, iptal }

class Ilan {
  final String id;
  final String yukSahibiId;
  final String cikisSehir;
  final String varisSehir;
  final double yukAgirligi; // ton
  final double ucret; // TL
  final DateTime teslimTarihi;
  final String? aciklama;
  final IlanDurumu durum;
  final String? tasiyiciId;
  final DateTime olusturmaTarihi;
  final String? gpiAracTipi;
  final double? gpMinTonaj;
  final bool frigorifik;

  Ilan({
    required this.id,
    required this.yukSahibiId,
    required this.cikisSehir,
    required this.varisSehir,
    required this.yukAgirligi,
    required this.ucret,
    required this.teslimTarihi,
    this.aciklama,
    this.durum = IlanDurumu.aktif,
    this.tasiyiciId,
    DateTime? olusturmaTarihi,
    this.gpiAracTipi,
    this.gpMinTonaj,
    this.frigorifik = false,
  }) : olusturmaTarihi = olusturmaTarihi ?? DateTime.now();

  static DateTime _tarihOku(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.parse(value);
    return DateTime.now();
  }

  factory Ilan.fromMap(Map<String, dynamic> map, String id) {
    return Ilan(
      id: id,
      yukSahibiId: map['yukSahibiId'] ?? '',
      cikisSehir: (map['cikisSehir'] ?? '').toString().trim(),
      varisSehir: (map['varisSehir'] ?? '').toString().trim(),
      yukAgirligi: (map['yukAgirligi'] ?? 0).toDouble(),
      ucret: (map['ucret'] ?? 0).toDouble(),
      teslimTarihi: _tarihOku(map['teslimTarihi']),
      aciklama: map['aciklama']?.toString(),
      durum: IlanDurumu.values.firstWhere(
        (e) => e.name == map['durum']?.toString(),
        orElse: () => IlanDurumu.aktif,
      ),
      tasiyiciId: map['tasiyiciId']?.toString(),
      olusturmaTarihi: _tarihOku(map['olusturmaTarihi']),
      gpiAracTipi: map['gpiAracTipi']?.toString(),
      gpMinTonaj: (map['gpMinTonaj'] as num?)?.toDouble(),
      frigorifik: map['frigorifik'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'yukSahibiId': yukSahibiId,
      'cikisSehir': cikisSehir,
      'varisSehir': varisSehir,
      'yukAgirligi': yukAgirligi,
      'ucret': ucret,
      'teslimTarihi': teslimTarihi.toIso8601String(),
      'aciklama': aciklama,
      'durum': durum.name,
      'tasiyiciId': tasiyiciId,
      'olusturmaTarihi': olusturmaTarihi.toIso8601String(),
      'gpiAracTipi': gpiAracTipi,
      'gpMinTonaj': gpMinTonaj,
      'frigorifik': frigorifik,
    };
  }

  /// Taşıyıcının araç özellikleri bu ilana uygun mu?
  bool aracUygunMu({String? aracTipi, double? aracTonaj, bool frigorifik = false}) {
    if (gpiAracTipi != null && aracTipi != null && gpiAracTipi != aracTipi) {
      return false;
    }
    if (gpMinTonaj != null && aracTonaj != null && aracTonaj < gpMinTonaj!) {
      return false;
    }
    if (this.frigorifik && !frigorifik) {
      return false;
    }
    return true;
  }
}
