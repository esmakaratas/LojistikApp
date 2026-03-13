import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import '../config/sabitler.dart';

class KonumService extends ChangeNotifier {
  String? _tespiEdilmisSehir;
  bool _yukleniyor = false;
  String? _hata;
  bool _islemDevamEdiyor = false;

  String? get tespiEdilmisSehir => _tespiEdilmisSehir;
  bool get yukleniyor => _yukleniyor;
  String? get hata => _hata;

  /// GPS'den konum al → reverse geocoding ile şehir adı bul → 81 il listesiyle eşleştir
  Future<void> konumTespit() async {
    if (_islemDevamEdiyor) {
      debugPrint('Konum tespiti zaten çalışıyor, tekrar çağrı atlandı.');
      return;
    }

    _islemDevamEdiyor = true;
    try {
      _yukleniyor = true;
      _hata = null;
      notifyListeners();

      // Konum servisi açık mı kontrol et
      bool servisAcik = await Geolocator.isLocationServiceEnabled();
      if (!servisAcik) {
        _hata = 'Konum servisi kapalı. Lütfen konum servisini açın.';
        _yukleniyor = false;
        notifyListeners();
        return;
      }

      // İzin kontrolü
      LocationPermission izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
        if (izin == LocationPermission.denied) {
          _hata = 'Konum izni reddedildi.';
          _yukleniyor = false;
          notifyListeners();
          return;
        }
      }

      if (izin == LocationPermission.deniedForever) {
        _hata = 'Konum izni kalıcı olarak reddedildi. Ayarlardan izin verin.';
        _yukleniyor = false;
        notifyListeners();
        return;
      }

      // GPS koordinatlarını al (emülatör için timeout uzatıldı)
      final Position pozisyon = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );

      debugPrint(
        'GPS koordinatları: ${pozisyon.latitude}, ${pozisyon.longitude}',
      );

      // 1. Adım: Platform geocoding dene
      String? bulunanSehir = await _platformGeocodingDene(pozisyon);

      // 2. Adım: Bulunamadıysa Nominatim HTTP API ile dene
      if (bulunanSehir == null) {
        debugPrint('Platform geocoding başarısız, Nominatim deneniyor...');
        bulunanSehir = await _nominatimGeocodingDene(
          pozisyon.latitude,
          pozisyon.longitude,
        );
      }

