import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:syt/login/Ui/LoginPassenger.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/universalServices/TokenService.dart';

class EnterScreen extends StatefulWidget {
  const EnterScreen({super.key});

  @override
  State<EnterScreen> createState() => _EnterScreenState();
}

class _EnterScreenState extends State<EnterScreen> {
  @override
  void initState() {
    super.initState();
    _initializeAppAndNavigate();
  }

  Future<void> _initializeAppAndNavigate() async {
    try {
      final startTime = DateTime.now();

      // Pega o token armazenado (sem refresh automático)
      final String? token = await TokenService.getStoredTokenWithoutRefresh();

      // Pede permissão de notificação
      final PermissionStatus notificationStatus =
          await Permission.notification.request();

      // Trate permissão negada permanentemente
      if (notificationStatus.isPermanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Permissões de notificação foram negadas. Algumas funcionalidades podem estar limitadas.',
              ),
              action: SnackBarAction(
                label: 'Configurações',
                onPressed: openAppSettings,
              ),
            ),
          );
        }
      }

      // Garante um delay mínimo para melhor UX (1 segundo)
      final elapsed = DateTime.now().difference(startTime);
      final remaining = const Duration(milliseconds: 1000) - elapsed;
      if (remaining > Duration.zero) {
        await Future.delayed(remaining);
      }

      if (!mounted) return;

      // Navega para a tela certa de acordo com o token
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => token != null && token.isNotEmpty
              ? const PassengerHomeScreen()
              : const LoginPassenger(),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      // Mostra erro e vai para login
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao inicializar: $e')),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginPassenger()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF00b0f0),
              Color(0xFF0770B2),
              Color(0xFF0a488c),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/logo_branca.png',
                width: MediaQuery.of(context).size.width * 0.2,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 30),
              const CircularProgressIndicator(
                color: Colors.white,
              ),
              const SizedBox(height: 10),
              const Text(
                'Carregando...',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
