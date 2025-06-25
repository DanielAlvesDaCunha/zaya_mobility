// lib/location_provider.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class AnimateCamera extends ChangeNotifier {
  LatLng? _current;
  StreamSubscription<Position>? _sub;

  LatLng? get current => _current;

  Future<void> start() async {
    // já assume que a permissão está OK
    _current = null;
    _sub?.cancel();

    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    _sub = Geolocator.getPositionStream(locationSettings: settings)
        .listen((p) {
      _current = LatLng(p.latitude, p.longitude);
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