      if (bulunanSehir != null) {
        _tespiEdilmisSehir = bulunanSehir;
        debugPrint('Şehir başarıyla tespit edildi: $bulunanSehir');
      } else {
        _hata =
            'Konum tespit edildi ancak şehir eşleştirilemedi. Lütfen şehri manuel seçin.';
      }
    } catch (e) {
      debugPrint('Konum tespit hatası: $e');
      if (e.toString().contains('TimeoutException') ||
          e.toString().contains('timed out')) {
        _hata = 'Konum tespiti zaman aşımına uğradı. Şehri manuel seçebilirsiniz.';
      } else {
        _hata = 'Konum tespit edilemedi. Şehri manuel seçebilirsiniz.';
      }
    } finally {
      _yukleniyor = false;
      _islemDevamEdiyor = false;
      notifyListeners();
    }
  }

  /// Platform geocoding ile şehir tespiti
  Future<String?> _platformGeocodingDene(Position pozisyon) async {
    try {
      final List<Placemark> adresler = await placemarkFromCoordinates(
        pozisyon.latitude,
        pozisyon.longitude,
      );

      if (adresler.isNotEmpty) {
        final adres = adresler.first;
        final tespiEdilenBolge = adres.administrativeArea ?? '';
        final locality = adres.locality ?? '';
        final subAdmin = adres.subAdministrativeArea ?? '';
        final subLocality = adres.subLocality ?? '';

        debugPrint('=== Platform Geocoding Sonuçları ===');
        debugPrint('administrativeArea: $tespiEdilenBolge');
        debugPrint('locality: $locality');
        debugPrint('subAdministrativeArea: $subAdmin');
        debugPrint('subLocality: $subLocality');
        debugPrint('country: ${adres.country}');
        debugPrint('name: ${adres.name}');
        debugPrint('====================================');

        // Birden fazla kaynaktan eşleştirmeyi dene
        return _sehirEslestir(tespiEdilenBolge) ??
            _sehirEslestir(locality) ??
            _sehirEslestir(subAdmin) ??
            _sehirEslestir(subLocality);
      }
    } catch (e) {
      debugPrint('Platform geocoding hatası: $e');
    }
    return null;
  }

  /// Nominatim (OpenStreetMap) HTTP API ile reverse geocoding
  Future<String?> _nominatimGeocodingDene(double lat, double lon) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lon&accept-language=tr&zoom=10',
      );

      final response = await http
          .get(url, headers: {'User-Agent': 'LojistikApp/1.0'})
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final address = data['address'] as Map<String, dynamic>?;

        if (address != null) {
          // Nominatim'den gelen olası şehir alanları
          final province = address['province'] ?? '';
          final state = address['state'] ?? '';
          final city = address['city'] ?? '';
          final town = address['town'] ?? '';
          final county = address['county'] ?? '';

          debugPrint('=== Nominatim Geocoding Sonuçları ===');
          debugPrint('province: $province');
          debugPrint('state: $state');
          debugPrint('city: $city');
          debugPrint('town: $town');
          debugPrint('county: $county');
          debugPrint('country: ${address['country']}');
          debugPrint('=====================================');

          return _sehirEslestir(province) ??
              _sehirEslestir(state) ??
              _sehirEslestir(city) ??
              _sehirEslestir(town) ??
              _sehirEslestir(county);
        }
      }
    } catch (e) {
      debugPrint('Nominatim geocoding hatası: $e');
    }
    return null;
  }

  /// Geocoding'den gelen şehir adını Sabitler.sehirler listesiyle eşleştir
  String? _sehirEslestir(String tespiEdilenAd) {
    if (tespiEdilenAd.isEmpty) return null;

    // Temizleme: Province, İli, ili, District gibi ekleri kaldır
    final temiz = tespiEdilenAd
        .replaceAll(
          RegExp(
            r'\s*(Province|İli|ili|Il|District|Bölgesi)\s*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll('Il', 'İl')
        .trim();

    String normalize(String s) => s
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ş', 's')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll('İ', 'i')
        .replaceAll('Ğ', 'g')
        .replaceAll('Ü', 'u')
        .replaceAll('Ş', 's')
        .replaceAll('Ö', 'o')
        .replaceAll('Ç', 'c')
        .trim();

    final temizNorm = normalize(temiz);

    // 1. Tam eşleşme
    for (final sehir in Sabitler.sehirler) {
      if (normalize(sehir) == temizNorm) return sehir;
    }

    // 2. Tüm 81 il için İngilizce/varyasyon eşleştirmesi
    final varyasyonlar = <String, String>{
      // Özel karakterli şehirler
      'istanbul': 'İstanbul',
      'izmir': 'İzmir',
      'ankara': 'Ankara',
      'adana': 'Adana',
      'adiyaman': 'Adıyaman',
      'afyonkarahisar': 'Afyonkarahisar',
      'afyon': 'Afyonkarahisar',
      'agri': 'Ağrı',
      'aksaray': 'Aksaray',
      'amasya': 'Amasya',
      'antalya': 'Antalya',
      'ardahan': 'Ardahan',
      'artvin': 'Artvin',
      'aydin': 'Aydın',
      'balikesir': 'Balıkesir',
      'bartin': 'Bartın',
      'batman': 'Batman',
      'bayburt': 'Bayburt',
      'bilecik': 'Bilecik',
      'bingol': 'Bingöl',
      'bitlis': 'Bitlis',
      'bolu': 'Bolu',
      'burdur': 'Burdur',
      'bursa': 'Bursa',
      'canakkale': 'Çanakkale',
      'cankiri': 'Çankırı',
      'corum': 'Çorum',
      'denizli': 'Denizli',
      'diyarbakir': 'Diyarbakır',
      'duzce': 'Düzce',
      'edirne': 'Edirne',
      'elazig': 'Elazığ',
      'erzincan': 'Erzincan',
      'erzurum': 'Erzurum',
      'eskisehir': 'Eskişehir',
      'gaziantep': 'Gaziantep',
      'giresun': 'Giresun',
      'gumushane': 'Gümüşhane',
      'hakkari': 'Hakkari',
      'hatay': 'Hatay',
      'igdir': 'Iğdır',
      'isparta': 'Isparta',
      'kahramanmaras': 'Kahramanmaraş',
      'karabuk': 'Karabük',
      'karaman': 'Karaman',
      'kars': 'Kars',
      'kastamonu': 'Kastamonu',
      'kayseri': 'Kayseri',
      'kirikkale': 'Kırıkkale',
      'kirklareli': 'Kırklareli',
      'kirsehir': 'Kırşehir',
      'kilis': 'Kilis',
      'kocaeli': 'Kocaeli',
      'konya': 'Konya',
      'kutahya': 'Kütahya',
      'malatya': 'Malatya',
      'manisa': 'Manisa',
      'mardin': 'Mardin',
      'mersin': 'Mersin',
      'icel': 'Mersin',
      'mugla': 'Muğla',
      'mus': 'Muş',
      'nevsehir': 'Nevşehir',
      'nigde': 'Niğde',
      'ordu': 'Ordu',
      'osmaniye': 'Osmaniye',
      'rize': 'Rize',
      'sakarya': 'Sakarya',
      'samsun': 'Samsun',
      'sanliurfa': 'Şanlıurfa',
      'urfa': 'Şanlıurfa',
      'siirt': 'Siirt',
      'sinop': 'Sinop',
      'sivas': 'Sivas',
      'sirnak': 'Şırnak',
      'tekirdag': 'Tekirdağ',
      'tokat': 'Tokat',
      'trabzon': 'Trabzon',
      'tunceli': 'Tunceli',
      'usak': 'Uşak',
      'van': 'Van',
      'yalova': 'Yalova',
      'yozgat': 'Yozgat',
      'zonguldak': 'Zonguldak',
    };

    if (varyasyonlar.containsKey(temizNorm)) {
      return varyasyonlar[temizNorm];
    }

    // 3. Kısmi eşleşme (son çare)
    for (final sehir in Sabitler.sehirler) {
      final sehirNorm = normalize(sehir);
      if (temizNorm.contains(sehirNorm) || sehirNorm.contains(temizNorm)) {
        return sehir;
      }
    }

    // 4. Varyasyon tablosunda kısmi eşleşme
    for (final entry in varyasyonlar.entries) {
      if (temizNorm.contains(entry.key) || entry.key.contains(temizNorm)) {
        return entry.value;
      }
    }

    debugPrint(
      'Şehir eşleştirilemedi: "$tespiEdilenAd" (normalize: "$temizNorm")',
    );
    return null;
  }

  /// Tespit edilen şehri sıfırla
  void sifirla() {
    _tespiEdilmisSehir = null;
    _hata = null;
    _yukleniyor = false;
    notifyListeners();
  }
}
