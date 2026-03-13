enum MesafeKaynagi { osrm, onbellek, tahmini }

class MesafeBilgisi {
  final String cikisSehir;
  final String varisSehir;
  final double mesafeKm;
  final double tahminiBenzinMaliyeti;
  final double tahminiOtoyolMaliyeti;
  final double toplamTahminiMaliyet;
  final int tahminiSureDakika;
  final MesafeKaynagi kaynak;

  const MesafeBilgisi({
    required this.cikisSehir,
    required this.varisSehir,
    required this.mesafeKm,
    required this.tahminiBenzinMaliyeti,
    required this.tahminiOtoyolMaliyeti,
    required this.toplamTahminiMaliyet,
    required this.tahminiSureDakika,
    required this.kaynak,
  });

  factory MesafeBilgisi.fromMap(Map<String, dynamic> map) {
    return MesafeBilgisi(
      cikisSehir: map['cikisSehir'] ?? '',
      varisSehir: map['varisSehir'] ?? '',
      mesafeKm: (map['mesafeKm'] ?? 0).toDouble(),
      tahminiBenzinMaliyeti: (map['tahminiBenzinMaliyeti'] ?? 0).toDouble(),
      tahminiOtoyolMaliyeti: (map['tahminiOtoyolMaliyeti'] ?? 0).toDouble(),
      toplamTahminiMaliyet: (map['toplamTahminiMaliyet'] ?? 0).toDouble(),
      tahminiSureDakika: (map['tahminiSureDakika'] ?? 0).toInt(),
      kaynak: MesafeKaynagi.values.firstWhere(
        (e) => e.name == map['kaynak'],
        orElse: () => MesafeKaynagi.tahmini,
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'cikisSehir': cikisSehir,
      'varisSehir': varisSehir,
      'mesafeKm': mesafeKm,
      'tahminiBenzinMaliyeti': tahminiBenzinMaliyeti,
      'tahminiOtoyolMaliyeti': tahminiOtoyolMaliyeti,
      'toplamTahminiMaliyet': toplamTahminiMaliyet,
      'tahminiSureDakika': tahminiSureDakika,
      'kaynak': kaynak.name,
    };
  }

  String get formattedMesafe => '${mesafeKm.toStringAsFixed(0)} km';
  String get formattedSure {
    final saat = tahminiSureDakika ~/ 60;
    final dakika = tahminiSureDakika % 60;
    if (saat == 0) return '$dakika dk';
    if (dakika == 0) return '$saat sa';
    return '$saat sa $dakika dk';
  }

  String get formattedMaliyet => '${toplamTahminiMaliyet.toStringAsFixed(0)} ₺';
}
