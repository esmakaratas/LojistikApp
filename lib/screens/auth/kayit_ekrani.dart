import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/sabitler.dart';
import '../../config/tema.dart';
import '../../models/kullanici.dart';
import '../../services/auth_service.dart';
import '../../services/konum_service.dart';
import '../../widgets/custom_text_field.dart';

class KayitEkrani extends StatefulWidget {
  const KayitEkrani({super.key});

  @override
  State<KayitEkrani> createState() => _KayitEkraniState();
}

class _KayitEkraniState extends State<KayitEkrani> {
  final _formKey = GlobalKey<FormState>();
  final _adController = TextEditingController();
  final _emailController = TextEditingController();
  final _telefonController = TextEditingController();
  final _sifreController = TextEditingController();
  final _sifreTekrarController = TextEditingController();

  KullaniciTipi _secilenTip = KullaniciTipi.tasiyici;
  String? _secilenSehir;
  String? _secilenAracTipi;
  double? _secilenTonaj;
  bool _frigorifik = false;
  bool _sifreGizli = true;
  bool _konumTespitEdiliyor = false;

  @override
  void initState() {
    super.initState();
    // Varsayılan tip taşıyıcı olduğu için başlangıçta konum tespit et
    _konumOtomatikTespit();
  }

  Future<void> _konumOtomatikTespit() async {
    if (_secilenTip != KullaniciTipi.tasiyici) return;

    setState(() => _konumTespitEdiliyor = true);

    final konumService = context.read<KonumService>();
    await konumService.konumTespit();

    if (konumService.tespiEdilmisSehir != null && mounted) {
      setState(() {
        _secilenSehir = konumService.tespiEdilmisSehir;
        _konumTespitEdiliyor = false;
      });
    } else if (mounted) {
      setState(() => _konumTespitEdiliyor = false);
    }
  }

  @override
  void dispose() {
    _adController.dispose();
    _emailController.dispose();
    _telefonController.dispose();
    _sifreController.dispose();
    _sifreTekrarController.dispose();
    super.dispose();
  }

