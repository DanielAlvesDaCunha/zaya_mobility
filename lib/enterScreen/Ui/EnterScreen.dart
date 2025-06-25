import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:syt/login/Ui/LoginPassenger.dart';
import 'package:syt/enterScreen/data/service/LocationProvider.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/universalServices/TokenService.dart';

class EnterScreen extends StatefulWidget {
  const EnterScreen({super.key});

  @override
  State<EnterScreen> createState() => _EnterScreenState();
}

class _EnterScreenState extends State<EnterScreen> {
  final LocationProvider _locationProvider = LocationProvider();
  bool _isLoading = true;

  @override
void initState() {
  super.initState();
  _initializePermissionsAndTracking();
  _requestNotificationPermission();

  _simulateLoading();  // Primeiro mostra loading sempre
}

void _simulateLoading() {
  Future.delayed(const Duration(seconds: 3), () async {
    if (mounted) {
      setState(() {
        _isLoading = false;
      });

      await _checkLoginStatus();  // Só depois do loading, verifica login
    }
  });
}

Future<void> _checkLoginStatus() async {
  final token = await TokenService.getToken();
  if (token != null && token.isNotEmpty) {
    // Usuário logado, vai para PassengerHomeScreen
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
      );
    }
  } else {
    // Usuário não logado, vai para LoginPassenger
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginPassenger()),
      );
    }
  }
}


  // Solicita permissão para notificações
  Future<void> _requestNotificationPermission() async {
    var status = await Permission.notification.status;

    if (status.isDenied) {
      status = await Permission.notification.request();

      if (status.isGranted) {
        debugPrint("Permissão de notificação concedida.");
      } else {
        debugPrint("Permissão de notificação negada.");
      }
    } else if (status.isGranted) {
      debugPrint("Permissão de notificação já concedida.");
    }
  }

  Future<void> _initializePermissionsAndTracking() async {
    await _locationProvider.initializeLocationTracking();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          bool isSmallScreen = constraints.maxWidth < 600;

          return Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF00b0f0),
                  Color(0xFF0770B2),
                  Color(0xFF0a488c)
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
                    height: isSmallScreen
                        ? MediaQuery.of(context).size.height * 0.08
                        : MediaQuery.of(context).size.height * 0.12,
                    width: MediaQuery.of(context).size.width * 0.6,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 20),
                  if (_isLoading)
                    const CircularProgressIndicator(
                      color: Colors.white,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
