import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:syt/requestRidePage/Ui/widgets/custom_markers_widgets.dart';

// =============================================================================
//  ROUTE API – Interface + implementação (DIP)
// =============================================================================
abstract class RouteApi {
  Future<List<LatLng>?> fetchRoute(LatLng origin, LatLng destination);
}

class TomTomRouteApi implements RouteApi {
  final String apiKey;
  const TomTomRouteApi({required this.apiKey});

  @override
  Future<List<LatLng>?> fetchRoute(LatLng o, LatLng d) async {
    if (apiKey.isEmpty) return null;
    final url = Uri.parse(
        'https://api.tomtom.com/routing/1/calculateRoute/${o.latitude},${o.longitude}:${d.latitude},${d.longitude}/json?key=$apiKey&routeType=fastest&routeRepresentation=polyline');
    try {
      final res = await http.get(url);
      if (res.statusCode != 200) return null;
      final pts = (json.decode(res.body)['routes'][0]['legs'][0]['points']
              as List)
          .map<LatLng>((p) => LatLng(p['latitude'], p['longitude']))
          .toList();
      return pts;
    } catch (_) {
      return null;
    }
  }
}

// =============================================================================
//  RIDE PROVIDER – unificado para RideRequest e TripPage
// =============================================================================
class RideProvider with ChangeNotifier {
  // --------------------------------------------------------------------------
  //  DEPENDÊNCIA (injeção de RouteApi)
  // --------------------------------------------------------------------------
  final RouteApi _routeApi;
  RideProvider({RouteApi? routeApi})
      : _routeApi =
            routeApi ?? TomTomRouteApi(apiKey: dotenv.env['TOMTOM_API_KEY'] ?? '');

  // --------------------------------------------------------------------------
  //  CONFIG
  // --------------------------------------------------------------------------
  static const double _movementThresholdMeters = 20.0;
  static const Duration _ttl = Duration(seconds: 3);

  // --------------------------------------------------------------------------
  //  STATE – RideRequest
  // --------------------------------------------------------------------------
  LatLng? originPosition;
  LatLng? destinationPosition;
  GoogleMapController? mapController;
  Set<Marker> markers = {};
  Set<Polyline> polylines = {};
  Set<Circle> circles = {};

  // cache origem→destino
  LatLng? _lastOrig;
  LatLng? _lastDest;
  List<LatLng>? _lastRoutePts;
  DateTime? _lastRouteTime;
  bool _fetchingOD = false;

  // watcher localização
  StreamSubscription<Position>? _locationWatcher;

  // TripPage rotas & cache
  List<LatLng> driverToPassenger = [];
  List<LatLng> passengerToDestination = [];
  LatLng? _lastOrigD2P, _lastDestD2P;
  List<LatLng>? _cacheD2P;
  DateTime? _lastD2PTime;
  LatLng? _lastOrigP2D, _lastDestP2D;
  List<LatLng>? _cacheP2D;
  DateTime? _lastP2DTime;

