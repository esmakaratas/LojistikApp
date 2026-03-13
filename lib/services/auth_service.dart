import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../models/kullanici.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Kullanici? _kullanici;
  bool _yukleniyor = false;
  bool _profilYuklendi = false;
  String? _profilHatasi;

  Kullanici? get kullanici => _kullanici;
  bool get yukleniyor => _yukleniyor;
  bool get profilYuklendi => _profilYuklendi;
  String? get profilHatasi => _profilHatasi;
  bool get girisYapildiMi => _auth.currentUser != null;
  User? get firebaseKullanici => _auth.currentUser;

  AuthService() {
    _auth.authStateChanges().listen(_kullaniciBilgileriniGetir);
  }

  void _guvenliNotifyListeners() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  Future<void> _kullaniciBilgileriniGetir(User? user) async {
    if (user == null) {
      _kullanici = null;
      _profilYuklendi = false;
      _profilHatasi = null;
      _guvenliNotifyListeners();
      return;
    }

    // kayitOl zaten _kullanici'yi set ettiyse tekrar okumaya gerek yok
    if (_kullanici != null && _kullanici!.id == user.uid) {
      _profilYuklendi = true;
      _profilHatasi = null;
      _guvenliNotifyListeners();
      return;
    }

    await _kullaniciBilgileriniFirestoreDanCek(user);
  }

  Future<void> _kullaniciBilgileriniFirestoreDanCek(
    User user, {
    int deneme = 0,
  }) async {
    try {
      _profilHatasi = null;
      final doc = await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .get();

      if (doc.exists && doc.data() != null) {
        _kullanici = Kullanici.fromMap(doc.data()!, doc.id);
        _profilYuklendi = true;
        _profilHatasi = null;
      } else if (deneme < 2) {
        await Future.delayed(Duration(seconds: deneme + 1));
        await _kullaniciBilgileriniFirestoreDanCek(user, deneme: deneme + 1);
        return;
      } else {
        // Doküman yoksa Firebase Auth bilgilerinden oluştur
        debugPrint(
          'Kullanıcı dokümanı bulunamadı, yeniden oluşturuluyor: ${user.uid}',
        );
        await _profilOlusturVeKaydet(user);
      }
    } catch (e) {
      debugPrint('Firestore hatası: $e');
      // Firestore okunamıyorsa (izin hatası vs.) Firebase Auth'dan temel profil oluştur
      _profilOlusturFirebaseAuthdan(user);
    }
    _guvenliNotifyListeners();
  }

  Future<void> _profilOlusturVeKaydet(User user) async {
    final yeniKullanici = Kullanici(
      id: user.uid,
      ad: user.displayName ?? user.email?.split('@').first ?? 'Kullanıcı',
      email: user.email ?? '',
      telefon: user.phoneNumber ?? '',
      tip: KullaniciTipi.tasiyici,
    );

    try {
      await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .set(yeniKullanici.toMap());
    } catch (e) {
      debugPrint('Firestore yazma hatası: $e');
    }

    _kullanici = yeniKullanici;
    _profilYuklendi = true;
    _profilHatasi = null;
  }

  void _profilOlusturFirebaseAuthdan(User user) {
    _kullanici = Kullanici(
      id: user.uid,
      ad: user.displayName ?? user.email?.split('@').first ?? 'Kullanıcı',
      email: user.email ?? '',
      telefon: user.phoneNumber ?? '',
      tip: KullaniciTipi.tasiyici,
    );
    _profilYuklendi = true;
    _profilHatasi = null;
  }

  Future<void> tekrarDene() async {
    final user = _auth.currentUser;
    if (user != null) {
      _profilYuklendi = false;
      _profilHatasi = null;
      notifyListeners();
      await _kullaniciBilgileriniFirestoreDanCek(user);
    }
  }

  Future<String?> kayitOl({
    required String email,
    required String sifre,
    required String ad,
    required String telefon,
    required KullaniciTipi tip,
    String? mevcutSehir,
    String? aracTipi,
    double? aracTonaj,
    bool frigorifik = false,
  }) async {
    try {
      _yukleniyor = true;
      notifyListeners();

      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: sifre,
      );

      final yeniKullanici = Kullanici(
        id: credential.user!.uid,
        ad: ad,
        email: email,
        telefon: telefon,
        tip: tip,
        mevcutSehir: mevcutSehir,
        aracTipi: aracTipi,
        aracTonaj: aracTonaj,
        frigorifik: frigorifik,
      );

      await _firestore
          .collection('kullanicilar')
          .doc(credential.user!.uid)
          .set(yeniKullanici.toMap());

      _kullanici = yeniKullanici;
      _profilYuklendi = true;
      _profilHatasi = null;
      return null;
    } on FirebaseAuthException catch (e) {
      return _hataMesaji(e.code);
    } on FirebaseException catch (e) {
      debugPrint('Firebase hatası: ${e.code} - ${e.message}');
      return _hataMesaji(e.code);
    } catch (e) {
      debugPrint('Kayıt hatası: $e');
      return 'Hata: $e';
    } finally {
      _yukleniyor = false;
      notifyListeners();
    }
  }

  Future<String?> girisYap({
    required String email,
    required String sifre,
  }) async {
    try {
      _yukleniyor = true;
      _profilYuklendi = false;
      _profilHatasi = null;
      notifyListeners();

      await _auth.signInWithEmailAndPassword(email: email, password: sifre);
      return null;
    } on FirebaseAuthException catch (e) {
      return _hataMesaji(e.code);
    } on FirebaseException catch (e) {
      debugPrint('Firebase hatası: ${e.code} - ${e.message}');
      return _hataMesaji(e.code);
    } catch (e) {
      debugPrint('Giriş hatası: $e');
      return 'Hata: $e';
    } finally {
      _yukleniyor = false;
      notifyListeners();
    }
  }

  Future<void> cikisYap() async {
    await _auth.signOut();
    _kullanici = null;
    _profilYuklendi = false;
    _profilHatasi = null;
    notifyListeners();
  }

  Future<void> sehirGuncelle(String sehir) async {
    if (_kullanici == null) return;

    _kullanici = _kullanici!.copyWith(mevcutSehir: sehir);
    _guvenliNotifyListeners();

    try {
      await _firestore.collection('kullanicilar').doc(_kullanici!.id).update({
        'mevcutSehir': sehir,
      });
    } catch (e) {
      debugPrint('Şehir güncelleme Firestore hatası: $e');
    }
  }

  Future<void> aracBilgileriGuncelle({
    required String aracTipi,
    required double tonaj,
    required bool frigorifik,
  }) async {
    if (_kullanici == null) {
      debugPrint('[Auth] aracBilgileriGuncelle: _kullanici null, çıkılıyor');
      return;
    }

    debugPrint('[Auth] aracBilgileriGuncelle: tip=$aracTipi, tonaj=$tonaj, frigo=$frigorifik');
    _kullanici = _kullanici!.copyWith(
      aracTipi: aracTipi,
      aracTonaj: tonaj,
      frigorifik: frigorifik,
    );
    _guvenliNotifyListeners();

    try {
      await _firestore.collection('kullanicilar').doc(_kullanici!.id).update({
        'aracTipi': aracTipi,
        'aracTonaj': tonaj,
        'frigorifik': frigorifik,
      });
      debugPrint('[Auth] aracBilgileriGuncelle: Firestore başarıyla güncellendi');
    } catch (e) {
      debugPrint('[Auth] aracBilgileriGuncelle: Firestore HATA: $e');
    }
  }

  String _hataMesaji(String kod) {
    switch (kod) {
      case 'email-already-in-use':
        return 'Bu e-posta adresi zaten kullanılıyor.';
      case 'invalid-email':
        return 'Geçersiz e-posta adresi.';
      case 'weak-password':
        return 'Şifre en az 6 karakter olmalıdır.';
      case 'user-not-found':
        return 'Bu e-posta ile kayıtlı kullanıcı bulunamadı.';
      case 'wrong-password':
        return 'Yanlış şifre.';
      case 'invalid-credential':
        return 'E-posta veya şifre hatalı.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Lütfen biraz bekleyin.';
      case 'network-request-failed':
        return 'İnternet bağlantısı bulunamadı.';
      default:
        debugPrint('Bilinmeyen Firebase hata kodu: $kod');
        return 'Bir hata oluştu ($kod). Lütfen tekrar deneyin.';
    }
  }
}
