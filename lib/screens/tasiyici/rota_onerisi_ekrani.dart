import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/tema.dart';
import '../../models/rota_onerisi.dart';
import '../../services/auth_service.dart';
import '../../services/rota_optimizasyon_service.dart';
import '../../widgets/rota_harita_widget.dart';

class RotaOnerisiEkrani extends StatefulWidget {
  const RotaOnerisiEkrani({super.key});

  @override
  State<RotaOnerisiEkrani> createState() => _RotaOnerisiEkraniState();
}

class _RotaOnerisiEkraniState extends State<RotaOnerisiEkrani> {
  bool _ilkHesaplamaYapildi = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ilkHesaplamaYapildi) {
      _ilkHesaplamaYapildi = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _hesapla());
    }
  }

  Future<void> _hesapla() async {
    final auth = context.read<AuthService>();
    final vrp = context.read<RotaOptimizasyonService>();
    final kullanici = auth.kullanici;

    if (kullanici == null ||
        kullanici.mevcutSehir == null ||
        kullanici.aracTonaj == null) {
      return;
    }

    await vrp.rotalariHesapla(
      baslangicSehir: kullanici.mevcutSehir!,
      aracTonaj: kullanici.aracTonaj!,
      aracTipi: kullanici.aracTipi,
      frigorifik: kullanici.frigorifik,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vrp = context.watch<RotaOptimizasyonService>();
    final kullanici = context.read<AuthService>().kullanici;
    return _buildBody(vrp, kullanici);
  }

  Widget _buildBody(RotaOptimizasyonService vrp, kullanici) {
    if (kullanici?.mevcutSehir == null || kullanici?.aracTonaj == null) {
      return _BilgiMesaji(
        ikon: Icons.warning_amber_rounded,
        renk: AppTema.accent,
        baslik: 'Bilgiler Eksik',
        mesaj: 'Rota önerisi alabilmek için profilinizde şehir ve araç bilgilerinizi tamamlayın.',
      );
    }

    if (vrp.yukleniyor) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text(
              'Rotalar optimize ediliyor...',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppTema.textSecondary,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Bu işlem birkaç saniye sürebilir',
              style: TextStyle(fontSize: 13, color: AppTema.textSecondary),
            ),
          ],
        ),
      );
    }

    if (vrp.hata != null) {
      return _BilgiMesaji(
        ikon: Icons.search_off_rounded,
        renk: AppTema.textSecondary,
        baslik: 'Rota Bulunamadı',
        mesaj: vrp.hata!,
      );
    }

    if (vrp.oneriler.isEmpty) {
      return _BilgiMesaji(
        ikon: Icons.route,
        renk: AppTema.textSecondary,
        baslik: 'Uygun Rota Yok',
        mesaj: 'Şu an konumunuza ve aracınıza uygun kârlı bir rota kombinasyonu bulunamadı.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: vrp.oneriler.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.my_location, size: 18, color: AppTema.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Başlangıç: ${kullanici.mevcutSehir}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppTema.primary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTema.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${vrp.oneriler.length} rota bulundu',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTema.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: vrp.yukleniyor ? null : _hesapla,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTema.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.refresh, size: 18, color: AppTema.primary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        final rota = vrp.oneriler[index - 1];
        return _RotaKarti(
          rota: rota,
          siraNo: index,
          enIyi: index == 1,
        );
      },
    );
  }
}

class _BilgiMesaji extends StatelessWidget {
  final IconData ikon;
  final Color renk;
  final String baslik;
  final String mesaj;