  // --------------------------------------------------------------------------
  //  UTIL
  // --------------------------------------------------------------------------
  bool _moved(LatLng? a, LatLng? b) {
    if (a == null || b == null) return true;
    return Geolocator.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude) >= _movementThresholdMeters;
  }

  double _dist(LatLng a, LatLng b) {
    const r = 6371000.0;
    final dLat = (b.latitude - a.latitude) * pi / 180;
    final dLon = (b.longitude - a.longitude) * pi / 180;
    final h = sin(dLat / 2) * sin(dLat / 2) +
        sin(dLon / 2) * sin(dLon / 2) *
            cos(a.latitude * pi / 180) * cos(b.latitude * pi / 180);
    return 2 * r * asin(sqrt(h));
  }

  // --------------------------------------------------------------------------
  //  LOCATION WATCHER
  // --------------------------------------------------------------------------
  bool startLocationWatcher({Function(LatLng)? onMove}) {
    if (_locationWatcher != null) return false;
    _locationWatcher = Geolocator.getPositionStream(
            locationSettings: LocationSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: _movementThresholdMeters.toInt()))
        .listen((pos) {
      originPosition = LatLng(pos.latitude, pos.longitude);
      _updateOriginDestRoute();
      onMove?.call(originPosition!);
    });
    return true;
  }

  void stopLocationWatcher() {
    _locationWatcher?.cancel();
    _locationWatcher = null;
  }

  // --------------------------------------------------------------------------
  //  RIDE REQUEST – origem → destino
  // --------------------------------------------------------------------------
  Future<void> initializeRoute(String? originAddr, String? destAddr) async {
    if (originPosition == null && originAddr != null) {
      originPosition = await _geocode(originAddr);
    }
    if (destinationPosition == null && destAddr != null) {
      destinationPosition = await _geocode(destAddr);
    }
    if (originPosition != null && destinationPosition != null) {
      await _updateMarkers();
      await _updateOriginDestRoute();
    }
  }

  Future<void> _updateOriginDestRoute() async {
    if (_fetchingOD || originPosition == null || destinationPosition == null) return;
    final movedO = _moved(_lastOrig, originPosition);
    final movedD = _moved(_lastDest, destinationPosition);
    final recent = _lastRouteTime != null && DateTime.now().difference(_lastRouteTime!) < _ttl;
    if (!movedO && !movedD && _lastRoutePts != null && recent) {
      _applyPolyline(_lastRoutePts!);
      return;
    }
    _fetchingOD = true;
    final pts = await _routeApi.fetchRoute(originPosition!, destinationPosition!);
    _fetchingOD = false;
    if (pts == null) return;
    _lastOrig = originPosition;
    _lastDest = destinationPosition;
    _lastRoutePts = pts;
    _lastRouteTime = DateTime.now();
    _applyPolyline(pts);
  }

  // --------------------------------------------------------------------------
  //  TRIP PAGE – rotas
  // --------------------------------------------------------------------------
  Future<void> getDriverToPassenger(LatLng driver, LatLng passenger) async {
    final same = _lastOrigD2P == driver && _lastDestD2P == passenger;
    final recent = _lastD2PTime != null && DateTime.now().difference(_lastD2PTime!) < _ttl;
    final moved = _lastOrigD2P == null || _dist(_lastOrigD2P!, driver) > _movementThresholdMeters || _dist(_lastDestD2P!, passenger) > _movementThresholdMeters;
    if (same && recent && !moved && _cacheD2P != null) {
      driverToPassenger = _cacheD2P!;
      notifyListeners();
      return;
    }
    final pts = await _routeApi.fetchRoute(driver, passenger);
    if (pts == null) return;
    driverToPassenger = pts;
    _cacheD2P = pts;
    _lastOrigD2P = driver;
    _lastDestD2P = passenger;
    _lastD2PTime = DateTime.now();
    notifyListeners();
  }

  Future<void> getPassengerToDest(LatLng driverNow, LatLng dest) async {
    final same = _lastOrigP2D == driverNow && _lastDestP2D == dest;
    final recent = _lastP2DTime != null && DateTime.now().difference(_lastP2DTime!) < _ttl;
    final moved = _lastOrigP2D == null || _dist(_lastOrigP2D!, driverNow) > _movementThresholdMeters || _dist(_lastDestP2D!, dest) > _movementThresholdMeters;
    if (same && recent && !moved && _cacheP2D != null) {
      passengerToDestination = _cacheP2D!;
      notifyListeners();
      return;
    }
    final pts = await _routeApi.fetchRoute(driverNow, dest);
    if (pts == null) return;
    passengerToDestination = pts;
    _cacheP2D = pts;
    _lastOrigP2D = driverNow;
    _lastDestP2D = dest;
    _lastP2DTime = DateTime.now();
    notifyListeners();
  }

  // --------------------------------------------------------------------------
  //  INTERNAL HELPERS
  // --------------------------------------------------------------------------
  Future<LatLng?> _geocode(String addr) async {
    try {
      final l = await locationFromAddress(addr);
      if (l.isNotEmpty) return LatLng(l.first.latitude, l.first.longitude);
    } catch (_) {}
    return null;
  }

  Future<void> _updateMarkers() async {
    markers.clear();
    circles.clear();
    markers.addAll(await CustomMarkersWidget(
      originPosition: originPosition,
      destinationPosition: destinationPosition,
    ).setCustomMarkers());
    notifyListeners();
  }

  void _applyPolyline(List<LatLng> pts) {
    polylines = {
      Polyline(
        polylineId: const PolylineId('route'),
        points: pts,
        color: Colors.blue,
        width: 5,
      ),
    };
    if (mapController != null && pts.isNotEmpty) {
      mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(
              pts.map((e) => e.latitude).reduce(min),
              pts.map((e) => e.longitude).reduce(min),
            ),
            northeast: LatLng(
              pts.map((e) => e.latitude).reduce(max),
              pts.map((e) => e.longitude).reduce(max),
            ),
          ),
          50,
        ),
      );
    }
    notifyListeners();
  }
    /// Era usado na RideRequestPage
Future<LatLng?> getCoordinatesFromAddress(String addr) => _geocode(addr);

/// Usado pelo botão “minha localização” e no init da tela
Future<void> initializeRealTimeLocation() async {
  try {
    final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
    originPosition = LatLng(pos.latitude, pos.longitude);
    mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(originPosition!, 15),
    );
    notifyListeners();
  } catch (_) {}
}

/// Mantém o nome antigo; internamente só atualiza marcadores + rota
Future<void> restoreMapState() async {
  if (originPosition == null || destinationPosition == null) {
    await _updateMarkers();
    return;
  }
  await _updateMarkers();
  await _updateOriginDestRoute();
}

/// Mesmo corpo do helper privado, mas acessível publicamente
Future<void> updateMarkersAndCircles() => _updateMarkers();

  // --------------------------------------------------------------------------
  //  DISPOSE
  // --------------------------------------------------------------------------
  void disposeProvider() {
    stopLocationWatcher();
    mapController = null;
    markers.clear();
    polylines.clear();
    circles.clear();
    driverToPassenger = [];
    passengerToDestination = [];
  }
}