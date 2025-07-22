import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:syt/passengerHomeScreen/data/repositories/LocationProvider.dart';
import 'package:syt/universalServices/token_service.dart';

class AppInitializationProvider extends ChangeNotifier {
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  final LocationProvider _locationProvider = LocationProvider();

  Future<void> initializeApp() async {
    try {
      // Carregar variáveis de ambiente
      await dotenv.load(fileName: "assets/.env");

      // Solicitar permissão de notificação
      var status = await Permission.notification.status;
      if (status.isDenied) {
        status = await Permission.notification.request();
      }
      if (!status.isGranted) {
        debugPrint("❌ Permissão de notificação negada.");
      } else {
        debugPrint("✅ Permissão de notificação concedida.");
      }

      // Inicializar rastreamento de localização
      await _locationProvider.initializeLocationTracking();

      // Atualizar token
      final token = await TokenService.getToken();
      if (token == null) {
        debugPrint("❌ Não foi possível atualizar o token no init.");
        // Aqui poderia fazer algo para tratar token inválido, se quiser
      } else {
        debugPrint("✅ Token atualizado com sucesso no init: $token");
      }

      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint("❌ Erro na inicialização do app: $e");
      _isInitialized = false;
      notifyListeners();
    }
  }
}
