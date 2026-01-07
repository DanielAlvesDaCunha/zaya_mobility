import 'dart:async';
import 'package:flutter/material.dart';
import 'package:syt/drawer/data/service/account_service.dart';
import 'package:syt/requestRidePage/Ui/popUp/PopUpSaldo.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/routes_trip_page.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
import 'package:syt/main.dart';
import 'package:syt/requestRidePage/Ui/popUpConfirm/ConfirmPopUp.dart';
import 'package:syt/requestRidePage/Ui/widgets/currentStep/current_step_overlay.dart';
import 'package:syt/requestRidePage/Ui/widgets/driver/motorista_sheet.dart';
import 'package:syt/requestRidePage/Ui/widgets/payment_footer.dart';
import 'package:syt/requestRidePage/data/provider/determineposition/logic_ride.dart';
import 'package:syt/requestRidePage/Ui/widgets/editLocation/map_edit_page.dart';
import 'package:syt/requestRidePage/Ui/widgets/editLocation/location_input_row.dart';
import 'package:syt/requestRidePage/data/provider/funcs/insertPassenger/passenger_request_manager.dart';
import 'package:syt/tripPage/Ui/tripPage/trip_page.dart';
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/universalWidgets/GradientButton.dart';
import 'package:syt/notifications/Ui/notifications.dart' as notifications;

class RideRequestPage extends StatefulWidget {
  final String selectedCar;
  final String? originAddress;
  final String? destinationAddress;
  final LatLng? originCoordinates;
  final LatLng? destinationCoordinates;

  const RideRequestPage({
    Key? key,
    required this.selectedCar,
    required this.originCoordinates,
    required this.destinationCoordinates,
    this.originAddress,
    this.destinationAddress,
  }) : super(key: key);

  @override
  _RideRequestPageState createState() => _RideRequestPageState();
}

