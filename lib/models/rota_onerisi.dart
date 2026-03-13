import 'ilan.dart';

enum RotaAdimTipi { baslangic, yukleme, teslimat }

enum RotaStratejisi {
  enKarli,
  enYakinKomsu,
  cokDurakli,
  donusOptimize,
}

class RotaAdimi {
  final String sehir;
  final RotaAdimTipi tip;
  final Ilan? ilan;
  final double mesafeOncekiKm;
  final double maliyetOncekiAdim;
  final int sureOncekiDakika;
  /// Bu adıma ulaşıldığındaki kümülatif süre (dakika)
  final int kumulatifSureDakika;
  /// Teslim tarihi kısıtını karşılayıp karşılamadığı
  final bool zamanindaMi;

  const RotaAdimi({
    required this.sehir,
    required this.tip,
    this.ilan,
    this.mesafeOncekiKm = 0,
    this.maliyetOncekiAdim = 0,
    this.sureOncekiDakika = 0,
    this.kumulatifSureDakika = 0,
    this.zamanindaMi = true,
  });

  String get tipEtiketi => switch (tip) {
    RotaAdimTipi.baslangic => 'Başlangıç',
    RotaAdimTipi.yukleme => 'Yükleme',
    RotaAdimTipi.teslimat => 'Teslimat',
  };
}

class RotaOnerisi {
  final List<RotaAdimi> adimlar;
  final List<Ilan> dahilIlanlar;
  final double toplamMesafeKm;
  final double toplamMaliyet;
  final double toplamGelir;
  final double toplamKar;
  final double karOrani;
  final int toplamSureDakika;
  final double kullanilanTonaj;
  final RotaStratejisi strateji;
  /// Tüm teslimatlar zamanında mı?
  final bool tumTeslimlerZamaninda;
  /// Rotadaki en son teslim tarihi olan ilanın teslim tarihi
  final DateTime? enSonTeslimTarihi;
  /// Rotanın tahmini tamamlanma zamanı
  final DateTime? tahminiTamamlanma;
  /// Dönüş mesafesi (varış → başlangıç)
  final double? donusMesafeKm;

  const RotaOnerisi({
    required this.adimlar,
    required this.dahilIlanlar,
    required this.toplamMesafeKm,
    required this.toplamMaliyet,
    required this.toplamGelir,
    required this.toplamKar,
    required this.karOrani,
    required this.toplamSureDakika,
    required this.kullanilanTonaj,
    required this.strateji,
    this.tumTeslimlerZamaninda = true,
    this.enSonTeslimTarihi,
    this.tahminiTamamlanma,
    this.donusMesafeKm,
  });

  int get ilanSayisi => dahilIlanlar.length;

  String get stratejiAdi => switch (strateji) {
    RotaStratejisi.enKarli => 'En Kârlı Rota',
    RotaStratejisi.enYakinKomsu => 'En Yakın Rota',
    RotaStratejisi.cokDurakli => 'Çok Duraklı Rota',
    RotaStratejisi.donusOptimize => 'Dönüş Optimize',
  };

  String get formattedMesafe => '${toplamMesafeKm.toStringAsFixed(0)} km';
  String get formattedSure {
    final saat = toplamSureDakika ~/ 60;
    final dakika = toplamSureDakika % 60;
    if (saat == 0) return '$dakika dk';
    if (dakika == 0) return '$saat sa';
    return '$saat sa $dakika dk';
  }

  String get formattedKar => '${toplamKar.toStringAsFixed(0)} ₺';
  String get formattedGelir => '${toplamGelir.toStringAsFixed(0)} ₺';
  String get formattedMaliyet => '${toplamMaliyet.toStringAsFixed(0)} ₺';
}
