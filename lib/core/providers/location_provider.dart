import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Um Provider que gere as permissões de localização e fornece a
/// localização atual do dispositivo em tempo real.
class LocationProvider with ChangeNotifier {
  LatLng? _currentLocation;
  StreamSubscription<Position>? _positionStreamSubscription;

  /// A localização atual do dispositivo. Pode ser nulo se a permissão
  /// não for concedida ou se a localização ainda não tiver sido obtida.
  LatLng? get currentLocation => _currentLocation;

  /// Inicializa o rastreamento de localização.
  ///
  /// Primeiro, verifica e solicita as permissões necessárias. Se o utilizador
  /// conceder a permissão, inicia um stream que ouve as atualizações de
  /// localização do dispositivo.
  ///
  /// Retorna `true` se as permissões foram concedidas e o rastreamento iniciado,
  /// e `false` caso contrário.
  Future<bool> initializeLocationTracking() async {
    // 1. Pede as permissões de forma robusta.
    bool hasPermission = await _checkAndRequestLocationPermission();

    if (hasPermission) {
      // 2. Se as permissões forem concedidas, inicia o stream de localização.
      _startLocationStream();
      return true;
    } else {
      // Se as permissões não forem concedidas, não faz nada.
      debugPrint("[LocationProvider] Permissão de localização não concedida.");
      return false;
    }
  }

  /// Verifica o estado atual das permissões de localização e solicita-as
  /// ao utilizador se ainda não tiverem sido concedidas.
  ///
  /// Esta função também pode abrir as configurações do dispositivo se o serviço
  /// de localização estiver desativado ou se as permissões tiverem sido
  /// negadas permanentemente.
  Future<bool> _checkAndRequestLocationPermission() async {
    // Verifica se o serviço de GPS/localização do telemóvel está ligado.
    bool isServiceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!isServiceEnabled) {
      // Se não estiver, sugere ao utilizador que o ligue.
      await Geolocator.openLocationSettings();
      return false;
    }

    // Verifica o estado da permissão para a aplicação.
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      // Se a permissão foi negada uma vez, pede novamente.
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      // Se o utilizador negou permanentemente, sugere que vá às configurações da app.
      await Geolocator.openAppSettings();
      return false;
    }

    // Retorna true apenas se a permissão for concedida.
    return permission == LocationPermission.whileInUse ||
           permission == LocationPermission.always;
  }

  /// Inicia o stream que ouve as mudanças de localização do dispositivo.
  void _startLocationStream() {
    // Cancela qualquer stream anterior para evitar múltiplos listeners.
    _positionStreamSubscription?.cancel();

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10, // Atualiza a cada 10 metros de movimento.
    );

    // Ouve o stream de posições.
    _positionStreamSubscription = Geolocator.getPositionStream(locationSettings: locationSettings)
        .listen((Position position) {
      // Quando uma nova posição é recebida, atualiza a variável...
      _currentLocation = LatLng(position.latitude, position.longitude);
      // ...e notifica todos os widgets que estão a "ouvir" este provider.
      notifyListeners();
    });
  }

  /// É uma boa prática cancelar o stream quando o provider já não for necessário
  /// para evitar "memory leaks".
  @override
  void dispose() {
    _positionStreamSubscription?.cancel();
    super.dispose();
  }
}