class _RideRequestPageState extends State<RideRequestPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  late RideRequestLogic _logic;

  bool isWaitingDriver = false;
  bool isDriverConfirmed = false;
  bool isRequestingRide = false;
  bool isWaitingDriverAcceptance = false;
  Timer? _driverTrackingTimer;
  Timer? _locationUpdateTimer;
  Timer? waitingTimer;
  String? originAddress;
  String? destinationAddress;
  Set<Polyline> polylines = {};
  int currentStep = 1;
  bool _areLocationsReady = false;

  late AnimationController _blinkController;
  late Animation<double> _opacityAnimation;
  late double screenWidth;
  late double screenHeight;
  late final PassengerRequestManager _prm;
  bool _rideSearchActive = false;
  int _sheetSessionId = 0; // <-- ADICIONE ESTA LINHA
  PayForTravelProvider? _payForTravelProvider; // Salvar referência ao provider

  @override
  void initState() {
    super.initState();
    _logic = RideRequestLogic(apiKey: dotenv.env['APIMAPS']!);
    _prm = PassengerRequestManager();

    _prm.setOnDriverRefusedCallback(() {
      if (!mounted) return;
      setState(() {
        currentStep = 1;
        isWaitingDriverAcceptance = false;
        isRequestingRide = true;
      });
    });

    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.4).animate(
      CurvedAnimation(parent: _blinkController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _payForTravelProvider = Provider.of<PayForTravelProvider>(context, listen: false);
        _payForTravelProvider?.resetState();
        _initializeRideDataAndMap();
      }
    });
  }

  @override
  void dispose() {
    _prm.dispose();
    _blinkController.dispose();
    _originController.dispose();
    _destinationController.dispose();
    _payForTravelProvider?.resetState(); // Usar a referência salva ao invés de Provider.of
    _driverTrackingTimer?.cancel();
    _locationUpdateTimer?.cancel();
    waitingTimer?.cancel();
    super.dispose();
  }

  void _checkAndUpdateLocationsReady() {
    if (!mounted) return;

    final rideProvider = Provider.of<RideProvider>(context, listen: false);
    final payProvider = Provider.of<PayForTravelProvider>(context, listen: false);

    final bool wereLocationsReady = _areLocationsReady;
    final bool areNowReady = rideProvider.originPosition != null &&
        rideProvider.destinationPosition != null;

    if (!wereLocationsReady && areNowReady) {
      payProvider.checkPriceAndBalance(
        origin: rideProvider.originPosition!,
        destination: rideProvider.destinationPosition!,
        vehicleCategory: widget.selectedCar,
      );
    }

    if (_areLocationsReady != areNowReady) {
      setState(() {
        _areLocationsReady = areNowReady;
      });
    }
  }

  Future<void> _initializeRideDataAndMap() async {
    if (!mounted) return;
    final provider = Provider.of<RideProvider>(context, listen: false);

    if (widget.originCoordinates != null) {
      provider.originPosition = widget.originCoordinates;
      final addr = widget.originAddress ?? await _logic.getAddressFromLatLng(widget.originCoordinates!.latitude, widget.originCoordinates!.longitude);
      if (mounted) _originController.text = addr;
    } else if (widget.originAddress != null) {
      final coords = await provider.getCoordinatesFromAddress(widget.originAddress!);
      if (coords != null) {
        provider.originPosition = coords;
        if (mounted) _originController.text = widget.originAddress!;
      } else {
        await provider.initializeRealTimeLocation();
        if (mounted && provider.originPosition != null) {
          _originController.text = await _logic.getAddressFromLatLng(provider.originPosition!.latitude, provider.originPosition!.longitude);
        }
      }
    } else {
      await provider.initializeRealTimeLocation();
      if (mounted && provider.originPosition != null) {
        _originController.text = await _logic.getAddressFromLatLng(provider.originPosition!.latitude, provider.originPosition!.longitude);
      }
    }

    if (widget.destinationCoordinates != null) {
      provider.destinationPosition = widget.destinationCoordinates;
      final addr = widget.destinationAddress ?? await _logic.getAddressFromLatLng(widget.destinationCoordinates!.latitude, widget.destinationCoordinates!.longitude);
      if (mounted) _destinationController.text = addr;
    } else if (widget.destinationAddress != null) {
      final coords = await provider.getCoordinatesFromAddress(widget.destinationAddress!);
      if (coords != null) {
        provider.destinationPosition = coords;
        if (mounted) _destinationController.text = widget.destinationAddress!;
      } else {
        if (mounted) _destinationController.text = "Destino inválido";
      }
    } else {
      if (mounted) _destinationController.text = "Defina um destino";
    }

    try {
      Position currentGeoPosition = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      _logic.initialPosition = LatLng(currentGeoPosition.latitude, currentGeoPosition.longitude);
    } catch (e) {
      if (provider.originPosition != null && (widget.originCoordinates == null && widget.originAddress == null)) {
        _logic.initialPosition = provider.originPosition!;
      }
    }

    if (provider.originPosition != null && provider.destinationPosition != null) {
      await provider.restoreMapState();
    } else {
      await provider.updateMarkersAndCircles();
    }
    _checkAndUpdateLocationsReady();
  }

  Future<void> _editLocation({required bool isOrigin}) async {
    final provider = Provider.of<RideProvider>(context, listen: false);
    final oldText = isOrigin ? _originController.text : _destinationController.text;

    await _logic.editLocation(
      isOrigin: isOrigin,
      originController: _originController,
      destinationController: _destinationController,
      context: context,
      mapEditPageBuilder: (latLng, title) => MapEditPage(initialLocation: latLng, title: title),
    );

    if (_logic.updatedPosition == null) {
      setState(() => isOrigin ? _originController.text = oldText : _destinationController.text = oldText);
      await provider.restoreMapState();
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      _logic.initialPosition = LatLng(pos.latitude, pos.longitude);
    } catch (_) {}

    if (_logic.initialPosition != null) {
      final ok = await confirmIfFar(context: context, currentLocation: _logic.initialPosition!, chosenPoint: _logic.updatedPosition!);
      if (!ok) {
        setState(() => isOrigin ? _originController.text = oldText : _destinationController.text = oldText);
        await provider.restoreMapState();
        return;
      }
    }

    if (isOrigin) provider.originPosition = _logic.updatedPosition;
    else provider.destinationPosition = _logic.updatedPosition;

    try {
      final coords = _logic.updatedPosition!;
      final placemarks = await placemarkFromCoordinates(coords.latitude, coords.longitude);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final formatted = '${p.street}, ${p.subLocality}, ${p.locality}';
        setState(() => isOrigin ? _originController.text = formatted : _destinationController.text = formatted);
      }
    } catch (e) {
      debugPrint("Reverse‑geocode pós‑edit falhou: $e");
    }

    _logic.originPosition = provider.originPosition;
    _logic.destinationPosition = provider.destinationPosition;

    if (provider.originPosition != null && provider.destinationPosition != null) {
      await provider.restoreMapState();
    } else {
      await provider.updateMarkersAndCircles();
    }
    _checkAndUpdateLocationsReady();

    // Recalcula o preço quando o destino ou origem for alterado
    if (mounted && provider.originPosition != null && provider.destinationPosition != null) {
      final payProvider = Provider.of<PayForTravelProvider>(context, listen: false);
      await payProvider.checkPriceAndBalance(
        origin: provider.originPosition!,
        destination: provider.destinationPosition!,
        vehicleCategory: widget.selectedCar,
      );
    }
  }

  bool _isBottomSheetOpen = false;



  void _exibirMotoristasProximos(List<Map<String, dynamic>> drivers) async {
    final rideProv = Provider.of<RideProvider>(context, listen: false);
    _logic.originPosition = rideProv.originPosition;
    _logic.destinationPosition = rideProv.destinationPosition;

    // <-- MUDANÇA 1: Obter o NOME do passageiro a partir do TokenService
    String? passengerName = await TokenService.getUserName();

    // <-- MUDANÇA 2: Se o nome não estiver em cache, tenta buscar do servidor
    if (passengerName == null) {
      debugPrint("[RideRequestPage] Nome do passageiro não encontrado em cache. Tentando buscar do servidor...");
      try {
        final userInfo = await AccountService.getUserInfo();
        if (userInfo != null && userInfo['name'] != null) {
          passengerName = userInfo['name'];
          debugPrint("[RideRequestPage] Nome do passageiro obtido do servidor: $passengerName");
        }
      } catch (e) {
        debugPrint("[RideRequestPage] Erro ao buscar informações do usuário: $e");
      }
    }

    // <-- MUDANÇA 3: Verificar se o NOME foi obtido com sucesso
    if (passengerName == null) {
      debugPrint("ERRO CRÍTICO: Não foi possível obter o NOME do passageiro para solicitar a corrida.");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erro de sessão. Por favor, faça login novamente.')),
        );
      }
      return;
    }

    // <-- MUDANÇA 3: Obter o preço estimado do PayForTravelProvider
    final payProvider = Provider.of<PayForTravelProvider>(context, listen: false);
    final double? estimatedPrice = payProvider.estimatedPrice;

    if (!mounted) return;
    // APAGUE O BLOCO IF QUE ESTAVA AQUI
    _sheetSessionId++;
    setState(() => _isBottomSheetOpen = true);
    String? sheetResult;
    try {
      sheetResult = await MotoristasProximosSheet.show(
        context,
        drivers: drivers,
        logic: _logic,
        prm: _prm,
        selectedCar: widget.selectedCar,
        passengerName: passengerName,
        sessionId: _sheetSessionId,
        estimatedPrice: estimatedPrice, // <-- PASSA O PREÇO ESTIMADO

        onTripAccepted: (resp) {
          if (!mounted) return;
          Navigator.pop(context, 'internal');
          _navigateToTripPage(resp);
        },
        onDriverRefused: () {},
        onDisconnectRide: () async {
          await _disconnectRide();
          if (mounted && Navigator.canPop(context)) Navigator.of(context).pop('internal');
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isBottomSheetOpen = false);
        if (sheetResult == null) await _disconnectRide();
      }
    }
  }
  // --- CORREÇÃO APLICADA AQUI ---
  // Dentro da classe _RideRequestPageState

