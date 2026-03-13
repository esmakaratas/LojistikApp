import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'config/tema.dart';
import 'firebase_options.dart';
import 'screens/auth/auth_wrapper.dart';
import 'services/auth_service.dart';
import 'services/bildirim_service.dart';
import 'services/ilan_service.dart';
import 'services/konum_service.dart';
import 'services/mesafe_matrisi_service.dart';
import 'services/mesaj_service.dart';
import 'services/rota_optimizasyon_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const LojistikApp());
}

class LojistikApp extends StatelessWidget {
  const LojistikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => IlanService()),
        ChangeNotifierProvider(create: (_) => KonumService()),
        Provider(create: (_) => BildirimService()),
        Provider(create: (_) => MesajService()),
        Provider(create: (_) => MesafeMatrisiService()),
        ChangeNotifierProxyProvider<MesafeMatrisiService, RotaOptimizasyonService>(
          create: (ctx) => RotaOptimizasyonService(ctx.read<MesafeMatrisiService>()),
          update: (ctx, mesafe, onceki) => onceki ?? RotaOptimizasyonService(mesafe),
        ),
      ],
      child: MaterialApp(
        title: 'LojistikApp',
        debugShowCheckedModeBanner: false,
        theme: AppTema.theme,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('tr', 'TR')],
        locale: const Locale('tr', 'TR'),
        home: const AuthWrapper(),
      ),
    );
  }
}
