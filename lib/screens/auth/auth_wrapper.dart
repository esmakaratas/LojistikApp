import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/tema.dart';
import '../../models/kullanici.dart';
import '../../services/auth_service.dart';
import '../tasiyici/tasiyici_dashboard.dart';
import '../yuk_sahibi/yuk_sahibi_dashboard.dart';
import 'giris_ekrani.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = context.read<AuthService>();
    final profilYuklendi = context.select<AuthService, bool>(
      (service) => service.profilYuklendi,
    );
    final profilHatasi = context.select<AuthService, String?>(
      (service) => service.profilHatasi,
    );
    final kullaniciVar = context.select<AuthService, bool>(
      (service) => service.kullanici != null,
    );
    final kullaniciTipi = context.select<AuthService, KullaniciTipi?>(
      (service) => service.kullanici?.tip,
    );

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.data == null) {
          return const GirisEkrani();
        }

        // Profil bilgisi henüz yüklenmedi -> loading
        if (!profilYuklendi) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'Profil yükleniyor...',
                    style: TextStyle(color: AppTema.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }

        // Profil yüklendi ama hata var veya kullanıcı bulunamadı
        if (profilHatasi != null || !kullaniciVar) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: AppTema.danger,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      profilHatasi ??
                          'Kullanıcı profili bulunamadı.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        color: AppTema.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => authService.tekrarDene(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tekrar Dene'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => authService.cikisYap(),
                      icon: const Icon(Icons.logout),
                      label: const Text('Çıkış Yap'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (kullaniciTipi == KullaniciTipi.yukSahibi) {
          return const YukSahibiDashboard();
        } else {
          return const TasiyiciDashboard();
        }
      },
    );
  }
}
