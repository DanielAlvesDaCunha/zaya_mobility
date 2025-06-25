import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationProvider {
  Future<bool> initializeLocationTracking() async {
    try {
      bool locationGranted = await _checkAndRequestLocationPermission();
      return locationGranted;
    } catch (e) {
      // Erro silencioso
      return false;
    }
  }

  Future<bool> _checkAndRequestLocationPermission() async {
    bool isServiceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!isServiceEnabled) {
      await Geolocator.openLocationSettings();
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return false;
    }

    return permission == LocationPermission.whileInUse ||
           permission == LocationPermission.always;
  }
}
