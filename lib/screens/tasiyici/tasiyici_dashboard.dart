import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/sabitler.dart';
import '../../config/tema.dart';
import '../../models/bildirim.dart';
import '../../models/ilan.dart';
import '../../models/mesafe_bilgisi.dart';
import '../../services/auth_service.dart';
import '../../services/bildirim_service.dart';
import '../../services/ilan_service.dart';
import '../../services/konum_service.dart';
import '../../services/mesafe_matrisi_service.dart';
import '../../widgets/bildirim_appbar_button.dart';
import '../../widgets/rota_harita_widget.dart';
import '../messages/mesajlasma_ekrani.dart';
import 'rota_onerisi_ekrani.dart';

class TasiyiciDashboard extends StatefulWidget {
  const TasiyiciDashboard({super.key});

  @override
  State<TasiyiciDashboard> createState() => _TasiyiciDashboardState();
}

class _TasiyiciDashboardState extends State<TasiyiciDashboard> {
  int _secilenIndex = 0;
  String _siralamaTipi = 'ucret';
  String? _gosterilenSehir;
  bool _ilkYuklemeYapildi = false;
  bool _islemDevamEdiyor = false;
  bool _sadaceUygunIlanlar = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ilkYukleme();
    });
  }

  Future<void> _ilkYukleme() async {
    if (_ilkYuklemeYapildi || !mounted) return;
    _ilkYuklemeYapildi = true;
    await _konumTespitEtVeYukle();
  }

  Future<void> _konumTespitEtVeYukle() async {
    if (!mounted || _islemDevamEdiyor) return;
    _islemDevamEdiyor = true;

    try {
      final konumService = context.read<KonumService>();
      final authService = context.read<AuthService>();

      await konumService.konumTespit();
      if (!mounted) return;

      if (konumService.tespiEdilmisSehir != null) {
        _gosterilenSehir = konumService.tespiEdilmisSehir;
        await authService.sehirGuncelle(konumService.tespiEdilmisSehir!);
      } else if (authService.kullanici?.mevcutSehir != null) {
        _gosterilenSehir = authService.kullanici!.mevcutSehir;
      }
      if (!mounted) return;
      setState(() {});
      await _ilanlariYukle();
    } finally {
      _islemDevamEdiyor = false;
    }
  }

  Future<void> _ilanlariYukle({String? sehirFiltre}) async {
    if (!mounted) return;
    final auth = context.read<AuthService>();
    final ilanService = context.read<IlanService>();
    final kullanici = auth.kullanici;
    final sehir = sehirFiltre ?? _gosterilenSehir ?? kullanici?.mevcutSehir;
    final aracBilgisiVar = kullanici?.aracTipi != null;
    debugPrint('[Taşıyıcı] _ilanlariYukle — şehir: "$sehir", uygunFiltre: $_sadaceUygunIlanlar, aracVar: $aracBilgisiVar');
    await ilanService.ilanlariGetir(
      sehirFiltre: sehir,
      aracTipiFiltre: kullanici?.aracTipi,
      aracTonajFiltre: kullanici?.aracTonaj,
      frigorifFiltre: kullanici?.frigorifik,
      sadaceUygunlar: _sadaceUygunIlanlar && aracBilgisiVar,
    );
    if (!mounted) return;
    setState(() {});
  }

  List<Ilan> _siraliIlanlar(List<Ilan> ilanlar) {
    final liste = List<Ilan>.from(ilanlar);
    switch (_siralamaTipi) {
      case 'ucret':
        liste.sort((a, b) => b.ucret.compareTo(a.ucret));
        break;
      case 'tarih':
        liste.sort((a, b) => a.teslimTarihi.compareTo(b.teslimTarihi));
        break;
      case 'agirlik':
        liste.sort((a, b) => a.yukAgirligi.compareTo(b.yukAgirligi));
        break;
    }
    return liste;
  }

  Future<void> _sehirSecDialog(BuildContext context) async {
    final authService = context.read<AuthService>();
    final mevcutSehir = _gosterilenSehir ?? authService.kullanici?.mevcutSehir;

    final sonuc = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        String aramaMetni = '';
        return StatefulBuilder(
          builder: (innerContext, setDialogState) {
            final filtreliSehirler = Sabitler.sehirler
                .where(
                  (s) => s.toLowerCase().contains(aramaMetni.toLowerCase()),
                )
                .toList();
            return AlertDialog(
              title: const Text('Şehir Seçin'),
              content: SizedBox(
                width: double.maxFinite,
                height: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Şehir ara...',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (value) {
                        setDialogState(() => aramaMetni = value);
                      },
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: filtreliSehirler.length,
                        itemBuilder: (ctx, index) {
                          final sehir = filtreliSehirler[index];
                          final secili = sehir == mevcutSehir;
                          return ListTile(
                            dense: true,
                            title: Text(
                              sehir,
                              style: TextStyle(
                                fontWeight: secili
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: secili ? AppTema.primary : null,
                              ),
                            ),
                            trailing: secili
                                ? const Icon(
                                    Icons.check,
                                    color: AppTema.primary,
                                    size: 20,
                                  )
                                : null,
                            onTap: () {
                              Navigator.of(context, rootNavigator: true)
                                  .pop(sehir);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context, rootNavigator: true)
                      .pop(),
                  child: const Text('İptal'),
                ),
              ],
            );
          },
        );
      },
    );

    debugPrint('[Taşıyıcı] Dialog kapandı — sonuc: "$sonuc", mounted: $mounted');
    if (sonuc != null && sonuc.isNotEmpty && mounted) {
      debugPrint('[Taşıyıcı] Şehir seçildi: "$sonuc", ilanlar yükleniyor...');
      setState(() => _gosterilenSehir = sonuc);
      await authService.sehirGuncelle(sonuc);
      if (!mounted) return;
      await _ilanlariYukle(sehirFiltre: sonuc);
      debugPrint('[Taşıyıcı] _ilanlariYukle tamamlandı.');
    } else {
      debugPrint('[Taşıyıcı] Dialog iptal veya boş sonuç, ilan yükleme atlandı.');
    }
  }

  Future<void> _aracBilgileriDialog(BuildContext ctx) async {
    final authService = ctx.read<AuthService>();
    final kullanici = authService.kullanici;

    String? secilenTip = kullanici?.aracTipi;
    double? secilenTonaj = kullanici?.aracTonaj;
    bool frigorifik = kullanici?.frigorifik ?? false;

    debugPrint('[Araç] Dialog açılıyor — mevcut: tip=$secilenTip, tonaj=$secilenTonaj, frigo=$frigorifik');

    final onaylandi = await showDialog<bool>(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (innerContext, setDialogState) {
            return AlertDialog(
              title: const Text('Araç Bilgileri'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: secilenTip,
                      hint: const Text('Araç tipi seçin'),
                      decoration: const InputDecoration(
                        labelText: 'Araç Tipi',
                        prefixIcon: Icon(Icons.local_shipping_outlined),
                      ),
                      items: Sabitler.aracTipleri.map((tip) {
                        return DropdownMenuItem(value: tip, child: Text(tip));
                      }).toList(),
                      onChanged: (value) {
                        setDialogState(() => secilenTip = value);
                        debugPrint('[Araç] Tip seçildi: $value');
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<double>(
                      value: Sabitler.tonajSecenekleri.contains(secilenTonaj) ? secilenTonaj : null,
                      hint: const Text('Tonaj kapasitesi seçin'),
                      decoration: const InputDecoration(
                        labelText: 'Tonaj (ton)',
                        prefixIcon: Icon(Icons.scale_outlined),
                      ),
                      items: Sabitler.tonajSecenekleri.map((ton) {
                        return DropdownMenuItem(
                          value: ton,
                          child: Text('${ton.toStringAsFixed(0)} ton'),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setDialogState(() => secilenTonaj = value);
                        debugPrint('[Araç] Tonaj seçildi: $value');
                      },
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      title: const Text('Frigorifik'),
                      subtitle: const Text('Soğuk zincir desteği'),
                      value: frigorifik,
                      onChanged: (value) {
                        setDialogState(() => frigorifik = value);
                        debugPrint('[Araç] Frigorifik: $value');
                      },
                      activeColor: AppTema.primary,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(false),
                  child: const Text('İptal'),
                ),
                ElevatedButton(
                  onPressed: secilenTip != null && secilenTonaj != null
                      ? () {
                          debugPrint('[Araç] Kaydet tıklandı: tip=$secilenTip, tonaj=$secilenTonaj, frigo=$frigorifik');
                          Navigator.of(ctx, rootNavigator: true).pop(true);
                        }
                      : null,
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );

    debugPrint('[Araç] Dialog kapandı — onaylandi=$onaylandi, mounted=$mounted');
    if (onaylandi == true && secilenTip != null && secilenTonaj != null && mounted) {
      debugPrint('[Araç] Firestore güncelleniyor...');
      await authService.aracBilgileriGuncelle(
        aracTipi: secilenTip!,
        tonaj: secilenTonaj!,
        frigorifik: frigorifik,
      );
      if (!mounted) return;
      debugPrint('[Araç] Güncelleme tamamlandı, UI yenileniyor');
      setState(() {});
      await _ilanlariYukle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ilanService = context.watch<IlanService>();
    final konumService = context.read<KonumService>();
    final kullanici = context.read<AuthService>().kullanici;
    final gosterilecekSehir = _gosterilenSehir ?? kullanici?.mevcutSehir;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Taşıyıcı Paneli'),
        actions: [
          const BildirimAppBarButton(),
          IconButton(
            icon: const Icon(Icons.my_location),
            tooltip: 'Konumu Yenile',
            onPressed: () => _konumTespitEtVeYukle(),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthService>().cikisYap(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _secilenIndex,
        children: [
          // İlanlar Listesi
          RefreshIndicator(
            onRefresh: _konumTespitEtVeYukle,
            child: Column(
              children: [
                // Konum bilgisi kartı
                Container(
                  margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTema.primary.withValues(alpha: 0.08),
                        AppTema.primary.withValues(alpha: 0.03),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTema.primary.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (konumService.yukleniyor)
                        const Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Konumunuz tespit ediliyor...',
                              style: TextStyle(
                                color: AppTema.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        )
                      else ...[
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTema.primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.my_location,
                                size: 20,
                                color: AppTema.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Şu anki konumunuz',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTema.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  InkWell(
                                    onTap: () => _sehirSecDialog(context),
                                    child: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            gosterilecekSehir ??
                                                'Şehir seçin (dokunun)',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: (gosterilecekSehir == null)
                                                  ? AppTema.accent
                                                  : AppTema.primary,
                                              decoration:
                                                  gosterilecekSehir == null
                                                      ? TextDecoration.underline
                                                      : null,
                                            ),
                                          ),
                                        ),
                                        if (gosterilecekSehir == null) ...[
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.edit_location_alt,
                                            size: 18,
                                            color: AppTema.accent,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              icon: const Icon(
                                Icons.sort,
                                color: AppTema.textSecondary,
                              ),
                              onSelected: (value) =>
                                  setState(() => _siralamaTipi = value),
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'ucret',
                                  child: Text('Ücrete Göre'),
                                ),
                                const PopupMenuItem(
                                  value: 'tarih',
                                  child: Text('Tarihe Göre'),
                                ),
                                const PopupMenuItem(
                                  value: 'agirlik',
                                  child: Text('Ağırlığa Göre'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (konumService.hata != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            konumService.hata!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTema.danger,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextButton.icon(
                            onPressed: () => _sehirSecDialog(context),
                            icon: const Icon(Icons.edit_location_alt, size: 18),
                            label: const Text('Şehri manuel seç'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTema.primary,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                if (kullanici?.aracTipi != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Row(
                      children: [
                        Icon(Icons.filter_alt_outlined, size: 18, color: _sadaceUygunIlanlar ? AppTema.primary : AppTema.textSecondary),
                        const SizedBox(width: 6),
                        Text(
                          'Sadece uygun ilanlar',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: _sadaceUygunIlanlar ? AppTema.primary : AppTema.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        Switch(
                          value: _sadaceUygunIlanlar,
                          onChanged: (val) {
                            setState(() => _sadaceUygunIlanlar = val);
                            _ilanlariYukle();
                          },
                          activeColor: AppTema.primary,
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                  child: Row(
                    children: [
                      Text(
                        '${gosterilecekSehir ?? 'Tüm'} ilanları',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTema.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTema.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${ilanService.ilanlar.length}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTema.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ilanService.yukleniyor
                      ? const Center(child: CircularProgressIndicator())
                      : ilanService.ilanlar.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 64,
                                color: AppTema.textSecondary.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Şehrinizde aktif ilan bulunamadı',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppTema.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Aşağı çekerek yenileyin',
                                style: TextStyle(color: AppTema.textSecondary),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: _siraliIlanlar(ilanService.ilanlar).length,
                          itemBuilder: (context, index) {
                            final ilan = _siraliIlanlar(
                              ilanService.ilanlar,
                            )[index];
                            final uygun = kullanici?.aracTipi == null ||
                                ilan.aracUygunMu(
                                  aracTipi: kullanici?.aracTipi,
                                  aracTonaj: kullanici?.aracTonaj,
                                  frigorifik: kullanici?.frigorifik ?? false,
                                );
                            return _TasiyiciIlanKarti(ilan: ilan, uygun: uygun);
                          },
                        ),
                ),
              ],
            ),
          ),

          // Rota Önerileri
          const RotaOnerisiEkrani(),

          // Profil / Konum Güncelleme
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                Center(
                  child: CircleAvatar(
                    radius: 40,
                    backgroundColor: AppTema.primary.withValues(alpha: 0.1),
                    child: Text(
                      kullanici?.ad.isNotEmpty == true
                          ? kullanici!.ad[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppTema.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    kullanici?.ad ?? '',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    kullanici?.email ?? '',
                    style: const TextStyle(color: AppTema.textSecondary),
                  ),
                ),
                const SizedBox(height: 32),

                const Text(
                  'Mevcut Konum',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Şehrinizi güncelleyerek bulunduğunuz bölgedeki ilanları görüntüleyebilirsiniz.',
                  style: TextStyle(fontSize: 13, color: AppTema.textSecondary),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => _sehirSecDialog(context),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.location_on_outlined),
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    child: Text(
                      gosterilecekSehir ?? 'Şehir seçin',
                      style: TextStyle(
                        color: gosterilecekSehir != null
                            ? AppTema.textPrimary
                            : AppTema.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                const Text(
                  'Araç Bilgileri',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                if (kullanici?.aracTipi == null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTema.accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTema.accent.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: AppTema.accent),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Araç bilgilerinizi girerek size uygun ilanları görebilirsiniz.',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTema.primary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTema.primary.withValues(alpha: 0.15)),
                    ),
                    child: Column(
                      children: [
                        _ProfilBilgiSatiri(baslik: 'Araç Tipi', deger: kullanici!.aracTipi!),
                        const Divider(height: 16),
                        _ProfilBilgiSatiri(baslik: 'Tonaj Kapasitesi', deger: '${kullanici.aracTonaj?.toStringAsFixed(0) ?? "-"} ton'),
                        const Divider(height: 16),
                        _ProfilBilgiSatiri(baslik: 'Frigorifik', deger: kullanici.frigorifik ? 'Evet' : 'Hayır'),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _aracBilgileriDialog(context),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(kullanici?.aracTipi == null ? 'Araç Bilgisi Gir' : 'Araç Bilgilerini Düzenle'),
                ),
                const SizedBox(height: 24),

                OutlinedButton.icon(
                  onPressed: () => context.read<AuthService>().cikisYap(),
                  icon: const Icon(Icons.logout, color: AppTema.danger),
                  label: const Text(
                    'Çıkış Yap',
                    style: TextStyle(color: AppTema.danger),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppTema.danger),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _secilenIndex,
        onDestinationSelected: (index) => setState(() => _secilenIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            selectedIcon: Icon(Icons.local_shipping_rounded),
            label: 'İlanlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route_rounded),
            label: 'Rotalar',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _TasiyiciIlanKarti extends StatelessWidget {
  final Ilan ilan;
  final bool uygun;

  const _TasiyiciIlanKarti({required this.ilan, this.uygun = true});

  List<Widget> _aracGereksinimleriChips() {
    final chips = <Widget>[];
    if (ilan.gpiAracTipi != null) {
      chips.add(_GereksimChip(label: ilan.gpiAracTipi!, icon: Icons.local_shipping));
    }
    if (ilan.gpMinTonaj != null) {
      chips.add(_GereksimChip(label: '${ilan.gpMinTonaj!.toStringAsFixed(0)}+ ton', icon: Icons.scale));
    }
    if (ilan.frigorifik) {
      chips.add(_GereksimChip(label: 'Frigorifik', icon: Icons.ac_unit));
    }
    return chips;
  }

  @override
  Widget build(BuildContext context) {
    final gereksinimChips = _aracGereksinimleriChips();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (!uygun)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(width: 4, color: Colors.orange),
            ),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _detayGoster(context),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(
                              Icons.circle,
                              size: 10,
                              color: AppTema.success,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                ilan.cikisSehir,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Icon(
                                Icons.arrow_forward,
                                size: 16,
                                color: AppTema.textSecondary,
                              ),
                            ),
                            const Icon(
                              Icons.location_on,
                              size: 14,
                              color: AppTema.danger,
                            ),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                ilan.varisSehir,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!uygun)
                        Tooltip(
                          message: 'Aracınız bu ilana uygun değil',
                          child: Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 20),
                        ),
                    ],
                  ),
                  if (gereksinimChips.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: gereksinimChips,
                    ),
                  ],
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      _BilgiEtiketi(
                        ikon: Icons.scale,
                        deger: '${ilan.yukAgirligi} ton',
                      ),
                      const SizedBox(width: 12),
                      _BilgiEtiketi(
                        ikon: Icons.calendar_today,
                        deger:
                            '${ilan.teslimTarihi.day}.${ilan.teslimTarihi.month}.${ilan.teslimTarihi.year}',
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTema.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${ilan.ucret.toStringAsFixed(0)} ₺',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTema.primary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (ilan.aciklama != null && ilan.aciklama!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      ilan.aciklama!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTema.textSecondary,
                      ),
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

  void _detayGoster(BuildContext rootContext) {
    showModalBottomSheet(
      context: rootContext,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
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
                'İlan Detayı',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),

              _DetayBilgi(
                baslik: 'Çıkış',
                deger: ilan.cikisSehir,
                ikon: Icons.trip_origin,
                renk: AppTema.success,
              ),
              _DetayBilgi(
                baslik: 'Varış',
                deger: ilan.varisSehir,
                ikon: Icons.location_on,
                renk: AppTema.danger,
              ),
              const SizedBox(height: 4),
              IlanHaritaWidget(
                cikisSehir: ilan.cikisSehir,
                varisSehir: ilan.varisSehir,
                height: 160,
              ),
              const SizedBox(height: 16),
              _DetayBilgi(
                baslik: 'Ağırlık',
                deger: '${ilan.yukAgirligi} ton',
                ikon: Icons.scale,
                renk: AppTema.primary,
              ),
              _DetayBilgi(
                baslik: 'Ücret',
                deger: '${ilan.ucret.toStringAsFixed(0)} ₺',
                ikon: Icons.payments,
                renk: AppTema.accent,
              ),
              _DetayBilgi(
                baslik: 'Teslim Tarihi',
                deger:
                    '${ilan.teslimTarihi.day}.${ilan.teslimTarihi.month}.${ilan.teslimTarihi.year}',
                ikon: Icons.calendar_today,
                renk: AppTema.primary,
              ),

              if (ilan.aciklama != null && ilan.aciklama!.isNotEmpty) ...[
                const SizedBox(height: 8),
                _DetayBilgi(
                  baslik: 'Açıklama',
                  deger: ilan.aciklama!,
                  ikon: Icons.notes,
                  renk: AppTema.textSecondary,
                ),
              ],

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      rootContext,
                      MaterialPageRoute(
                        builder: (_) => MesajlasmaEkrani(
                          ilan: ilan,
                          baslik: 'İlan Sahibi',
                          altBaslik:
                              '${ilan.cikisSehir} → ${ilan.varisSehir}',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('İlan Sahibiyle Mesajlaş'),
                ),
              ),

              const SizedBox(height: 20),

              _MaliyetAnaliziWidget(ilan: ilan),

              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: () async {
                  final auth = rootContext.read<AuthService>();
                  final kullanici = auth.kullanici;
                  if (kullanici == null) return;

                  final sonuc = await rootContext.read<IlanService>().ilaniKabulEt(
                    ilan.id,
                    kullanici.id,
                  );
                  if (sonuc == null) {
                    await rootContext.read<BildirimService>().bildirimOlustur(
                      kullaniciId: ilan.yukSahibiId,
                      tip: BildirimTipi.sistem,
                      baslik: 'İlanınıza talip var',
                      icerik:
                          '${kullanici.ad} ilanınızla ilgileniyor. Detayları kontrol edin.',
                      ilgiId: ilan.id,
                      hedefTur: 'ilan',
                    );
                  }
                  if (!rootContext.mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(rootContext).showSnackBar(
                    SnackBar(
                      content: Text(
                        sonuc ?? 'İlan kabul edildi ve ilan sahibine bildirildi.',
                      ),
                      backgroundColor:
                          sonuc == null ? AppTema.success : AppTema.danger,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTema.success,
                ),
                child: const Text('Bu Yükü Kabul Et'),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _BilgiEtiketi extends StatelessWidget {
  final IconData ikon;
  final String deger;

  const _BilgiEtiketi({required this.ikon, required this.deger});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 14, color: AppTema.textSecondary),
        const SizedBox(width: 4),
        Text(
          deger,
          style: const TextStyle(fontSize: 13, color: AppTema.textSecondary),
        ),
      ],
    );
  }
}

class _DetayBilgi extends StatelessWidget {
  final String baslik;
  final String deger;
  final IconData ikon;
  final Color renk;

  const _DetayBilgi({
    required this.baslik,
    required this.deger,
    required this.ikon,
    required this.renk,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: renk.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(ikon, size: 18, color: renk),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                baslik,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTema.textSecondary,
                ),
              ),
              Text(deger, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}

class _GereksimChip extends StatelessWidget {
  final String label;
  final IconData icon;

  const _GereksimChip({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTema.textSecondary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTema.textSecondary.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTema.textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppTema.textSecondary, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

class _ProfilBilgiSatiri extends StatelessWidget {
  final String baslik;
  final String deger;

  const _ProfilBilgiSatiri({required this.baslik, required this.deger});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(baslik, style: const TextStyle(fontSize: 13, color: AppTema.textSecondary)),
        Text(deger, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _MaliyetAnaliziWidget extends StatefulWidget {
  final Ilan ilan;
  const _MaliyetAnaliziWidget({required this.ilan});

  @override
  State<_MaliyetAnaliziWidget> createState() => _MaliyetAnaliziWidgetState();
}

class _MaliyetAnaliziWidgetState extends State<_MaliyetAnaliziWidget> {
  Map<String, double>? _karlilik;
  MesafeBilgisi? _mesafe;
  bool _yukleniyor = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _hesapla();
  }

  Future<void> _hesapla() async {
    try {
      final service = context.read<MesafeMatrisiService>();

      final mesafe = await service.mesafeHesapla(
        widget.ilan.cikisSehir,
        widget.ilan.varisSehir,
      );
      final karlilik = await service.karlilikHesapla(
        cikisSehir: widget.ilan.cikisSehir,
        varisSehir: widget.ilan.varisSehir,
        ucret: widget.ilan.ucret,
      );

      if (!mounted) return;
      setState(() {
        _mesafe = mesafe;
        _karlilik = karlilik;
        _yukleniyor = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hata = 'Mesafe hesaplanamadı';
        _yukleniyor = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTema.primary.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTema.primary.withValues(alpha: 0.2)),
        ),
        child: const Column(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(height: 10),
            Text(
              'Rota analizi hesaplanıyor...',
              style: TextStyle(fontSize: 13, color: AppTema.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_hata != null || _karlilik == null || _mesafe == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTema.danger.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTema.danger.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: AppTema.danger, size: 20),
            const SizedBox(width: 10),
            Text(
              _hata ?? 'Analiz yapılamadı',
              style: const TextStyle(fontSize: 13, color: AppTema.danger),
            ),
          ],
        ),
      );
    }

    final kar = _karlilik!['kar']!;
    final karOrani = _karlilik!['karOrani']!;
    final karliMi = kar >= 0;
    final kaynakEtiketi = switch (_mesafe!.kaynak) {
      MesafeKaynagi.osrm => 'Gerçek yol mesafesi',
      MesafeKaynagi.onbellek => 'Önbellekten',
      MesafeKaynagi.tahmini => 'Tahmini mesafe',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTema.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTema.primary.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_outlined, color: AppTema.primary, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Maliyet & Karlılık Analizi',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTema.primary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTema.textSecondary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  kaynakEtiketi,
                  style: const TextStyle(fontSize: 10, color: AppTema.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Mesafe ve Süre
          Row(
            children: [
              Expanded(
                child: _AnalizKutusu(
                  ikon: Icons.route,
                  baslik: 'Mesafe',
                  deger: _mesafe!.formattedMesafe,
                  renk: AppTema.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AnalizKutusu(
                  ikon: Icons.schedule,
                  baslik: 'Tahmini Süre',
                  deger: _mesafe!.formattedSure,
                  renk: AppTema.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Maliyet Detayları
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTema.border),
            ),
            child: Column(
              children: [
                _MaliyetSatiri(
                  baslik: 'Yakıt Maliyeti',
                  deger: '${_karlilik!['yakitMaliyeti']!.toStringAsFixed(0)} ₺',
                  ikon: Icons.local_gas_station,
                ),
                const Divider(height: 12),
                _MaliyetSatiri(
                  baslik: 'Otoyol Maliyeti',
                  deger: '${_karlilik!['otoyolMaliyeti']!.toStringAsFixed(0)} ₺',
                  ikon: Icons.toll,
                ),
                const Divider(height: 12),
                _MaliyetSatiri(
                  baslik: 'Toplam Maliyet',
                  deger: '${_karlilik!['toplamMaliyet']!.toStringAsFixed(0)} ₺',
                  ikon: Icons.receipt_long,
                  kalin: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Karlılık
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: karliMi
                  ? AppTema.success.withValues(alpha: 0.08)
                  : AppTema.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: karliMi
                    ? AppTema.success.withValues(alpha: 0.3)
                    : AppTema.danger.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  karliMi ? Icons.trending_up : Icons.trending_down,
                  color: karliMi ? AppTema.success : AppTema.danger,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        karliMi ? 'Tahmini Kâr' : 'Tahmini Zarar',
                        style: TextStyle(
                          fontSize: 12,
                          color: karliMi ? AppTema.success : AppTema.danger,
                        ),
                      ),
                      Text(
                        '${kar.toStringAsFixed(0)} ₺',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: karliMi ? AppTema.success : AppTema.danger,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: karliMi ? AppTema.success : AppTema.danger,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '%${karOrani.toStringAsFixed(1)}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),
          Text(
            'Yakıt: ${Sabitler.varsayilanYakitTuketimi.toStringAsFixed(0)} L/100km • '
            '${Sabitler.varsayilanYakitFiyati.toStringAsFixed(0)} ₺/L • '
            'Otoyol: ${Sabitler.varsayilanOtoyolMaliyeti.toStringAsFixed(1)} ₺/km',
            style: TextStyle(
              fontSize: 10,
              color: AppTema.textSecondary.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalizKutusu extends StatelessWidget {
  final IconData ikon;
  final String baslik;
  final String deger;
  final Color renk;

  const _AnalizKutusu({
    required this.ikon,
    required this.baslik,
    required this.deger,
    required this.renk,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTema.border),
      ),
      child: Column(
        children: [
          Icon(ikon, size: 22, color: renk),
          const SizedBox(height: 6),
          Text(
            baslik,
            style: const TextStyle(fontSize: 11, color: AppTema.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(
            deger,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: renk,
            ),
          ),
        ],
      ),
    );
  }
}

class _MaliyetSatiri extends StatelessWidget {
  final String baslik;
  final String deger;
  final IconData ikon;
  final bool kalin;

  const _MaliyetSatiri({
    required this.baslik,
    required this.deger,
    required this.ikon,
    this.kalin = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(ikon, size: 16, color: AppTema.textSecondary),
        const SizedBox(width: 8),
        Text(
          baslik,
          style: TextStyle(
            fontSize: 13,
            color: AppTema.textSecondary,
            fontWeight: kalin ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        const Spacer(),
        Text(
          deger,
          style: TextStyle(
            fontSize: 14,
            fontWeight: kalin ? FontWeight.bold : FontWeight.w600,
            color: kalin ? AppTema.textPrimary : AppTema.textSecondary,
          ),
        ),
      ],
    );
  }
}
