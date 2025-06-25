import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class PermissionService {
  /// Solicita permissão de localização (foreground + background)
  Future<bool> requestLocationPermission() async {
    var status = await Permission.location.request();
    if (status.isGranted) {
      var backgroundStatus = await Permission.locationAlways.request();
      return backgroundStatus.isGranted;
    }
    return false;
  }

  /// Solicita permissão de contatos
  Future<bool> requestContactsPermission() async {
    var status = await Permission.contacts.request();
    return status.isGranted;
  }

  /// Verifica se a permissão de localização está habilitada
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  /// Obtém a posição atual do usuário
  Future<LatLng?> getCurrentPosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await Geolocator.openLocationSettings();
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return null;
        }
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      print("[PermissionService] Erro ao obter localização: $e");
      return null;
    }
  }

  /// Stream de atualizações de posição em tempo real
  Stream<LatLng> getPositionStream() {
    return Geolocator.getPositionStream().map(
      (pos) => LatLng(pos.latitude, pos.longitude),
    );
  }
}
