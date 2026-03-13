import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/tema.dart';
import '../../models/ilan.dart';
import '../../models/kullanici.dart';
import '../../models/mesaj.dart';
import '../../services/auth_service.dart';
import '../../services/ilan_service.dart';
import '../../services/mesaj_service.dart';
import '../../widgets/bildirim_appbar_button.dart';
import '../messages/mesajlasma_ekrani.dart';
import 'ilan_olustur_ekrani.dart';

class YukSahibiDashboard extends StatefulWidget {
  const YukSahibiDashboard({super.key});

  @override
  State<YukSahibiDashboard> createState() => _YukSahibiDashboardState();
}

class _YukSahibiDashboardState extends State<YukSahibiDashboard> {
  int _secilenIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ilanlariYukle();
    });
  }

  Future<void> _ilanlariYukle() async {
    final auth = context.read<AuthService>();
    debugPrint('[YükSahibi] _ilanlariYukle çağrıldı — kullanici: ${auth.kullanici?.id}');
    if (auth.kullanici != null) {
      await context.read<IlanService>().kullaniciIlanlariniGetir(
        auth.kullanici!.id,
      );
      if (mounted) {
        setState(() {});
      }
      debugPrint('[YükSahibi] İlanlar yüklendi, adet: ${context.read<IlanService>().ilanlar.length}');
    } else {
      debugPrint('[YükSahibi] Kullanıcı null, ilanlar yüklenemedi.');
    }
  }

  Future<void> _ilanDuzenle(Ilan ilan) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => IlanOlusturEkrani(duzenlenecekIlan: ilan),
      ),
    );
    if (mounted) {
      _ilanlariYukle();
    }
  }

  Future<void> _ilanIptal(Ilan ilan) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İlanı İptal Et'),
        content: Text(
          '${ilan.cikisSehir} → ${ilan.varisSehir} ilanını iptal etmek istediğinize emin misiniz? '
          'Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTema.danger),
            child: const Text('İptal Et'),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;
    final hata = await context.read<IlanService>().ilanIptalEt(ilan.id);
    if (!mounted) return;
    if (hata != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(hata),
          backgroundColor: AppTema.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('İlan iptal edildi.'),
          backgroundColor: AppTema.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _ilanlariYukle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.read<AuthService>();
    final ilanService = context.watch<IlanService>();
    final kullanici = context.select<AuthService, Kullanici?>(
      (service) => service.kullanici,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yük Sahibi Paneli'),
        actions: [
          const BildirimAppBarButton(),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => authService.cikisYap(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _secilenIndex,
        children: [
          // Ana Sayfa
          RefreshIndicator(
            onRefresh: _ilanlariYukle,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hoş geldin, ${kullanici?.ad ?? ''}',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTema.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Yüklerinizi kolayca yönetin',
                    style: TextStyle(color: AppTema.textSecondary),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    children: [
                      _OzetKarti(
                        baslik: 'Aktif İlanlar',
                        deger: ilanService.ilanlar
                            .where((i) => i.durum == IlanDurumu.aktif)
                            .length
                            .toString(),
                        ikon: Icons.campaign_rounded,
                        renk: AppTema.primary,
                      ),
                      const SizedBox(width: 12),
                      _OzetKarti(
                        baslik: 'Tamamlanan',
                        deger: ilanService.ilanlar
                            .where((i) => i.durum == IlanDurumu.tamamlandi)
                            .length
                            .toString(),
                        ikon: Icons.check_circle_rounded,
                        renk: AppTema.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  const Text(
                    'Son İlanlarım',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppTema.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (ilanService.yukleniyor)
                    const Center(child: CircularProgressIndicator())
                  else if (ilanService.ilanlar.isEmpty)
                    _BosIcerik(
                      mesaj: 'Henüz ilan oluşturmadınız',
                      altMesaj:
                          'İlk ilanınızı oluşturmak için + butonuna tıklayın',
                    )
                  else
                    ...ilanService.ilanlar
                        .take(5)
                        .map((ilan) => _IlanKarti(
                              ilan: ilan,
                              onDuzenle: _ilanDuzenle,
                              onIptal: _ilanIptal,
                            )),
                ],
              ),
            ),
          ),

          // İlanlarım (tam liste placeholder)
          RefreshIndicator(
            onRefresh: _ilanlariYukle,
            child: ilanService.ilanlar.isEmpty
                ? Center(
                    child: _BosIcerik(
                      mesaj: 'Henüz ilan yok',
                      altMesaj: 'Yeni ilan oluşturarak başlayın',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: ilanService.ilanlar.length,
                    itemBuilder: (context, index) => _IlanKarti(
                      ilan: ilanService.ilanlar[index],
                      onDuzenle: _ilanDuzenle,
                      onIptal: _ilanIptal,
                    ),
                  ),
          ),

          StreamBuilder<List<MesajKonusu>>(
            stream: kullanici == null
                ? const Stream.empty()
                : context.read<MesajService>().kullaniciKonulariniGetir(kullanici.id),
            builder: (context, snapshot) {
              final konular = snapshot.data ?? const <MesajKonusu>[];
              if (snapshot.connectionState == ConnectionState.waiting &&
                  konular.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (konular.isEmpty) {
                return Center(
                  child: _BosIcerik(
                    mesaj: 'Henüz mesaj yok',
                    altMesaj: 'Taşıyıcılar size yazdığında burada görünecek',
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: konular.length,
                itemBuilder: (context, index) {
                  final konu = konular[index];
                  return _MesajKonusuKarti(
                    konu: konu,
                    benimId: kullanici?.id ?? '',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MesajlasmaEkrani(
                            konu: konu,
                            baslik: konu.tasiyiciAd?.isNotEmpty == true
                                ? konu.tasiyiciAd!
                                : 'Taşıyıcı',
                            altBaslik:
                                '${konu.cikisSehir ?? '-'} → ${konu.varisSehir ?? '-'}',
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const IlanOlusturEkrani()),
          );
          _ilanlariYukle();
        },
        backgroundColor: AppTema.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Yeni İlan'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _secilenIndex,
        onDestinationSelected: (index) => setState(() => _secilenIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt_rounded),
            label: 'İlanlarım',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Mesajlar',
          ),
        ],
      ),
    );
  }
}

class _OzetKarti extends StatelessWidget {
  final String baslik;
  final String deger;
  final IconData ikon;
  final Color renk;

  const _OzetKarti({
    required this.baslik,
    required this.deger,
    required this.ikon,
    required this.renk,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: renk.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: renk.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ikon, color: renk, size: 28),
            const SizedBox(height: 12),
            Text(
              deger,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: renk,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              baslik,
              style: TextStyle(
                fontSize: 13,
                color: renk.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IlanKarti extends StatelessWidget {
  final Ilan ilan;
  final void Function(Ilan ilan)? onDuzenle;
  final void Function(Ilan ilan)? onIptal;

  const _IlanKarti({
    required this.ilan,
    this.onDuzenle,
    this.onIptal,
  });

  bool get _duzenlenebilir =>
      ilan.durum == IlanDurumu.aktif || ilan.durum == IlanDurumu.tpiAlindi;
  bool get _iptalEdilebilir =>
      ilan.durum == IlanDurumu.aktif || ilan.durum == IlanDurumu.tpiAlindi;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _durumRengi(ilan.durum).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _durumMetni(ilan.durum),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _durumRengi(ilan.durum),
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${ilan.ucret.toStringAsFixed(0)} ₺',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTema.primary,
                  ),
                ),
                if ((_duzenlenebilir || _iptalEdilebilir) &&
                    (onDuzenle != null || onIptal != null)) ...[
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: AppTema.textSecondary),
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      if (value == 'duzenle') {
                        onDuzenle?.call(ilan);
                      } else if (value == 'iptal') {
                        onIptal?.call(ilan);
                      }
                    },
                    itemBuilder: (context) => [
                      if (_duzenlenebilir && onDuzenle != null)
                        const PopupMenuItem(
                          value: 'duzenle',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 20),
                              SizedBox(width: 12),
                              Text('Düzenle'),
                            ],
                          ),
                        ),
                      if (_iptalEdilebilir && onIptal != null)
                        const PopupMenuItem(
                          value: 'iptal',
                          child: Row(
                            children: [
                              Icon(Icons.cancel_outlined, size: 20, color: AppTema.danger),
                              SizedBox(width: 12),
                              Text('İptal et', style: TextStyle(color: AppTema.danger)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.circle, size: 10, color: AppTema.success),
                const SizedBox(width: 8),
                Text(
                  ilan.cikisSehir,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.arrow_forward,
                    size: 16,
                    color: AppTema.textSecondary,
                  ),
                ),
                const Icon(Icons.location_on, size: 14, color: AppTema.danger),
                const SizedBox(width: 4),
                Text(
                  ilan.varisSehir,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.scale, size: 14, color: AppTema.textSecondary),
                const SizedBox(width: 4),
                Text(
                  '${ilan.yukAgirligi} ton',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTema.textSecondary,
                  ),
                ),
                const SizedBox(width: 16),
                Icon(
                  Icons.calendar_today,
                  size: 14,
                  color: AppTema.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  '${ilan.teslimTarihi.day}.${ilan.teslimTarihi.month}.${ilan.teslimTarihi.year}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTema.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _durumRengi(IlanDurumu durum) {
    switch (durum) {
      case IlanDurumu.aktif:
        return AppTema.success;
      case IlanDurumu.tpiAlindi:
        return AppTema.accent;
      case IlanDurumu.tamamlandi:
        return AppTema.primary;
      case IlanDurumu.iptal:
        return AppTema.danger;
    }
  }

  String _durumMetni(IlanDurumu durum) {
    switch (durum) {
      case IlanDurumu.aktif:
        return 'Aktif';
      case IlanDurumu.tpiAlindi:
        return 'Taşıyıcı Bulundu';
      case IlanDurumu.tamamlandi:
        return 'Tamamlandı';
      case IlanDurumu.iptal:
        return 'İptal';
    }
  }
}

class _MesajKonusuKarti extends StatelessWidget {
  final MesajKonusu konu;
  final String benimId;
  final VoidCallback onTap;

  const _MesajKonusuKarti({
    required this.konu,
    required this.benimId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final benden = konu.sonMesajGonderenId == benimId;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: AppTema.primary.withValues(alpha: 0.1),
          child: const Icon(Icons.chat_bubble_outline, color: AppTema.primary),
        ),
        title: Text(
          '${konu.cikisSehir ?? '-'} → ${konu.varisSehir ?? '-'}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Taşıyıcı: ${konu.tasiyiciAd?.isNotEmpty == true ? konu.tasiyiciAd : konu.tasiyiciId}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                '${benden ? 'Siz' : 'Taşıyıcı'}: ${konu.sonMesaj}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _BosIcerik extends StatelessWidget {
  final String mesaj;
  final String altMesaj;

  const _BosIcerik({required this.mesaj, required this.altMesaj});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inbox_rounded,
            size: 64,
            color: AppTema.textSecondary.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            mesaj,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTema.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            altMesaj,
            style: TextStyle(
              color: AppTema.textSecondary.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
