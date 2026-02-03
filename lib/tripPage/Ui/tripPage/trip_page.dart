import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/chat/Ui/chat.dart';
import 'package:syt/feature/chat/data/provider/trip_chat_provider.dart';
import 'package:syt/feature/chat/data/service/trip_chat_service.dart';
import 'package:syt/drawer/data/service/icon/photo_aws_manager.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/data/service/PassengerService.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/reviewTrips/Ui/review_page.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/routes_trip_page.dart';
import 'package:syt/tripPage/data/provider/cancel_ride.dart';
import 'package:syt/tripPage/data/provider/notifications.dart';
import 'package:syt/tripPage/data/provider/estimate_arrival.dart';

class TripPage extends StatefulWidget {
  final LatLng driverLocation;
  final LatLng passengerLocation;
  final LatLng passengerDestination;
  final String driverName;
  final int driverId;
  final String? code;
  final String? vehicleCategory;
  final int? travelId;
  final String? driverPhotoUrl;
  final bool isQueuedInitially;

  const TripPage({
    Key? key,
    required this.driverLocation,
    required this.passengerLocation,
    required this.passengerDestination,
    required this.driverName,
    required this.driverId,
    this.code,
    this.vehicleCategory,
    this.travelId,
    this.driverPhotoUrl,
    this.isQueuedInitially = false,
  }) : super(key: key);

  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> with TickerProviderStateMixin {
  String _estimatedArrivalTime = "A calcular...";

  late LatLng _currentDriverLocation;
  LatLng? _driverLocation;
  Set<Marker> _markers = {};
  Set<Circle> _circles = {};
  Set<Polyline> _polylines = {};

  BitmapDescriptor? _carIcon;
  GoogleMapController? _mapController;

  String _passengerStreet = "A carregar...";
  String _destinationStreet = "A carregar...";
  final dragCtrl = DraggableScrollableController();

  Timer? _locationTimer;
  Timer? _rideStatusTimer;

  int currentStep = 4;
  bool _autoCenter = true;
  
  AnimationController? _driverAnimationController;
  late AnimationController _blinkController;
  late Animation<double> _opacityAnimation;

  bool _driverIsNear = false;
  int _countdownSeconds = 120;
  Timer? _driverNearTimer;
  bool _canCancel = true;
  double _minDriverMovement = 20.0;

  // Sistema de espera extra (4 minutos)
  bool _isWaitingExtra = false;
  int _extraWaitSeconds = 240; // 4 minutos = 240 segundos
  Timer? _extraWaitTimer;

  String? _passengerCode;
  ImageProvider? _avatar;

  int? _travelId;

  DateTime? _requestCreatedAt;
  DateTime? _chatExpiresAt;

  late PassengerUnreadMessagesProvider _unreadProvider;
  late ChatProvider _chatProvider;

  bool _isQueued = false;

  @override
  void initState() {
    super.initState();

    _isQueued = widget.isQueuedInitially;

    _loadDriverAvatar();
    _currentDriverLocation = widget.driverLocation;
    _driverLocation = widget.driverLocation;

    _initializeCarIcon();
    _initializeCirclesAndRoutes();
    _fetchStreetNames();
    _startDriverPolling();

    // Otimizado: Animação mais rápida e suave para reduzir rebuilds
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500), // Reduzido de 3s para 1.5s
    )..repeat(reverse: true);

    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.5).animate(
      CurvedAnimation(
        parent: _blinkController,
        curve: Curves.easeInOut,
      ),
    );

    if (!_isQueued) {
      _drawFullRoute();
    }

    _travelId = widget.travelId;
    if (_travelId != null) {
      TripChatManager.travelId = _travelId!;
      _loadOrCreateRequestTimestamp(); // Carrega o timestamp quando travelId está disponível
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unreadProvider = Provider.of<PassengerUnreadMessagesProvider>(context, listen: false);
    _chatProvider = Provider.of<ChatProvider>(context, listen: false);

    if (_travelId != null) {
      _unreadProvider.userEnteredTripPage(_travelId!);
      _chatProvider.init(_travelId!);
    }
  }

  @override
  void dispose() {
    debugPrint("[TripPage - Passageiro] dispose() chamado.");
    _locationTimer?.cancel();
    _rideStatusTimer?.cancel();
    _driverNearTimer?.cancel();
    _extraWaitTimer?.cancel();
    _driverAnimationController?.dispose();
    _blinkController.dispose();
    _unreadProvider.userLeftTripPage();
    _chatProvider.dispose();
    super.dispose();
  }

  bool _hasDriverMovedByDistance(LatLng oldLocation, LatLng newLocation) {
    double distance = calculateDistance(oldLocation, newLocation);
    return distance >= _minDriverMovement;
  }

  Future<void> _initializeCarIcon() async {
    try {
      final ByteData data = await rootBundle.load('assets/car_icon.png');
      final Uint8List resizedData = await _resizeImage(
        Uint8List.view(data.buffer),
        width: 80,
      );
      if(mounted) {
        setState(() {
          _carIcon = BitmapDescriptor.fromBytes(resizedData);
        });
      }
    } catch (e) {
      debugPrint("[TripPage] Erro ao carregar ícone do carro: $e");
    }
  }

  Future<Uint8List> _resizeImage(Uint8List imageData, {int width = 100}) async {
    final codec = await instantiateImageCodec(imageData, targetWidth: width);
    final frame = await codec.getNextFrame();
    final byteData = await frame.image.toByteData(format: ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<void> _cancelRide() async {
    _locationTimer?.cancel();
    _rideStatusTimer?.cancel();

    try {
      await PassengerService.cancelSolicitation(
        initialLatitude: widget.passengerLocation.latitude,
        initialLongitude: widget.passengerLocation.longitude,
        finalLatitude: widget.passengerDestination.latitude,
        finalLongitude: widget.passengerDestination.longitude,
        maxDistance: 10000,
        travelIsCancelled: true,
        vehicleCategory: widget.vehicleCategory,
      );
    } catch (e) {
      debugPrint("Exceção ao cancelar a corrida: $e");
    } finally {
      if(mounted) {
         Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
          (route) => false,
        );
      }
    }
  }

  void _initializeCirclesAndRoutes() {
    if(mounted) {
      setState(() {
        _circles.add(
          Circle(
            circleId: const CircleId('passenger_circle'),
            center: widget.passengerLocation,
            radius: 30,
            fillColor: Colors.blue.withOpacity(1),
            strokeColor: Colors.blue,
            strokeWidth: 2,
          ),
        );
        _circles.add(
          Circle(
            circleId: const CircleId('destination_circle'),
            center: widget.passengerDestination,
            radius: 30,
            fillColor: Colors.orange.withOpacity(1),
            strokeColor: Colors.orange,
            strokeWidth: 2,
          ),
        );
      });
    }
  }

  Future<void> _drawFullRoute() async {
    if (_isQueued || !mounted) {
      setState(() => _polylines.clear());
      return;
    }

    try {
      final routeProvider = context.read<RideProvider>();
      if(!mounted) return;
      setState(() => _polylines.clear());

      if (currentStep == 4) {
        await routeProvider.getDriverToPassenger(
          _driverLocation ?? widget.driverLocation,
          widget.passengerLocation,
        );
        if (mounted && routeProvider.driverToPassenger.isNotEmpty) {
          setState(() {
            _polylines.add(
              Polyline(
                polylineId: const PolylineId('driverToPassenger'),
                points: routeProvider.driverToPassenger,
                width: 5,
                color: const Color(0xFF0a488c),
              ),
            );
          });
        }
      } else if (currentStep == 5) {
        await routeProvider.getPassengerToDest(
          _driverLocation ?? widget.driverLocation,
          widget.passengerDestination,
        );
        if (mounted && routeProvider.passengerToDestination.isNotEmpty) {
          setState(() {
            _polylines.add(
              Polyline(
                polylineId: const PolylineId('passengerToDestination'),
                points: routeProvider.passengerToDestination,
                width: 5,
                color: const Color(0xFF00b0f0),
              ),
            );
          });
        }
      }
    } catch (e) {
      debugPrint('[TripPage] Erro ao desenhar rota: $e');
    }
  }

  Future<void> _fetchStreetNames() async {
    try {
      final passengerPlacemarks = await placemarkFromCoordinates(
        widget.passengerLocation.latitude,
        widget.passengerLocation.longitude,
      );
      if (mounted && passengerPlacemarks.isNotEmpty) {
        final placemark = passengerPlacemarks.first;
        setState(() => _passengerStreet = "${placemark.street ?? 'Rua desconhecida'}, ${placemark.subThoroughfare ?? ''}");
      }
      final destinationPlacemarks = await placemarkFromCoordinates(
        widget.passengerDestination.latitude,
        widget.passengerDestination.longitude,
      );
      if (mounted && destinationPlacemarks.isNotEmpty) {
        final placemark = destinationPlacemarks.first;
        setState(() => _destinationStreet = "${placemark.street ?? 'Rua desconhecida'}, ${placemark.subThoroughfare ?? ''}");
      }
    } catch (e) {
      debugPrint("[TripPage] Erro ao buscar nomes das ruas: $e");
    }
  }
  
  LatLng? _lastRouteOrigin;

  void _startDriverPolling() {
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted) {
        _locationTimer?.cancel();
        return;
      }

      try {
        final statusResponse = await PassengerService.checkIfPassengerIsOnTravel();
        if (!mounted) return;

        if (statusResponse['in_trip'] != true) {
          _locationTimer?.cancel();
          final bool travelFinished = statusResponse['travel_is_finished'] == true;

          if (travelFinished && _travelId != null) {
            // Marca que devemos mostrar a tela de avaliação UMA VEZ
            final box = await Hive.openBox('review_prompts_shown');
            await box.put('travel_$_travelId', false); // Reseta para mostrar novamente

            Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => ReviewPage(travelId: _travelId!)), (route) => false);
          } else {
            Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const PassengerHomeScreen()), (route) => false);
          }
          return;
        }

        final response = await PassengerService.requestTravel(
          initialLatitude: widget.passengerLocation.latitude,
          initialLongitude: widget.passengerLocation.longitude,
          finalLatitude: widget.passengerDestination.latitude,
          finalLongitude: widget.passengerDestination.longitude,
          maxDistance: 10000,
          vehicleCategory: widget.vehicleCategory,
        );
        
        if (!mounted) return;

        final passengerData = response['passenger'] ?? response['driver_status']?['passenger'];
        final driverData = response['driver_status'] ?? passengerData?['driver'];

        if (passengerData == null) return;

        // Otimização: Verifica se precisa atualizar antes de chamar setState
        bool needsUpdate = false;

        final bool isNowQueued = passengerData['queued'] ?? false;
        if (_isQueued != isNowQueued) {
          _isQueued = isNowQueued;
          if (!isNowQueued) _drawFullRoute();
          needsUpdate = true;
        }

        if (_travelId == null) {
          final idFromResponse = passengerData['travel_id'] ?? response['travel_id'];
          if (idFromResponse != null) {
            _travelId = idFromResponse as int;
            TripChatManager.travelId = _travelId!;
            _chatProvider.init(_travelId!);
            _loadOrCreateRequestTimestamp();
            needsUpdate = true;
          }
        }

        if (passengerData['code'] != null && _passengerCode != passengerData['code'].toString()) {
          _passengerCode = passengerData['code'].toString();
          needsUpdate = true;
        }

        if (passengerData['passenger_was_picked_up'] == true && currentStep < 5) {
          currentStep = 5;
          needsUpdate = true;
        }

        if (driverData != null) {
          final newLoc = LatLng(driverData['latitude'], driverData['longitude']);
          if (_driverLocation == null || _hasDriverMovedByDistance(_driverLocation!, newLoc)) {
            _driverLocation = newLoc;
            _updateDriverMarker();
            _updateEstimatedArrivalTime();
            if (_lastRouteOrigin == null || calculateDistance(_lastRouteOrigin!, newLoc) >= 20) {
              _lastRouteOrigin = newLoc;
              _drawFullRoute();
            }
            needsUpdate = true;
          }
          _checkDriverDistance(newLoc, widget.passengerLocation);
        }

        // Só chama setState se algo realmente mudou
        if (mounted && needsUpdate) {
          setState(() {});
        }
      } catch (e) {
        if (e.toString().contains('Token JWT não encontrado')) {
          debugPrint("[TripPage] Fomos deslogados. A parar o polling.");
          _locationTimer?.cancel();
        } else {
          debugPrint('[TripPage] Erro de rede durante o polling, a tentar novamente em 5s: $e');
        }
      }
    });
  }
  



  
  void _checkDriverDistance(LatLng driverLoc, LatLng passengerLoc) {
    const double proximityThreshold = 100.0;
    double distance = calculateDistance(passengerLoc, driverLoc);
    debugPrint("Distância entre motorista e passageiro: ${distance.toStringAsFixed(1)} metros");

    if (distance <= proximityThreshold && !_driverIsNear) {
      setState(() => _driverIsNear = true);
      _startDriverNearCountdown();
      Provider.of<NotificationProvider>(context, listen: false).showDriverNotification();
    } else if (distance > proximityThreshold && _driverIsNear) {
      setState(() => _driverIsNear = false);
      _resetDriverNearCountdown();
    }
  }

  void _updateDriverMarker() {
    if(!mounted || _driverLocation == null) return;
    setState(() {
      _markers.removeWhere((m) => m.markerId.value == 'driver_marker');
      _markers.add(
        Marker(
          markerId: const MarkerId('driver_marker'),
          position: _driverLocation!,
          icon: _carIcon ?? BitmapDescriptor.defaultMarker,
        ),
      );
      if (_autoCenter && _mapController != null) {
        _mapController!.animateCamera(CameraUpdate.newLatLng(_driverLocation!));
      }
    });
  }

  double calculateDistance(LatLng start, LatLng end) {
    const double earthRadius = 6371000;
    final double dLat = (end.latitude - start.latitude) * (pi / 180);
    final double dLon = (end.longitude - start.longitude) * (pi / 180);
    final double a = sin(dLat / 2) * sin(dLat / 2) + cos(start.latitude * (pi / 180)) * cos(end.latitude * (pi / 180)) * sin(dLon / 2) * sin(dLon / 2);
    return earthRadius * (2 * atan2(sqrt(a), sqrt(1 - a)));
  }

  Future<void> _updateEstimatedArrivalTime() async {
    if(!mounted || _driverLocation == null) return;
    final provider = Provider.of<EstimatedArrivalProvider>(context, listen: false);

    if (currentStep == 4) {
      await provider.fetchEstimatedArrivalTime(_driverLocation!, widget.passengerLocation);
    } else if (currentStep == 5) {
      await provider.fetchEstimatedArrivalTime(_driverLocation!, widget.passengerDestination);
    }
  }

  void _startDriverNearCountdown() {
    _driverNearTimer?.cancel();
    if(!mounted) return;
    setState(() => _countdownSeconds = 120);
    _driverNearTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if(!mounted) { t.cancel(); return; }
      if (_countdownSeconds > 0) {
        setState(() => _countdownSeconds--);
      } else {
        t.cancel();
        setState(() {});
      }
    });
  }

  void _resetDriverNearCountdown() {
    _driverNearTimer?.cancel();
    _driverNearTimer = null;
    if(mounted) setState(() => _countdownSeconds = 0);
  }

  // Inicia a espera extra de 4 minutos
  void _startExtraWait() {
    _extraWaitTimer?.cancel();
    if (!mounted) return;

    setState(() {
      _isWaitingExtra = true;
      _extraWaitSeconds = 240; // 4 minutos
    });

    _extraWaitTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_extraWaitSeconds > 0) {
        setState(() => _extraWaitSeconds--);
      } else {
        // Tempo esgotado - cancela a viagem SEM TAXA
        timer.cancel();
        _cancelRideWithoutFee();
      }
    });

    debugPrint('[TripPage] 🕐 Espera extra de 4 minutos iniciada');
  }

  // Para a espera extra
  void _stopExtraWait() {
    _extraWaitTimer?.cancel();
    _extraWaitTimer = null;
    if (mounted) {
      setState(() {
        _isWaitingExtra = false;
        _extraWaitSeconds = 240;
      });
    }
    debugPrint('[TripPage] ⏹️ Espera extra cancelada pelo usuário');
  }

  // Cancela a viagem sem cobrança de taxa (após espera extra)
  Future<void> _cancelRideWithoutFee() async {
    _locationTimer?.cancel();
    _rideStatusTimer?.cancel();
    _extraWaitTimer?.cancel();

    try {
      await PassengerService.cancelSolicitation(
        initialLatitude: widget.passengerLocation.latitude,
        initialLongitude: widget.passengerLocation.longitude,
        finalLatitude: widget.passengerDestination.latitude,
        finalLongitude: widget.passengerDestination.longitude,
        maxDistance: 10000,
        travelIsCancelled: true,
        vehicleCategory: widget.vehicleCategory,
      );

      debugPrint('[TripPage] ✅ Viagem cancelada SEM TAXA após espera extra');

      // Mostra mensagem de sucesso
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Viagem cancelada sem custos após espera.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint("[TripPage] ❌ Exceção ao cancelar a corrida: $e");
    } finally {
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
          (route) => false,
        );
      }
    }
  }

  Future<void> _loadOrCreateRequestTimestamp() async {
    if (_travelId == null) {
      debugPrint('[TripPage] ⚠️ Tentando carregar timestamp sem travelId');
      return;
    }

    final box = await Hive.openBox('trip_request_timestamps');

    // Se já existe um timestamp salvo para esta viagem, usa ele
    final saved = box.get('travel_${_travelId}_created_at');
    if (saved != null) {
      _requestCreatedAt = DateTime.parse(saved as String);
      debugPrint('[TripPage] ✅ Timestamp recuperado: $_requestCreatedAt para travel_id: $_travelId');
      if (mounted) setState(() {}); // Força rebuild para atualizar UI
      return;
    }

    // Senão, cria um novo timestamp e salva imediatamente
    _requestCreatedAt = DateTime.now();
    await box.put('travel_${_travelId}_created_at', _requestCreatedAt!.toIso8601String());
    debugPrint('[TripPage] 🆕 Novo timestamp criado e salvo: $_requestCreatedAt para travel_id: $_travelId');
    if (mounted) setState(() {}); // Força rebuild para atualizar UI
  }

  Future<void> _saveRequestTimestamp() async {
    if (_travelId == null || _requestCreatedAt == null) return;

    final box = await Hive.openBox('trip_request_timestamps');
    await box.put('travel_${_travelId}_created_at', _requestCreatedAt!.toIso8601String());
    debugPrint('[TripPage] 💾 Timestamp salvo: $_requestCreatedAt para travel_id: $_travelId');
  }

  Future<void> _loadDriverAvatar() async {
    final url = widget.driverPhotoUrl;
    if (url == null || url.isEmpty) return;
    final img = await UserPhotoService.fetchAndCacheDriverPhoto(url);
    if (img != null && mounted) setState(() => _avatar = img);
  }
  
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return WillPopScope(
      onWillPop: () async => false,
      child: Scaffold(
        resizeToAvoidBottomInset: false, // Evita resize quando teclado abre
        body: Stack(
          children: [
            RepaintBoundary(
              child: GoogleMap(
                initialCameraPosition: CameraPosition(target: widget.passengerLocation, zoom: 15),
                onMapCreated: (controller) {
                  _mapController = controller;
                  if (_driverLocation != null) _updateDriverMarker();
                },
                onCameraMoveStarted: () { if(mounted) setState(() => _autoCenter = false); },
                myLocationEnabled: true,
                markers: _markers,
                circles: _circles,
                polylines: _polylines,
              ),
            ),
            Positioned(bottom: 0, left: 0, right: 0, child: _buildBottomContainer(size)),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomContainer(Size size) {
    return RepaintBoundary(
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: size.width * 0.04, vertical: size.height * 0.02),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -2))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Indicadores de progresso - otimizado
            RepaintBoundary(
              child: _StepIndicators(
                currentStep: currentStep,
                opacityAnimation: _opacityAnimation,
                size: size,
              ),
            ),
          SizedBox(height: size.height * 0.02),
          
          if (_isQueued)
            _buildQueuedStatusWidget(size)
          else
            _buildNormalStatusWidget(size),

          SizedBox(height: size.height * 0.01),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
Container(
                width: size.width * 0.16, // radius * 2
                height: size.width * 0.16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color.fromARGB(255, 255, 255, 255),
                  image: _avatar != null
                      ? DecorationImage(
                          fit: BoxFit.contain, // Garante que a imagem caiba toda
                          image: _avatar!,
                        )
                      : null,
                ),
                child: _avatar == null
                    ? const Icon(Icons.person, color: Colors.white, size: 40)
                    : null,
              ),              SizedBox(width: size.width * 0.04),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.driverName, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: size.width * 0.045, fontWeight: FontWeight.bold)),
                    Text("5.00⭐", style: TextStyle(fontSize: size.width * 0.035, color: Colors.grey)),
                  ],
                ),
              ),
              _buildSpeedDialMenu(size),
            ],
          ),
          SizedBox(height: size.height * 0.02),
          Padding(
            padding: const EdgeInsets.only(left: 8.0, right: 8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [const Icon(Icons.circle, color: Colors.blue, size: 16), SizedBox(width: size.width * 0.02), Expanded(child: Text(_passengerStreet, style: TextStyle(fontSize: size.width * 0.035), overflow: TextOverflow.ellipsis))]),
                SizedBox(height: size.height * 0.01),
                Row(children: [const Icon(Icons.circle, color: Colors.orange, size: 16), SizedBox(width: size.width * 0.02), Expanded(child: Text(_destinationStreet, style: TextStyle(fontSize: size.width * 0.035), overflow: TextOverflow.ellipsis))]),
              ],
            ),
          ),
        ],
      ),
        ),
    );
  }

  Widget _buildQueuedStatusWidget(Size size) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        children: [
          Text(
            "O seu motorista está a caminho!",
            style: TextStyle(fontSize: size.width * 0.04, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
          ),
          const SizedBox(height: 4),
          Text(
            "Ele está a finalizar uma corrida próxima.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.blueGrey.shade700, fontSize: size.width * 0.035),
          ),
          const SizedBox(height: 8),
          // Otimizado: Selector só reconstrói quando estimatedTime muda
          Selector<EstimatedArrivalProvider, String>(
            selector: (_, provider) => provider.estimatedTime,
            builder: (context, estimatedTime, child) {
              return Text(
                "Chegada prevista: $estimatedTime",
                style: TextStyle(
                  color: Colors.blueGrey.shade900,
                  fontSize: size.width * 0.038,
                  fontWeight: FontWeight.bold,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNormalStatusWidget(Size size) {
    final isDriverArriving = (currentStep == 4);
    final isTripStarted = (currentStep == 5);
    return Padding(
      padding: const EdgeInsets.only(left: 8, right: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isDriverArriving ? "Aguarde o motorista chegar" : isTripStarted ? "Corrida iniciada" : "A aguardar motorista",
                style: TextStyle(fontSize: size.width * 0.035, fontWeight: FontWeight.bold, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              if (isDriverArriving || isTripStarted)
                Selector<EstimatedArrivalProvider, String>(
                  selector: (_, provider) => provider.estimatedTime,
                  builder: (context, estimatedTime, child) => Text(
                    "Chegada: $estimatedTime",
                    style: TextStyle(fontSize: size.width * 0.035, fontWeight: FontWeight.w500, color: Colors.blueGrey),
                  ),
                ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text("Syt-Code", style: TextStyle(fontSize: size.width * 0.03, fontWeight: FontWeight.w500, color: Colors.grey)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF0a488c), width: 2),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4, offset: const Offset(0, 2))],
                ),
                child: Text(
                  (_passengerCode ?? widget.code ?? "").split('').join(' '),
                  style: TextStyle(fontSize: size.width * 0.05, fontWeight: FontWeight.bold, color: const Color(0xFF0a488c), letterSpacing: 2),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  SpeedDialChild _buildCancelButton() {
    // Se está aguardando os 4 minutos extras, mostra contador
    if (_isWaitingExtra) {
      return SpeedDialChild(
        child: const Icon(Icons.hourglass_empty, color: Colors.white),
        backgroundColor: Colors.orange,
        label: 'Aguardando ${_extraWaitSeconds}s',
        onTap: () async {
          // Permite cancelar a espera e voltar ao menu de cancelamento
          final cancel = await showDialog<bool>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Cancelar espera?'),
              content: const Text('Deseja cancelar a espera e voltar ao menu de cancelamento?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Não'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Sim', style: TextStyle(color: Color(0xFFc62828))),
                ),
              ],
            ),
          );
          if (cancel == true) {
            _stopExtraWait();
          }
        },
      );
    }

    // Se o motorista está perto e o countdown não acabou, mostra bloqueado
    if (_driverIsNear && _countdownSeconds > 0) {
      return SpeedDialChild(
        child: const Icon(Icons.cancel, color: Colors.white),
        backgroundColor: Colors.grey,
        label: 'Aguarde $_countdownSeconds s',
        onTap: null,
      );
    }

    // Botão de cancelar normal (disponível)
    return SpeedDialChild(
      child: const Icon(Icons.cancel, color: Colors.white),
      backgroundColor: const Color.fromARGB(255, 156, 42, 42),
      label: 'Cancelar Corrida',
      onTap: () async {
        // Se o timestamp ainda não foi carregado, usa DateTime.now() como fallback
        final createdAt = _requestCreatedAt ?? DateTime.now();
        debugPrint('[TripPage] Cancelamento solicitado. Timestamp usado: $createdAt (isNull: ${_requestCreatedAt == null})');

        final result = await CancelRideDialog.show(context: context, createdAt: createdAt);

        if (result['confirmed'] == true) {
          // Usuário confirmou o cancelamento
          _cancelRide();
        } else if (result['waitExtra'] == true) {
          // Usuário escolheu esperar 4 minutos extras
          _startExtraWait();
        }
      },
    );
  }

  Widget _buildSpeedDialMenu(Size size) {
    final responsiveOffset = size.width * 0.01;

    // Otimizado: Selector só reconstrói quando o contador de mensagens não lidas muda
    return Selector<PassengerUnreadMessagesProvider, int>(
      selector: (_, provider) => _travelId == null ? 0 : provider.getUnreadCountForTravel(_travelId!),
      builder: (context, unreadMessagesForThisTrip, child) {
        return Container(
      alignment: Alignment.center,
      width: size.width * 0.15,
      margin: EdgeInsets.only(right: size.width * 0.01),
      child: SpeedDial(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Center(child: Icon(Icons.menu)),
            if (unreadMessagesForThisTrip > 0)
              Positioned(
                top: -responsiveOffset, right: -responsiveOffset,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  child: Text('$unreadMessagesForThisTrip', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                ),
              ),
          ],
        ),
        activeIcon: Icons.close,
        iconTheme: const IconThemeData(color: Colors.white, size: 24),
        activeBackgroundColor: const Color(0xFF0a488c),
        buttonSize: const Size(52, 52),
        childrenButtonSize: const Size(48, 48),
        backgroundColor: const Color(0xFF0a488c),
        foregroundColor: Colors.white,
        overlayColor: const Color.fromARGB(255, 255, 255, 255),
        overlayOpacity: 0.4,
        direction: SpeedDialDirection.up,
        children: [
          SpeedDialChild(child: const Icon(Icons.info, color: Colors.white), backgroundColor: const Color(0xFF0770B2), label: 'Ver dados do motorista', onTap: () => showDialog(context: context, builder: (_) => AlertDialog(title: const Text('Dados do Motorista'), content: Text('Nome: ${widget.driverName}\nID: ${widget.driverId}'), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))]))),
          SpeedDialChild(child: const Icon(Icons.map, color: Colors.white), backgroundColor: const Color(0xFF00b0f0), label: 'Ver rota', onTap: () => debugPrint('Ver rota clicado')),
          SpeedDialChild(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Center(child: Icon(Icons.chat, color: Colors.white)),
                if (unreadMessagesForThisTrip > 0)
                  Positioned(
                    top: -responsiveOffset, right: -responsiveOffset,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                      child: Text('$unreadMessagesForThisTrip', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                    ),
                  ),
              ],
            ),
            backgroundColor: const Color(0xFF6C63FF),
            label: 'Chat',
            onTap: () {
              if (_travelId == null) return;
              _unreadProvider.chatSheetOpenedForTrip(_travelId!);
              showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (_) => DraggableScrollableSheet(controller: dragCtrl, initialChildSize: 0.75, minChildSize: 0.75, maxChildSize: 0.95, expand: false, builder: (_, scrollCtrl) => ChatBottomSheet(scrollController: scrollCtrl, travelId: _travelId!, dragController: dragCtrl))).whenComplete(() => _unreadProvider.chatSheetClosed());
            },
          ),
          SpeedDialChild(child: const Icon(Icons.support_agent, color: Colors.white), backgroundColor: const Color(0xFF4dd0e1), label: 'Emergência', onTap: () => debugPrint('Emergência acionada')),
          // Regra 3: Só permite cancelar se currentStep != 5 (antes de entregar o PIN)
          if (currentStep == 4) _buildCancelButton(),
        ],
      ),
        );
      },
    );
  }
}

// Widget otimizado para indicadores de progresso
class _StepIndicators extends StatelessWidget {
  final int currentStep;
  final Animation<double> opacityAnimation;
  final Size size;

  const _StepIndicators({
    required this.currentStep,
    required this.opacityAnimation,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(5, (index) {
        final Color baseColor = index < currentStep ? Colors.blue : Colors.grey[300]!;
        Widget indicator = Container(
          height: size.height * 0.0065,
          width: size.width * 0.16,
          decoration: BoxDecoration(
            color: baseColor,
            borderRadius: BorderRadius.circular(2),
          ),
        );

        if (index == currentStep - 1) {
          indicator = FadeTransition(
            opacity: opacityAnimation,
            child: indicator,
          );
        }

        return indicator;
      }),
    );
  }
}