  Future<void> _kayitOl() async {
    if (!_formKey.currentState!.validate()) return;

    if (_secilenTip == KullaniciTipi.tasiyici && _secilenSehir == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Lütfen mevcut şehrinizi seçin'),
          backgroundColor: AppTema.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }

    final authService = context.read<AuthService>();
    final hata = await authService.kayitOl(
      email: _emailController.text.trim(),
      sifre: _sifreController.text,
      ad: _adController.text.trim(),
      telefon: _telefonController.text.trim(),
      tip: _secilenTip,
      mevcutSehir: _secilenSehir,
      aracTipi: _secilenTip == KullaniciTipi.tasiyici ? _secilenAracTipi : null,
      aracTonaj: _secilenTip == KullaniciTipi.tasiyici ? _secilenTonaj : null,
      frigorifik: _secilenTip == KullaniciTipi.tasiyici ? _frigorifik : false,
    );

    if (mounted) {
      if (hata != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(hata),
            backgroundColor: AppTema.danger,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      } else {
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kayıt Ol'),
        backgroundColor: Colors.transparent,
        foregroundColor: AppTema.textPrimary,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Hesap Oluşturun',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTema.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Platformu kullanmaya başlamak için bilgilerinizi girin',
                  style: TextStyle(color: AppTema.textSecondary),
                ),
                const SizedBox(height: 32),

                // Kullanıcı tipi seçimi
                const Text(
                  'Hesap Türü',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF374151),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _TipSecimKarti(
                        baslik: 'Taşıyıcı',
                        altBaslik: 'Yük taşıyorum',
                        ikon: Icons.local_shipping_rounded,
                        secili: _secilenTip == KullaniciTipi.tasiyici,
                        onTap: () => setState(
                          () => _secilenTip = KullaniciTipi.tasiyici,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TipSecimKarti(
                        baslik: 'Yük Sahibi',
                        altBaslik: 'Yük göndermek istiyorum',
                        ikon: Icons.inventory_2_rounded,
                        secili: _secilenTip == KullaniciTipi.yukSahibi,
                        onTap: () => setState(
                          () => _secilenTip = KullaniciTipi.yukSahibi,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                CustomTextField(
                  controller: _adController,
                  label: 'Ad Soyad',
                  hint: 'Adınızı ve soyadınızı girin',
                  prefixIcon: Icons.person_outline,
                  validator: (value) {
                    if (value == null || value.isEmpty)
                      return 'Ad soyad gerekli';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _emailController,
                  label: 'E-posta',
                  hint: 'ornek@email.com',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.isEmpty)
                      return 'E-posta gerekli';
                    if (!value.contains('@'))
                      return 'Geçerli bir e-posta girin';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _telefonController,
                  label: 'Telefon',
                  hint: '05XX XXX XX XX',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    if (value == null || value.isEmpty)
                      return 'Telefon gerekli';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                if (_secilenTip == KullaniciTipi.tasiyici) ...[
                  Row(
                    children: [
                      const Text(
                        'Mevcut Şehir',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF374151),
                        ),
                      ),
                      if (_konumTespitEdiliyor) ...[
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Konum tespit ediliyor...',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTema.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _secilenSehir,
                    hint: const Text('Şehir seçin'),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    items: Sabitler.sehirler.map((sehir) {
                      return DropdownMenuItem(value: sehir, child: Text(sehir));
                    }).toList(),
                    onChanged: (value) => setState(() => _secilenSehir = value),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Araç Bilgileri',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF374151),
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: _secilenAracTipi,
                    hint: const Text('Araç tipi seçin'),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.local_shipping_outlined),
                    ),
                    items: Sabitler.aracTipleri.map((tip) {
                      return DropdownMenuItem(value: tip, child: Text(tip));
                    }).toList(),
                    onChanged: (value) => setState(() => _secilenAracTipi = value),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<double>(
                    value: _secilenTonaj,
                    hint: const Text('Tonaj kapasitesi seçin'),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.scale_outlined),
                    ),
                    items: Sabitler.tonajSecenekleri.map((ton) {
                      return DropdownMenuItem(
                        value: ton,
                        child: Text('${ton.toStringAsFixed(0)} ton'),
                      );
                    }).toList(),
                    onChanged: (value) => setState(() => _secilenTonaj = value),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Frigorifik (Soğuk Zincir)'),
                    subtitle: const Text('Aracınızda soğutma sistemi var mı?'),
                    value: _frigorifik,
                    onChanged: (value) => setState(() => _frigorifik = value),
                    activeColor: AppTema.primary,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 16),
                ],

                CustomTextField(
                  controller: _sifreController,
                  label: 'Şifre',
                  hint: 'En az 6 karakter',
                  prefixIcon: Icons.lock_outline,
                  obscureText: _sifreGizli,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _sifreGizli
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _sifreGizli = !_sifreGizli),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Şifre gerekli';
                    if (value.length < 6)
                      return 'Şifre en az 6 karakter olmalı';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _sifreTekrarController,
                  label: 'Şifre Tekrar',
                  hint: 'Şifrenizi tekrar girin',
                  prefixIcon: Icons.lock_outline,
                  obscureText: _sifreGizli,
                  validator: (value) {
                    if (value == null || value.isEmpty)
                      return 'Şifre tekrarı gerekli';
                    if (value != _sifreController.text)
                      return 'Şifreler eşleşmiyor';
                    return null;
                  },
                ),
                const SizedBox(height: 32),

                ElevatedButton(
                  onPressed: authService.yukleniyor ? null : _kayitOl,
                  child: authService.yukleniyor
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Kayıt Ol'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TipSecimKarti extends StatelessWidget {
  final String baslik;
  final String altBaslik;
  final IconData ikon;
  final bool secili;
  final VoidCallback onTap;

  const _TipSecimKarti({
    required this.baslik,
    required this.altBaslik,
    required this.ikon,
    required this.secili,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: secili
              ? AppTema.primary.withValues(alpha: 0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: secili ? AppTema.primary : AppTema.border,
            width: secili ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              ikon,
              size: 32,
              color: secili ? AppTema.primary : AppTema.textSecondary,
            ),
            const SizedBox(height: 8),
            Text(
              baslik,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: secili ? AppTema.primary : AppTema.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              altBaslik,
              textAlign: TextAlign.center,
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
