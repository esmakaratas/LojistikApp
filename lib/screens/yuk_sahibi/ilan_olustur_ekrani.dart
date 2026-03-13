import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/sabitler.dart';
import '../../config/tema.dart';
import '../../models/ilan.dart';
import '../../services/auth_service.dart';
import '../../services/ilan_service.dart';
import '../../widgets/custom_text_field.dart';

class IlanOlusturEkrani extends StatefulWidget {
  /// Düzenleme modunda doldurulacak ilan. Null ise yeni ilan oluşturulur.
  final Ilan? duzenlenecekIlan;

  const IlanOlusturEkrani({super.key, this.duzenlenecekIlan});

  @override
  State<IlanOlusturEkrani> createState() => _IlanOlusturEkraniState();
}

class _IlanOlusturEkraniState extends State<IlanOlusturEkrani> {
  final _formKey = GlobalKey<FormState>();
  final _agirlikController = TextEditingController();
  final _ucretController = TextEditingController();
  final _aciklamaController = TextEditingController();

  String? _cikisSehir;
  String? _varisSehir;
  DateTime? _teslimTarihi;
  String? _gpiAracTipi;
  double? _gpMinTonaj;
  bool _frigorifik = false;

  bool get _duzenlemeModu => widget.duzenlenecekIlan != null;

  @override
  void initState() {
    super.initState();
    final ilan = widget.duzenlenecekIlan;
    if (ilan != null) {
      _cikisSehir = ilan.cikisSehir;
      _varisSehir = ilan.varisSehir;
      _teslimTarihi = ilan.teslimTarihi;
      _agirlikController.text = ilan.yukAgirligi.toString();
      _ucretController.text = ilan.ucret.toStringAsFixed(0);
      _aciklamaController.text = ilan.aciklama ?? '';
      _gpiAracTipi = ilan.gpiAracTipi;
      _gpMinTonaj = ilan.gpMinTonaj;
      _frigorifik = ilan.frigorifik;
    }
  }

  @override
  void dispose() {
    _agirlikController.dispose();
    _ucretController.dispose();
    _aciklamaController.dispose();
    super.dispose();
  }