void _navigateToTripPage(Map<String, dynamic> response) {
  // Extrai os dados de forma segura, considerando as diferentes respostas da API
  final passengerData = response['passenger'] ?? response['driver_status']?['passenger'];
  final driverData = passengerData?['driver'] ?? response['driver_status'];

  if (passengerData == null || driverData == null) {
    debugPrint("[RideRequestPage] ERRO: Dados insuficientes para navegar para a TripPage.");
    return;
  }

  final photoUrl = driverData['driver_photo'];
  _payForTravelProvider?.resetState();

  final driverLocation = LatLng(driverData['latitude'], driverData['longitude']);
  final passengerLocation = LatLng(passengerData['initial_latitude'], passengerData['initial_longitude']);
  final passengerDestination = LatLng(passengerData['final_latitude'], passengerData['final_longitude']);
  
  // <<< LÓGICA PRINCIPAL AQUI >>>
  // Extrai o status da fila para passá-lo para a próxima página
  final bool isQueued = passengerData['queued'] ?? false;
  final int? travelId = (passengerData['travel_id'] as num?)?.toInt();

  navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (context) => TripPage(
        driverLocation: driverLocation,
        passengerLocation: passengerLocation,
        passengerDestination: passengerDestination,
        driverName: driverData['driver_name'] ?? driverData['name'] ?? 'Motorista Desconhecido',
        driverId: (driverData['driver_id'] as num?)?.toInt() ?? (driverData['id'] as num?)?.toInt() ?? -1,
        vehicleCategory: widget.selectedCar,
        driverPhotoUrl: photoUrl,
        travelId: travelId,
        // Passa o estado da fila para a TripPage
        isQueuedInitially: isQueued,
      ),
    ),
    (route) => false,
  );
}
  Future<void> _handleNoBalance() async {
    setState(() {
      isRequestingRide = false;
      isWaitingDriverAcceptance = false;
      currentStep = 1;
    });
    await PopupHelper.showPaymentAlert(
      context: context,
      title: 'Atenção',
      message: 'Sem saldo suficiente para solicitar a corrida.',
      onGoToPayment: () {},
      onCancel: () {},
    );
  }

  Future<void> _disconnectRide() async {
    _rideSearchActive = false;
    _driverTrackingTimer?.cancel();
    _driverTrackingTimer = null;
    _locationUpdateTimer?.cancel();
    _locationUpdateTimer = null;
    waitingTimer?.cancel();
    waitingTimer = null;

    // Cancela a notificação de busca ao desconectar
    await notifications.NotificationService.cancelSearchingDriverNotification();

    if (mounted) {
      _payForTravelProvider?.resetState();
    }
    setState(() {
      isRequestingRide = false;
      isWaitingDriverAcceptance = false;
      currentStep = 1;
    });
    _prm.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      body: Stack(
        children: [
          Consumer<RideProvider>(
            builder: (context, rideProvider, child) {
              return GoogleMap(
                initialCameraPosition: CameraPosition(target: rideProvider.originPosition ?? const LatLng(0, 0), zoom: 15),
                markers: rideProvider.markers,
                polylines: rideProvider.polylines,
                circles: rideProvider.circles,
                myLocationButtonEnabled: false,
                myLocationEnabled: true,
                onMapCreated: (GoogleMapController controller) async {
                  rideProvider.mapController = controller;
                  if (rideProvider.originPosition != null) controller.animateCamera(CameraUpdate.newLatLngZoom(rideProvider.originPosition!, 30));
                  await rideProvider.restoreMapState();
                },
              );
            },
          ),
          Positioned(
            bottom: size.height * 0.107,
            right: size.width * 0.025,
            child: SizedBox(
              width: size.width * 0.1,
              height: size.width * 0.095,
              child: FloatingActionButton.small(
                backgroundColor: Colors.white,
                onPressed: () async {
                  final currentProvider = Provider.of<RideProvider>(context, listen: false);
                  await currentProvider.initializeRealTimeLocation();
                  if (currentProvider.originPosition != null) {
                    if (mounted) _originController.text = await _logic.getAddressFromLatLng(currentProvider.originPosition!.latitude, currentProvider.originPosition!.longitude);
                    currentProvider.mapController?.animateCamera(CameraUpdate.newLatLngZoom(currentProvider.originPosition!, 15));
                    if (currentProvider.destinationPosition != null) await currentProvider.restoreMapState();
                    else await currentProvider.updateMarkersAndCircles();
                  }
                  _checkAndUpdateLocationsReady();
                },
                child: const Icon(Icons.my_location, color: Colors.blue),
              ),
            ),
          ),
          Positioned(
            top: size.height * 0.08, // Ajustado para não sobrepor a status bar
            left: size.width * 0.05,
            right: size.width * 0.05,
            child: LocationInputCard(
              size: size,
              originController: _originController,
              destinationController: _destinationController,
              onEditOrigin: () => _editLocation(isOrigin: true),
              onEditDestination: () => _editLocation(isOrigin: false),
            ),
          ),
          Positioned(
            bottom: size.height * 0.028,
            left: 0,
            right: 0,
            child: isRequestingRide || isWaitingDriverAcceptance
                ? Padding(
                    padding: EdgeInsets.symmetric(horizontal: size.width * 0.15),
                    child: GradientButton(text: "Cancelar Corrida", onPressed: _disconnectRide),
                  )
                : PaymentActionFooter(
                    areLocationsReady: _areLocationsReady,
                    selectedCar: widget.selectedCar,
                    onPaymentConfirmed: () async {
                      if (!mounted) return;
                      final rideProvider = Provider.of<RideProvider>(context, listen: false);
                      setState(() { isRequestingRide = true; currentStep = 1; });

                      // Mostra notificação persistente de busca
                      await notifications.NotificationService.showSearchingDriverNotification();

                      _prm.startSearching(
                        origin: rideProvider.originPosition!,
                        destination: rideProvider.destinationPosition!,
                        vehicleCategory: widget.selectedCar,
                        onDriversFound: (drivers) async {
                          if (!mounted) return;
                          _logic.originPosition = rideProvider.originPosition;
                          _logic.destinationPosition = rideProvider.destinationPosition;
                          setState(() => currentStep = 2);

                          // Atualiza notificação informando que encontrou motoristas
                          await notifications.NotificationService.showDriversFoundNotification(driversCount: drivers.length);

                          _exibirMotoristasProximos(drivers);
                        },
                        onError: (err) async {
                          if (!mounted) return;
                          // Cancela notificação em caso de erro
                          await notifications.NotificationService.cancelSearchingDriverNotification();
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Ocorreu um erro: ${err.toString()}")));
                          _disconnectRide();
                        },
                      );
                    },
                  ),
          ),
          CurrentStepOverlay(
            screenHeight: screenWidth,
            screenWidth: screenWidth,
            currentStep: currentStep,
            opacityAnimation: _opacityAnimation,
            isRequestingRide: isRequestingRide,
            isWaitingDriverAcceptance: isWaitingDriverAcceptance,
            onCancel: _disconnectRide,
          ),
        ],
      ),
    );
  }
}