  const _BilgiMesaji({
    required this.ikon,
    required this.renk,
    required this.baslik,
    required this.mesaj,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(ikon, size: 64, color: renk.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            Text(
              baslik,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: renk,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              mesaj,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppTema.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RotaKarti extends StatelessWidget {
  final RotaOnerisi rota;
  final int siraNo;
  final bool enIyi;

  const _RotaKarti({
    required this.rota,
    required this.siraNo,
    this.enIyi = false,
  });

  String get _stratejiAdi => rota.stratejiAdi;

  @override
  Widget build(BuildContext context) {
    final karliMi = rota.toplamKar >= 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _detayGoster(context),
        child: Column(
          children: [
            // Başlık bandı
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: enIyi
                    ? AppTema.primary.withValues(alpha: 0.08)
                    : AppTema.background,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  if (enIyi)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: AppTema.accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star, size: 12, color: Colors.white),
                          SizedBox(width: 3),
                          Text(
                            'ÖNERİLEN',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    _stratejiAdi,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${rota.ilanSayisi} yük',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTema.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Rota zinciri
                  _RotaZinciri(adimlar: rota.adimlar),
                  const SizedBox(height: 12),

                  // Mini harita
                  RotaHaritaWidget(
                    adimlar: rota.adimlar,
                    height: 150,
                  ),
                  const SizedBox(height: 12),

                  // İstatistikler
                  Row(
                    children: [
                      _MiniStat(
                        ikon: Icons.route,
                        deger: rota.formattedMesafe,
                        etiket: 'Mesafe',
                      ),
                      _MiniStat(
                        ikon: Icons.schedule,
                        deger: rota.formattedSure,
                        etiket: 'Süre',
                      ),
                      _MiniStat(
                        ikon: Icons.scale,
                        deger: '${rota.kullanilanTonaj.toStringAsFixed(1)} t',
                        etiket: 'Yük',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Kâr göstergesi
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: karliMi
                          ? AppTema.success.withValues(alpha: 0.08)
                          : AppTema.danger.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              karliMi ? Icons.trending_up : Icons.trending_down,
                              size: 20,
                              color: karliMi ? AppTema.success : AppTema.danger,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Net Kâr',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: karliMi ? AppTema.success : AppTema.danger,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Text(
                              rota.formattedKar,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: karliMi ? AppTema.success : AppTema.danger,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: karliMi ? AppTema.success : AppTema.danger,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '%${rota.karOrani.toStringAsFixed(1)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Zaman durumu + dönüş bilgisi
                  Row(
                    children: [
                      Icon(
                        rota.tumTeslimlerZamaninda
                            ? Icons.check_circle_outline
                            : Icons.warning_amber_rounded,
                        size: 14,
                        color: rota.tumTeslimlerZamaninda
                            ? AppTema.success
                            : AppTema.accent,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        rota.tumTeslimlerZamaninda
                            ? 'Tüm teslimler zamanında'
                            : 'Bazı teslimler gecikebilir',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: rota.tumTeslimlerZamaninda
                              ? AppTema.success
                              : AppTema.accent,
                        ),
                      ),
                      if (rota.donusMesafeKm != null) ...[
                        const Spacer(),
                        Icon(Icons.u_turn_left, size: 12, color: AppTema.textSecondary),
                        const SizedBox(width: 3),
                        Text(
                          'Dönüş: ${rota.donusMesafeKm!.toStringAsFixed(0)} km',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTema.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _detayGoster(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (ctx, scrollController) => _RotaDetay(
          rota: rota,
          scrollController: scrollController,
        ),
      ),
    );
  }
}

class _RotaZinciri extends StatelessWidget {
  final List<RotaAdimi> adimlar;

  const _RotaZinciri({required this.adimlar});

  @override
  Widget build(BuildContext context) {
    // Sadece benzersiz şehirleri göster (ardışık tekrarları atla)
    final gosterilecek = <RotaAdimi>[];
    for (final adim in adimlar) {
      if (gosterilecek.isEmpty || gosterilecek.last.sehir != adim.sehir) {
        gosterilecek.add(adim);
      }
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < gosterilecek.length; i++) ...[
            _SehirChip(adim: gosterilecek[i]),
            if (i < gosterilecek.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.arrow_forward, size: 14, color: AppTema.textSecondary),
              ),
          ],
        ],
      ),
    );
  }
}

class _SehirChip extends StatelessWidget {
  final RotaAdimi adim;

  const _SehirChip({required this.adim});

  @override
  Widget build(BuildContext context) {
    final (renk, ikon) = switch (adim.tip) {
      RotaAdimTipi.baslangic => (AppTema.primary, Icons.my_location),
      RotaAdimTipi.yukleme => (AppTema.accent, Icons.inventory_2),
      RotaAdimTipi.teslimat => (AppTema.success, Icons.where_to_vote),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: renk.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 12, color: renk),
          const SizedBox(width: 4),
          Text(
            adim.sehir,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: renk,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData ikon;
  final String deger;
  final String etiket;

  const _MiniStat({
    required this.ikon,
    required this.deger,
    required this.etiket,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(ikon, size: 18, color: AppTema.textSecondary),
          const SizedBox(height: 4),
          Text(
            deger,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTema.textPrimary,
            ),
          ),
          Text(
            etiket,
            style: const TextStyle(fontSize: 11, color: AppTema.textSecondary),
          ),
        ],
      ),
    );
  }
}

// ─── Rota Detay Bottom Sheet ──────────────────────────────

class _RotaDetay extends StatelessWidget {
  final RotaOnerisi rota;
  final ScrollController scrollController;

  const _RotaDetay({
    required this.rota,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTema.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'Rota Detayı',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '${rota.ilanSayisi} yük • ${rota.formattedMesafe} • ${rota.formattedSure}',
            style: const TextStyle(color: AppTema.textSecondary),
          ),
          const SizedBox(height: 24),

          // Özet kartlar
          Row(
            children: [
              _OzetKart(
                baslik: 'Gelir',
                deger: rota.formattedGelir,
                renk: AppTema.primary,
                ikon: Icons.payments,
              ),
              const SizedBox(width: 10),
              _OzetKart(
                baslik: 'Maliyet',
                deger: rota.formattedMaliyet,
                renk: AppTema.accent,
                ikon: Icons.receipt_long,
              ),
              const SizedBox(width: 10),
              _OzetKart(
                baslik: 'Kâr',
                deger: rota.formattedKar,
                renk: rota.toplamKar >= 0 ? AppTema.success : AppTema.danger,
                ikon: rota.toplamKar >= 0 ? Icons.trending_up : Icons.trending_down,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Zaman ve kısıt bilgileri
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: rota.tumTeslimlerZamaninda
                  ? AppTema.success.withValues(alpha: 0.06)
                  : AppTema.accent.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: rota.tumTeslimlerZamaninda
                    ? AppTema.success.withValues(alpha: 0.2)
                    : AppTema.accent.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      rota.tumTeslimlerZamaninda
                          ? Icons.check_circle
                          : Icons.warning_amber_rounded,
                      size: 18,
                      color: rota.tumTeslimlerZamaninda
                          ? AppTema.success
                          : AppTema.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        rota.tumTeslimlerZamaninda
                            ? 'Tüm teslimler zamanında yapılabilir'
                            : 'Bazı teslimler gecikebilir — tarihleri kontrol edin',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: rota.tumTeslimlerZamaninda
                              ? AppTema.success
                              : AppTema.accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (rota.tahminiTamamlanma != null) ...[
                      const Icon(Icons.schedule, size: 14, color: AppTema.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'Tahmini bitiş: ${rota.tahminiTamamlanma!.day}.${rota.tahminiTamamlanma!.month} '
                        '${rota.tahminiTamamlanma!.hour.toString().padLeft(2, '0')}:'
                        '${rota.tahminiTamamlanma!.minute.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontSize: 11, color: AppTema.textSecondary),
                      ),
                    ],
                    if (rota.donusMesafeKm != null) ...[
                      const Spacer(),
                      const Icon(Icons.u_turn_left, size: 14, color: AppTema.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'Dönüş: ${rota.donusMesafeKm!.toStringAsFixed(0)} km',
                        style: const TextStyle(fontSize: 11, color: AppTema.textSecondary),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Büyük interaktif harita
          const Text(
            'Rota Haritası',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          RotaHaritaWidget(
            adimlar: rota.adimlar,
            height: 250,
            interaktif: true,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _HaritaLejant(renk: AppTema.primary, etiket: 'Başlangıç'),
              const SizedBox(width: 16),
              _HaritaLejant(renk: AppTema.accent, etiket: 'Yükleme'),
              const SizedBox(width: 16),
              _HaritaLejant(renk: AppTema.success, etiket: 'Teslimat'),
            ],
          ),
          const SizedBox(height: 24),

          // Adım adım rota
          const Text(
            'Rota Adımları',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),

          ...List.generate(rota.adimlar.length, (i) {
            final adim = rota.adimlar[i];
            final sonAdim = i == rota.adimlar.length - 1;
            return _RotaAdimSatiri(adim: adim, sonAdim: sonAdim);
          }),

          const SizedBox(height: 24),

          // Dahil olan ilanlar
          const Text(
            'Dahil Yükler',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),

          ...rota.dahilIlanlar.map((ilan) => _DahilIlanKarti(ilan: ilan)),

          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _OzetKart extends StatelessWidget {
  final String baslik;
  final String deger;
  final Color renk;
  final IconData ikon;

  const _OzetKart({
    required this.baslik,
    required this.deger,
    required this.renk,
    required this.ikon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: renk.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: renk.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(ikon, size: 20, color: renk),
            const SizedBox(height: 6),
            Text(
              deger,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: renk,
              ),
            ),
            Text(
              baslik,
              style: const TextStyle(fontSize: 11, color: AppTema.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _RotaAdimSatiri extends StatelessWidget {
  final RotaAdimi adim;
  final bool sonAdim;

  const _RotaAdimSatiri({required this.adim, required this.sonAdim});

  @override
  Widget build(BuildContext context) {
    final (renk, ikon) = switch (adim.tip) {
      RotaAdimTipi.baslangic => (AppTema.primary, Icons.my_location),
      RotaAdimTipi.yukleme => (AppTema.accent, Icons.inventory_2),
      RotaAdimTipi.teslimat => (AppTema.success, Icons.where_to_vote),
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline çizgisi
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: renk.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(ikon, size: 14, color: renk),
                ),
                if (!sonAdim)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: AppTema.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // İçerik
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: sonAdim ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        adim.sehir,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: renk.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          adim.tipEtiketi,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: renk,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (adim.mesafeOncekiKm > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${adim.mesafeOncekiKm.toStringAsFixed(0)} km • '
                      '${adim.maliyetOncekiAdim.toStringAsFixed(0)} ₺ yol maliyeti',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTema.textSecondary,
                      ),
                    ),
                  ],
                  if (adim.ilan != null && adim.tip == RotaAdimTipi.yukleme) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${adim.ilan!.yukAgirligi.toStringAsFixed(1)} ton yük • '
                      '${adim.ilan!.ucret.toStringAsFixed(0)} ₺',
                      style: TextStyle(
                        fontSize: 12,
                        color: renk,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (adim.tip == RotaAdimTipi.teslimat) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          adim.zamanindaMi
                              ? Icons.check_circle_outline
                              : Icons.warning_amber_rounded,
                          size: 12,
                          color: adim.zamanindaMi
                              ? AppTema.success
                              : AppTema.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          adim.zamanindaMi ? 'Zamanında' : 'Gecikebilir',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: adim.zamanindaMi
                                ? AppTema.success
                                : AppTema.accent,
                          ),
                        ),
                        if (adim.kumulatifSureDakika > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '(${_formatSure(adim.kumulatifSureDakika)} yolda)',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTema.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatSure(int dakika) {
    final saat = dakika ~/ 60;
    final dk = dakika % 60;
    if (saat == 0) return '$dk dk';
    if (dk == 0) return '$saat sa';
    return '$saat sa $dk dk';
  }
}

class _DahilIlanKarti extends StatelessWidget {
  final dynamic ilan;

  const _DahilIlanKarti({required this.ilan});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTema.border),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.circle, size: 8, color: AppTema.success),
                  const SizedBox(width: 6),
                  Text(
                    ilan.cikisSehir,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Icons.arrow_forward, size: 12, color: AppTema.textSecondary),
                  ),
                  const Icon(Icons.location_on, size: 12, color: AppTema.danger),
                  const SizedBox(width: 2),
                  Text(
                    ilan.varisSehir,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${ilan.yukAgirligi.toStringAsFixed(1)} ton',
                style: const TextStyle(fontSize: 12, color: AppTema.textSecondary),
              ),
            ],
          ),
          const Spacer(),
          Text(
            '${ilan.ucret.toStringAsFixed(0)} ₺',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppTema.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HaritaLejant extends StatelessWidget {
  final Color renk;
  final String etiket;

  const _HaritaLejant({required this.renk, required this.etiket});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: renk,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          etiket,
          style: const TextStyle(fontSize: 11, color: AppTema.textSecondary),
        ),
      ],
    );
  }
}
