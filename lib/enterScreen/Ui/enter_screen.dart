import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:syt/login/Ui/login_passenger.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/universalServices/token_service.dart';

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
      // ✅ CORREÇÃO APLICADA AQUI
      // Usamos getFreshAccessToken para garantir que temos uma sessão válida,
      // renovando o token se necessário, antes de decidir para onde navegar.
      final results = await Future.wait([
        TokenService.getFreshAccessToken(),
        Future.delayed(const Duration(seconds: 2)),
      ]);

      final token = results[0] as String?;

      // Move a permissão para fora do Future.wait para evitar travamento.
      Permission.notification.request();

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => (token != null)
              ? const PassengerHomeScreen()
              : const LoginPassenger(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      debugPrint("Erro ao inicializar o app: $e");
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
            ],
          ),
        ),
      ),
    );
  }
}
