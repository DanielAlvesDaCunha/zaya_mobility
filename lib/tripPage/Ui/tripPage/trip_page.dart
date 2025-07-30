import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:syt/feature/chat/Ui/chat.dart';
import 'package:syt/feature/chat/data/provider/trip_chat_provider.dart';
import 'package:syt/feature/chat/data/service/trip_chat_service.dart';
import 'package:syt/drawer/data/service/icon/photo_aws_manager.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/data/service/PassengerService.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/reviewTrips/Ui/review_page.dart';
import 'package:syt/tripPage/Ui/tripPage/tween.dart';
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
  }) : super(key: key);

  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> with TickerProviderStateMixin {
  String _estimatedArrivalTime = "Calculando...";

  late LatLng _currentDriverLocation;
  LatLng? _driverLocation;
  Set<Marker> _markers = {};
  Set<Circle> _circles = {};
  Set<Polyline> _polylines = {};

  BitmapDescriptor? _carIcon;
  GoogleMapController? _mapController;

  String _passengerStreet = "Carregando...";
  String _destinationStreet = "Carregando...";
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

  String? _passengerCode;
  ImageProvider? _avatar;

  int? _travelId;

  late final DateTime _openedAt;
  DateTime? _chatExpiresAt;
  
  // Provedores salvos para uso seguro no dispose
  late PassengerUnreadMessagesProvider _unreadProvider;
  late ChatProvider _chatProvider;

  @override
  void initState() {
    super.initState();
    _loadDriverAvatar();
    _currentDriverLocation = widget.driverLocation;
    _driverLocation = widget.driverLocation;
    _openedAt = DateTime.now();

    _initializeCarIcon();
    _initializeCirclesAndRoutes();
    _fetchStreetNames();
    _startDriverPolling();

    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.4).animate(
      CurvedAnimation(
        parent: _blinkController,
        curve: Curves.easeInOut,
      ),
    );

    _drawFullRoute();

    _travelId = widget.travelId;
    if (_travelId != null) {
      TripChatManager.travelId = _travelId!;
      // A inicialização dos providers será feita no didChangeDependencies
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Inicializa os providers aqui para garantir que o contexto é válido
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

    // ✅ CORREÇÃO: Cancela todos os timers para evitar o erro "setState() called after dispose()"
    _locationTimer?.cancel();
    _rideStatusTimer?.cancel();
    _driverNearTimer?.cancel();
    _driverAnimationController?.dispose();
    _blinkController.dispose();

    // Usa as referências salvas dos providers, que é mais seguro.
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
      final response = await PassengerService.cancelSolicitation(
        initialLatitude: widget.passengerLocation.latitude,
        initialLongitude: widget.passengerLocation.longitude,
        finalLatitude: widget.passengerDestination.latitude,
        finalLongitude: widget.passengerDestination.longitude,
        maxDistance: 10000,
        travelIsCancelled: true,
        vehicleCategory: widget.vehicleCategory,
      );

      debugPrint("Resposta do cancelamento: $response");
      
      if(mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint("Exceção ao cancelar a corrida: $e");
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
                color: const Color(0xFF0a488c), // azul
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
                color: const Color(0xFF00b0f0), // ciano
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
        setState(() {
          _passengerStreet =
              "${placemark.street ?? 'Rua desconhecida'}, ${placemark.subThoroughfare ?? ''}";
        });
      }
      final destinationPlacemarks = await placemarkFromCoordinates(
        widget.passengerDestination.latitude,
        widget.passengerDestination.longitude,
      );
      if (mounted && destinationPlacemarks.isNotEmpty) {
        final placemark = destinationPlacemarks.first;
        setState(() {
          _destinationStreet =
              "${placemark.street ?? 'Rua desconhecida'}, ${placemark.subThoroughfare ?? ''}";
        });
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
        // ✅ CORREÇÃO: A verificação de status agora está dentro de um try-catch.
        // Se houver um erro de rede aqui, ele será capturado e não fará nada,
        // simplesmente tentará de novo no próximo ciclo do timer.
        final statusResponse = await PassengerService.checkIfPassengerIsOnTravel();

        if (!mounted) return;

        // A corrida só termina se a API explicitamente disser que não está em viagem.
        if (statusResponse != null && statusResponse['in_trip'] != true) {
          _locationTimer?.cancel();
          if (mounted) {
            final bool travelFinished = statusResponse['travel_is_finished'] == true;
            if (travelFinished && _travelId != null) {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => ReviewPage(travelId: _travelId!)),
                (route) => false,
              );
            } else {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
                (route) => false,
              );
            }
          }
          return;
        }

        // Se a corrida ainda está ativa, continua a buscar os detalhes.
        final response = await PassengerService.requestTravel(
          initialLatitude: widget.passengerLocation.latitude,
          initialLongitude: widget.passengerLocation.longitude,
          finalLatitude: widget.passengerDestination.latitude,
          finalLongitude: widget.passengerDestination.longitude,
          maxDistance: 10000,
          vehicleCategory: widget.vehicleCategory,
        );
        
        if (!mounted) return;

        final passenger = response['passenger'];
        if (passenger == null) return;

        if (mounted) {
          setState(() {
            if (_travelId == null) {
              final idFromPassenger = passenger['travel_id'] ?? response['travel_id'];
              if (idFromPassenger != null) {
                _travelId = idFromPassenger as int;
                TripChatManager.travelId = _travelId!;
                _chatProvider.init(_travelId!);
              }
            }
            if (passenger['code'] != null) {
              _passengerCode = passenger['code'].toString();
            }
            if (passenger['passenger_was_picked_up'] == true && currentStep < 5) {
              currentStep = 5;
            }
            final driver = passenger['driver'];
            if (driver != null) {
              final newLoc = LatLng(driver['latitude'], driver['longitude']);
              if (_driverLocation == null || _hasDriverMovedByDistance(_driverLocation!, newLoc)) {
                _driverLocation = newLoc;
                _updateDriverMarker();
                _updateEstimatedArrivalTime();
                if (_lastRouteOrigin == null || calculateDistance(_lastRouteOrigin!, newLoc) >= 20) {
                  _lastRouteOrigin = newLoc;
                  _drawFullRoute();
                }
              }
              _checkDriverDistance(newLoc, widget.passengerLocation);
            }
          });
        }
      } catch (e) {
        // Se o erro for de autenticação, desloga.
        if (e.toString().contains('Token JWT não encontrado')) {
          debugPrint("[TripPage] Fomos deslogados. A parar o polling.");
          _locationTimer?.cancel();
        } else {
          // Para qualquer outro erro (como falha de rede), apenas imprime o log e tenta de novo.
          debugPrint('[TripPage] Erro de rede durante o polling, tentando novamente em 5s: $e');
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
    const double earthRadius = 6371000; // metros
    final double dLat = (end.latitude - start.latitude) * (pi / 180);
    final double dLon = (end.longitude - start.longitude) * (pi / 180);
    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(start.latitude * (pi / 180)) *
            cos(end.latitude * (pi / 180)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  Future<void> _updateEstimatedArrivalTime() async {
    if(!mounted || _driverLocation == null) return;
    final provider = Provider.of<EstimatedArrivalProvider>(context, listen: false);

    if (currentStep == 4) {
      await provider.fetchEstimatedArrivalTime(
        _driverLocation!,
        widget.passengerLocation,
      );
    } else if (currentStep == 5) {
      await provider.fetchEstimatedArrivalTime(
        _driverLocation!,
        widget.passengerDestination,
      );
    }
  }

  void _startDriverNearCountdown() {
    _driverNearTimer?.cancel();
    if(!mounted) return;
    setState(() {
      _countdownSeconds = 120;
    });

    _driverNearTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if(!mounted) {
        t.cancel();
        return;
      }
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
    if(mounted) {
      setState(() => _countdownSeconds = 0);
    }
  }

  Future<void> _loadDriverAvatar() async {
    final url = widget.driverPhotoUrl;
    if (url == null || url.isEmpty) return;
    final img = await UserPhotoService.fetchAndCacheDriverPhoto(url);
    if (img != null && mounted) {
      setState(() => _avatar = img);
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    
    return WillPopScope(
      onWillPop: () async => false,
      child: Builder(
        builder: (BuildContext innerContext) {
          final size = MediaQuery.of(innerContext).size;
          return Scaffold(
            body: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: widget.passengerLocation,
                    zoom: 15,
                  ),
                  onMapCreated: (controller) {
                    _mapController = controller;
                    if (_driverLocation != null) _updateDriverMarker();
                  },
                  onCameraMoveStarted: () {
                    if(mounted) setState(() => _autoCenter = false);
                  },
                  myLocationEnabled: true,
                  markers: _markers,
                  circles: _circles,
                  polylines: _polylines,
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: _buildBottomContainer(size),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBottomContainer(Size size) {
    final isDriverArriving = (currentStep == 4);
    final isTripStarted = (currentStep == 5);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size.width * 0.04,
        vertical: size.height * 0.02,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(5, (index) {
              final Color baseColor =
                  index < currentStep ? Colors.blue : Colors.grey[300]!;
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
                  opacity: _opacityAnimation,
                  child: indicator,
                );
              }
              return indicator;
            }),
          ),
          SizedBox(height: size.height * 0.02),
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isDriverArriving
                          ? "Espere o motorista chegar"
                          : isTripStarted
                              ? "Corrida iniciada"
                              : "Aguardando motorista",
                      style: TextStyle(
                        fontSize: size.width * 0.035,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),
                    SizedBox(height: 4),
                    if (isDriverArriving || isTripStarted)
                      Consumer<EstimatedArrivalProvider>(
                        builder: (context, arrivalProvider, child) {
                          return Text(
                            "Chegada: ${arrivalProvider.estimatedTime}",
                            style: TextStyle(
                              fontSize: size.width * 0.035,
                              fontWeight: FontWeight.w500,
                              color: Colors.blueGrey,
                            ),
                          );
                        },
                      ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      "Syt-Code",
                      style: TextStyle(
                        fontSize: size.width * 0.03,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFF0a488c),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        (_passengerCode ?? widget.code ?? "")
                            .split('')
                            .join(' '),
                        style: TextStyle(
                          fontSize: size.width * 0.05,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0a488c),
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: size.height * 0.01),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: size.width * 0.08,
                backgroundColor: const Color(0xFF0a488c),
                backgroundImage: _avatar,
                child: _avatar == null
                    ? const Icon(Icons.person, color: Colors.white, size: 40)
                    : null,
              ),
              SizedBox(width: size.width * 0.04),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.driverName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: size.width * 0.045,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "5.00⭐",
                      style: TextStyle(
                        fontSize: size.width * 0.035,
                        color: Colors.grey,
                      ),
                    ),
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
                Row(
                  children: [
                    const Icon(Icons.circle, color: Colors.blue, size: 16),
                    SizedBox(width: size.width * 0.02),
                    Expanded(
                      child: Text(
                        _passengerStreet,
                        style: TextStyle(fontSize: size.width * 0.035),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: size.height * 0.01),
                Row(
                  children: [
                    const Icon(Icons.circle, color: Colors.orange, size: 16),
                    SizedBox(width: size.width * 0.02),
                    Expanded(
                      child: Text(
                        _destinationStreet,
                        style: TextStyle(fontSize: size.width * 0.035),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  SpeedDialChild _buildCancelButton() {
    if (!_driverIsNear || _countdownSeconds == 0) {
      return SpeedDialChild(
        child: const Icon(Icons.cancel, color: Colors.white),
        backgroundColor: const Color.fromARGB(255, 156, 42, 42),
        label: 'Cancelar Corrida',
        onTap: () async {
          final ok = await CancelRideDialog.show(
            context: context,
            createdAt: _openedAt,
          );
          if (ok) _cancelRide();
        },
      );
    }
    return SpeedDialChild(
      child: const Icon(Icons.cancel, color: Colors.white),
      backgroundColor: Colors.grey,
      label: 'Aguarde $_countdownSeconds s',
      onTap: null,
    );
  }

  Widget _buildSpeedDialMenu(Size size) {
    final unreadProvider = context.watch<PassengerUnreadMessagesProvider>();
    final int unreadMessagesForThisTrip = _travelId == null
        ? 0
        : unreadProvider.getUnreadCountForTravel(_travelId!);
    final double responsiveOffset = size.width * 0.01;
    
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
                top: -responsiveOffset,
                right: -responsiveOffset,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Text(
                    '$unreadMessagesForThisTrip',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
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
          SpeedDialChild(
            child: const Icon(Icons.info, color: Colors.white),
            backgroundColor: const Color(0xFF0770B2),
            label: 'Ver dados do motorista',
            onTap: () => showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Dados do Motorista'),
                content: Text(
                  'Nome: ${widget.driverName}\nID: ${widget.driverId}',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('OK'),
                  ),
                ],
              ),
            ),
          ),
          SpeedDialChild(
            child: const Icon(Icons.map, color: Colors.white),
            backgroundColor: const Color(0xFF00b0f0),
            label: 'Ver rota',
            onTap: () => debugPrint('Ver rota clicado'),
          ),
          SpeedDialChild(
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                const Center(child: Icon(Icons.chat, color: Colors.white)),
                if (unreadMessagesForThisTrip > 0)
                  Positioned(
                    top: -responsiveOffset,
                    right: -responsiveOffset,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      constraints:
                          const BoxConstraints(minWidth: 18, minHeight: 18),
                      child: Text(
                        '$unreadMessagesForThisTrip',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            backgroundColor: const Color(0xFF6C63FF),
            label: 'Chat',
            onTap: () {
              if (_travelId == null) return;
              _unreadProvider.chatSheetOpenedForTrip(_travelId!);
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => DraggableScrollableSheet(
                  controller: dragCtrl,
                  initialChildSize: 0.75,
                  minChildSize: 0.75,
                  maxChildSize: 0.95,
                  expand: false,
                  builder: (_, scrollCtrl) => ChatBottomSheet(
                    scrollController: scrollCtrl,
                    travelId: _travelId!,
                    dragController: dragCtrl,
                  ),
                ),
              ).whenComplete(() {
                _unreadProvider.chatSheetClosed();
              });
            },
          ),
          SpeedDialChild(
            child: const Icon(Icons.support_agent, color: Colors.white),
            backgroundColor: const Color(0xFF4dd0e1),
            label: 'Emergência',
            onTap: () => debugPrint('Emergência acionada'),
          ),
          if (currentStep == 4) _buildCancelButton(),
        ],
      ),
    );
  }
}
