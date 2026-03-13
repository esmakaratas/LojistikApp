import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/tema.dart';
import '../../models/ilan.dart';
import '../../models/mesaj.dart';
import '../../services/auth_service.dart';
import '../../services/mesaj_service.dart';

class MesajlasmaEkrani extends StatefulWidget {
  final MesajKonusu? konu;
  final Ilan? ilan;
  final String baslik;
  final String altBaslik;

  const MesajlasmaEkrani({
    super.key,
    this.konu,
    this.ilan,
    required this.baslik,
    required this.altBaslik,
  });

  @override
  State<MesajlasmaEkrani> createState() => _MesajlasmaEkraniState();
}

class _MesajlasmaEkraniState extends State<MesajlasmaEkrani> {
  final TextEditingController _controller = TextEditingController();
  bool _gonderiliyor = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    final auth = context.read<AuthService>();
    final mesajService = context.read<MesajService>();
    final kullanici = auth.kullanici;
    final metin = _controller.text.trim();

    if (kullanici == null || metin.isEmpty || _gonderiliyor) return;

    setState(() => _gonderiliyor = true);
    try {
      if (widget.konu != null) {
        await mesajService.mesajaCevapGonder(
          konu: widget.konu!,
          gonderenId: kullanici.id,
          metin: metin,
        );
      } else if (widget.ilan != null) {
        await mesajService.mesajGonder(
          ilan: widget.ilan!,
          tasiyiciId: kullanici.id,
          gonderenId: kullanici.id,
          metin: metin,
          tasiyiciAd: kullanici.ad,
          yukSahibiAd: '',
        );
      }
      _controller.clear();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Mesaj gönderilemedi: $e'),
          backgroundColor: AppTema.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _gonderiliyor = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    final kullanici = auth.kullanici;
    final konuId = widget.konu?.id ??
        (kullanici != null && widget.ilan != null
            ? context.read<MesajService>().konuIdOlustur(widget.ilan!.id, kullanici.id)
            : null);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.baslik),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                widget.altBaslik,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTema.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: konuId == null
                ? const Center(child: Text('Konuşma bilgisi bulunamadı'))
                : StreamBuilder<List<Mesaj>>(
                    stream: context.read<MesajService>().konuMesajlariniGetir(konuId),
                    builder: (context, snapshot) {
                      final mesajlar = snapshot.data ?? const <Mesaj>[];
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          mesajlar.isEmpty) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (mesajlar.isEmpty) {
                        return const Center(
                          child: Text(
                            'Henüz mesaj yok. İlk mesajı siz gönderin.',
                            style: TextStyle(color: AppTema.textSecondary),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: mesajlar.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final mesaj = mesajlar[index];
                          final benden = mesaj.gonderenId == kullanici?.id;
                          return _MesajSatiri(
                            mesaj: mesaj,
                            benden: benden,
                            gonderenEtiketi: benden ? 'Siz' : widget.baslik,
                          );
                        },
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppTema.border)),
                color: Colors.white,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Mesajınızı yazın',
                        prefixIcon: Icon(Icons.edit_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _gonderiliyor ? null : _gonder,
                    child: _gonderiliyor
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MesajSatiri extends StatelessWidget {
  final Mesaj mesaj;
  final bool benden;
  final String gonderenEtiketi;

  const _MesajSatiri({
    required this.mesaj,
    required this.benden,
    required this.gonderenEtiketi,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: benden ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: benden
              ? AppTema.primary.withValues(alpha: 0.12)
              : AppTema.textSecondary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: benden
                ? AppTema.primary.withValues(alpha: 0.16)
                : AppTema.textSecondary.withValues(alpha: 0.12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              gonderenEtiketi,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: benden ? AppTema.primary : AppTema.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(mesaj.metin),
            const SizedBox(height: 6),
            Text(
              '${mesaj.olusturmaTarihi.day}.${mesaj.olusturmaTarihi.month}.${mesaj.olusturmaTarihi.year} '
              '${mesaj.olusturmaTarihi.hour.toString().padLeft(2, '0')}:${mesaj.olusturmaTarihi.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(
                fontSize: 11,
                color: AppTema.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
