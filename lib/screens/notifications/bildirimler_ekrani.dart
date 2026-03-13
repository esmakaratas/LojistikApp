import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/tema.dart';
import '../../models/bildirim.dart';
import '../../models/mesaj.dart';
import '../../services/auth_service.dart';
import '../../services/bildirim_service.dart';
import '../../services/mesaj_service.dart';
import '../messages/mesajlasma_ekrani.dart';

class BildirimlerEkrani extends StatelessWidget {
  const BildirimlerEkrani({super.key});

  Future<void> _bildirimAc(
    BuildContext context,
    BildirimModel bildirim,
  ) async {
    final bildirimService = context.read<BildirimService>();
    await bildirimService.bildirimOkunduYap(bildirim.id);

    if (!context.mounted) return;

    if (bildirim.tip == BildirimTipi.yeniMesaj &&
        bildirim.hedefTur == 'konu' &&
        bildirim.ilgiId != null) {
      final MesajKonusu? konu = await context.read<MesajService>().konuGetir(
        bildirim.ilgiId!,
      );
      if (!context.mounted || konu == null) return;
      final benimId = context.read<AuthService>().kullanici?.id;
      final baslik = benimId == konu.yukSahibiId
          ? (konu.tasiyiciAd?.isNotEmpty == true
                ? konu.tasiyiciAd!
                : 'Taşıyıcı')
          : (konu.yukSahibiAd?.isNotEmpty == true
                ? konu.yukSahibiAd!
                : 'İlan Sahibi');
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MesajlasmaEkrani(
            konu: konu,
            baslik: baslik,
            altBaslik: '${konu.cikisSehir ?? '-'} → ${konu.varisSehir ?? '-'}',
          ),
        ),
      );
      return;
    }

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(bildirim.baslik),
          content: Text(bildirim.icerik),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tamam'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final kullaniciId = context.read<AuthService>().kullanici?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bildirimler'),
        actions: [
          if (kullaniciId != null)
            TextButton(
              onPressed: () => context.read<BildirimService>().tumunuOkunduYap(
                kullaniciId,
              ),
              child: const Text('Tümünü Oku'),
            ),
        ],
      ),
      body: kullaniciId == null
          ? const Center(child: Text('Kullanıcı bulunamadı'))
          : StreamBuilder<List<BildirimModel>>(
              stream: context.read<BildirimService>().kullaniciBildirimleriniGetir(
                kullaniciId,
              ),
              builder: (context, snapshot) {
                final bildirimler = snapshot.data ?? const <BildirimModel>[];
                if (snapshot.connectionState == ConnectionState.waiting &&
                    bildirimler.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (bildirimler.isEmpty) {
                  return const Center(
                    child: Text(
                      'Henüz bildiriminiz yok',
                      style: TextStyle(color: AppTema.textSecondary),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: bildirimler.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final bildirim = bildirimler[index];
                    return Card(
                      color: bildirim.okunduMu
                          ? null
                          : AppTema.primary.withValues(alpha: 0.05),
                      child: ListTile(
                        onTap: () => _bildirimAc(context, bildirim),
                        leading: CircleAvatar(
                          backgroundColor: (bildirim.tip == BildirimTipi.yeniMesaj
                                  ? AppTema.primary
                                  : AppTema.accent)
                              .withValues(alpha: 0.12),
                          child: Icon(
                            bildirim.tip == BildirimTipi.yeniMesaj
                                ? Icons.mark_chat_unread_outlined
                                : Icons.notifications_active_outlined,
                            color: bildirim.tip == BildirimTipi.yeniMesaj
                                ? AppTema.primary
                                : AppTema.accent,
                          ),
                        ),
                        title: Text(
                          bildirim.baslik,
                          style: TextStyle(
                            fontWeight: bildirim.okunduMu
                                ? FontWeight.w500
                                : FontWeight.w700,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            bildirim.icerik,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        trailing: !bildirim.okunduMu
                            ? Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: AppTema.primary,
                                  shape: BoxShape.circle,
                                ),
                              )
                            : null,
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