  Future<void> _tarihSec() async {
    final secilen = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      locale: const Locale('tr', 'TR'),
    );
    if (secilen != null) {
      setState(() => _teslimTarihi = secilen);
    }
  }

  Future<void> _ilanOlustur() async {
    if (!_formKey.currentState!.validate()) return;

    if (_cikisSehir == null || _varisSehir == null) {
      _uyariGoster('Lütfen çıkış ve varış şehrini seçin');
      return;
    }

    if (_cikisSehir == _varisSehir) {
      _uyariGoster('Çıkış ve varış şehri aynı olamaz');
      return;
    }

    if (_teslimTarihi == null) {
      _uyariGoster('Lütfen teslim tarihini seçin');
      return;
    }

    final auth = context.read<AuthService>();
    final ilanService = context.read<IlanService>();

    if (auth.kullanici == null) {
      _uyariGoster('Kullanıcı bilgileri yüklenemedi. Tekrar giriş yapın.');
      return;
    }

    String? hata;
    if (_duzenlemeModu && widget.duzenlenecekIlan != null) {
      final mevcut = widget.duzenlenecekIlan!;
      final guncelIlan = Ilan(
        id: mevcut.id,
        yukSahibiId: mevcut.yukSahibiId,
        cikisSehir: _cikisSehir!,
        varisSehir: _varisSehir!,
        yukAgirligi: double.parse(_agirlikController.text),
        ucret: double.parse(_ucretController.text),
        teslimTarihi: _teslimTarihi!,
        aciklama: _aciklamaController.text.isNotEmpty
            ? _aciklamaController.text
            : null,
        durum: mevcut.durum,
        tasiyiciId: mevcut.tasiyiciId,
        olusturmaTarihi: mevcut.olusturmaTarihi,
        gpiAracTipi: _gpiAracTipi,
        gpMinTonaj: _gpMinTonaj,
        frigorifik: _frigorifik,
      );
      hata = await ilanService.ilanGuncelle(guncelIlan);
    } else {
      final ilan = Ilan(
        id: '',
        yukSahibiId: auth.kullanici!.id,
        cikisSehir: _cikisSehir!,
        varisSehir: _varisSehir!,
        yukAgirligi: double.parse(_agirlikController.text),
        ucret: double.parse(_ucretController.text),
        teslimTarihi: _teslimTarihi!,
        aciklama: _aciklamaController.text.isNotEmpty
            ? _aciklamaController.text
            : null,
        gpiAracTipi: _gpiAracTipi,
        gpMinTonaj: _gpMinTonaj,
        frigorifik: _frigorifik,
      );
      hata = await ilanService.ilanOlustur(ilan);
    }

    if (mounted) {
      if (hata != null) {
        _uyariGoster(hata);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _duzenlemeModu ? 'İlan güncellendi.' : 'İlan başarıyla oluşturuldu!',
            ),
            backgroundColor: AppTema.success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  void _uyariGoster(String mesaj) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mesaj),
        backgroundColor: AppTema.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ilanService = context.watch<IlanService>();

    return Scaffold(
      appBar: AppBar(
        title: Text(_duzenlemeModu ? 'İlanı Düzenle' : 'Yeni İlan Oluştur'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Rota bilgileri
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTema.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.route, color: AppTema.primary),
                        SizedBox(width: 8),
                        Text(
                          'Rota Bilgileri',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Çıkış Şehri',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: _cikisSehir,
                      hint: const Text('Çıkış şehri seçin'),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.trip_origin, color: AppTema.success),
                      ),
                      items: Sabitler.sehirler.map((sehir) {
                        return DropdownMenuItem(value: sehir, child: Text(sehir));
                      }).toList(),
                      onChanged: (value) => setState(() => _cikisSehir = value),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Varış Şehri',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: _varisSehir,
                      hint: const Text('Varış şehri seçin'),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.location_on, color: AppTema.danger),
                      ),
                      items: Sabitler.sehirler.map((sehir) {
                        return DropdownMenuItem(value: sehir, child: Text(sehir));
                      }).toList(),
                      onChanged: (value) => setState(() => _varisSehir = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Yük ve ücret bilgileri
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTema.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.inventory_2, color: AppTema.accent),
                        SizedBox(width: 8),
                        Text(
                          'Yük Detayları',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _agirlikController,
                      label: 'Yük Ağırlığı (ton)',
                      hint: 'Örn: 15',
                      prefixIcon: Icons.scale,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Ağırlık gerekli';
                        final val = double.tryParse(value);
                        if (val == null || val <= 0) return 'Geçerli bir ağırlık girin';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _ucretController,
                      label: 'Ödenecek Ücret (₺)',
                      hint: 'Örn: 25000',
                      prefixIcon: Icons.payments_outlined,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Ücret gerekli';
                        final val = double.tryParse(value);
                        if (val == null || val <= 0) return 'Geçerli bir ücret girin';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Teslim Tarihi',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: _tarihSec,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.calendar_today),
                        ),
                        child: Text(
                          _teslimTarihi != null
                              ? '${_teslimTarihi!.day}.${_teslimTarihi!.month}.${_teslimTarihi!.year}'
                              : 'Teslim tarihini seçin',
                          style: TextStyle(
                            color: _teslimTarihi != null
                                ? AppTema.textPrimary
                                : AppTema.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _aciklamaController,
                      label: 'Açıklama (Opsiyonel)',
                      hint: 'Yükle ilgili ek bilgiler...',
                      prefixIcon: Icons.notes,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTema.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.local_shipping, color: AppTema.primary),
                        SizedBox(width: 8),
                        Text(
                          'Araç Gereksinimleri (Opsiyonel)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Boş bırakırsanız tüm araçlar uygun sayılır.',
                      style: TextStyle(fontSize: 12, color: AppTema.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: _gpiAracTipi,
                      hint: const Text('Farketmez'),
                      decoration: const InputDecoration(
                        labelText: 'Gereken Araç Tipi',
                        prefixIcon: Icon(Icons.local_shipping_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String>(value: null, child: Text('Farketmez')),
                        ...Sabitler.aracTipleri.map((tip) {
                          return DropdownMenuItem(value: tip, child: Text(tip));
                        }),
                      ],
                      onChanged: (value) => setState(() => _gpiAracTipi = value),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<double>(
                      value: _gpMinTonaj,
                      hint: const Text('Farketmez'),
                      decoration: const InputDecoration(
                        labelText: 'Minimum Tonaj Kapasitesi',
                        prefixIcon: Icon(Icons.scale_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<double>(value: null, child: Text('Farketmez')),
                        ...Sabitler.tonajSecenekleri.map((ton) {
                          return DropdownMenuItem(
                            value: ton,
                            child: Text('${ton.toStringAsFixed(0)} ton'),
                          );
                        }),
                      ],
                      onChanged: (value) => setState(() => _gpMinTonaj = value),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      title: const Text('Frigorifik Gerekli'),
                      subtitle: const Text('Soğuk zincir araç gereksinimi'),
                      value: _frigorifik,
                      onChanged: (value) => setState(() => _frigorifik = value),
                      activeColor: AppTema.primary,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: ilanService.yukleniyor ? null : _ilanOlustur,
                child: ilanService.yukleniyor
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(_duzenlemeModu ? 'Değişiklikleri Kaydet' : 'İlanı Yayınla'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
