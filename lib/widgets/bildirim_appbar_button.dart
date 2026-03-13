import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../screens/notifications/bildirimler_ekrani.dart';
import '../services/auth_service.dart';
import '../services/bildirim_service.dart';

class BildirimAppBarButton extends StatelessWidget {
  const BildirimAppBarButton({super.key});

  @override
  Widget build(BuildContext context) {
    final kullaniciId = context.read<AuthService>().kullanici?.id;

    return IconButton(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BildirimlerEkrani()),
        );
      },
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_none_rounded),
          if (kullaniciId != null)
            Positioned(
              right: -4,
              top: -4,
              child: StreamBuilder<int>(
                stream: context.read<BildirimService>().okunmamisBildirimSayisiGetir(
                  kullaniciId,
                ),
                builder: (context, snapshot) {
                  final adet = snapshot.data ?? 0;
                  if (adet <= 0) return const SizedBox.shrink();
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(minWidth: 18),
                    child: Text(
                      adet > 9 ? '9+' : '$adet',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
      tooltip: 'Bildirimler',
    );
  }
}
