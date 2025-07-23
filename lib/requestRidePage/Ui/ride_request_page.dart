import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
import 'package:syt/main.dart';
import 'package:syt/requestRidePage/Ui/popUp/PopUpSaldo.dart';
import 'package:syt/requestRidePage/Ui/popUpConfirm/ConfirmPopUp.dart';
import 'package:syt/requestRidePage/Ui/widgets/buttons/confirm_ride_button.dart';
import 'package:syt/requestRidePage/Ui/widgets/buttons/payment_info_card.dart';
import 'package:syt/requestRidePage/Ui/widgets/currentStep/current_step_overlay.dart';
import 'package:syt/requestRidePage/Ui/widgets/driver/motorista_sheet.dart';
import 'package:syt/requestRidePage/Ui/widgets/payment_footer.dart';
import 'package:syt/requestRidePage/data/provider/determineposition/logic_ride.dart';
import 'package:syt/requestRidePage/Ui/widgets/editLocation/map_edit_page.dart';
import 'package:syt/requestRidePage/data/provider/funcs/ride_provider.dart';
import 'package:syt/requestRidePage/Ui/widgets/editLocation/location_input_row.dart';
import 'package:syt/requestRidePage/data/provider/funcs/insertPassenger/passenger_request_manager.dart';
import 'package:syt/tripPage/Ui/tripPage/trip_page.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/routes_trip_page.dart';
import 'package:syt/universalWidgets/GradientButton.dart';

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
  bool _rideSearchActive = false; // ← novo flag
  @override
  void initState() {
    super.initState();
    _logic = RideRequestLogic(apiKey: dotenv.env['APIMAPS']!);
    _prm = PassengerRequestManager();

    // Configura o callback para quando um motorista recusa, mas não inicia a busca ainda.
    _prm.setOnDriverRefusedCallback(() {
      if (!mounted) return;
      setState(() {
        currentStep = 1;
        isWaitingDriverAcceptance = false;
        isRequestingRide = true; // Mantém o estado de busca
      });
      // A lógica de reiniciar a busca já está no PassengerRequestManager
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
        // ✅ CORREÇÃO: Movemos o resetState para aqui para evitar o erro "setState during build".
        Provider.of<PayForTravelProvider>(context, listen: false).resetState();
        _initializeRideDataAndMap();
      }
    });
  }

  @override
  void dispose() {
    _prm.dispose(); // Essencial para cancelar os timers do manager.
    _blinkController.dispose();
    _originController.dispose();
    _destinationController.dispose();
    Provider.of<PayForTravelProvider>(context, listen: false).resetState();
    _driverTrackingTimer?.cancel();
    _locationUpdateTimer?.cancel();
    waitingTimer?.cancel();
    super.dispose();
  }

  void _checkAndUpdateLocationsReady() {
    if (!mounted) return;

    final rideProvider = Provider.of<RideProvider>(context, listen: false);
    final payProvider =
        Provider.of<PayForTravelProvider>(context, listen: false);

    final bool wereLocationsReady = _areLocationsReady;
    final bool areNowReady = rideProvider.originPosition != null &&
        rideProvider.destinationPosition != null;

    // 1. Se as localizações acabaram de ficar prontas...
    if (!wereLocationsReady && areNowReady) {
      // 2. ...a verificação de preço e saldo é disparada AUTOMATICAMENTE.
      payProvider.checkPriceAndBalance(
        origin: rideProvider.originPosition!,
        destination: rideProvider.destinationPosition!,
        vehicleCategory: widget.selectedCar,
      );
    }

    // 3. O estado da tela é atualizado para que os widgets possam ser habilitados.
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
      final addr = widget.originAddress ??
          await _logic.getAddressFromLatLng(widget.originCoordinates!.latitude,
              widget.originCoordinates!.longitude);
      if (mounted) _originController.text = addr;
      debugPrint(
          "[RideRequestPage] Provider origin set from widget.originCoordinates: ${provider.originPosition}");
    } else if (widget.originAddress != null) {
      final coords =
          await provider.getCoordinatesFromAddress(widget.originAddress!);
      if (coords != null) {
        provider.originPosition = coords;
        if (mounted) _originController.text = widget.originAddress!;
        debugPrint(
            "[RideRequestPage] Provider origin set from widget.originAddress: ${provider.originPosition}");
      } else {
        await provider.initializeRealTimeLocation();
        if (mounted && provider.originPosition != null) {
          _originController.text = await _logic.getAddressFromLatLng(
              provider.originPosition!.latitude,
              provider.originPosition!.longitude);
        }
        debugPrint(
            "[RideRequestPage] Provider origin (address geocode failed, used real-time): ${provider.originPosition}");
      }
    } else {
      await provider.initializeRealTimeLocation();
      if (mounted && provider.originPosition != null) {
        _originController.text = await _logic.getAddressFromLatLng(
            provider.originPosition!.latitude,
            provider.originPosition!.longitude);
      }
      debugPrint(
          "[RideRequestPage] Provider origin (defaulted to real-time): ${provider.originPosition}");
    }

    if (widget.destinationCoordinates != null) {
      provider.destinationPosition = widget.destinationCoordinates;
      final addr = widget.destinationAddress ??
          await _logic.getAddressFromLatLng(
              widget.destinationCoordinates!.latitude,
              widget.destinationCoordinates!.longitude);
      if (mounted) _destinationController.text = addr;
      debugPrint(
          "[RideRequestPage] Provider destination set from widget.destinationCoordinates: ${provider.destinationPosition}");
    } else if (widget.destinationAddress != null) {
      final coords =
          await provider.getCoordinatesFromAddress(widget.destinationAddress!);
      if (coords != null) {
        provider.destinationPosition = coords;
        if (mounted) _destinationController.text = widget.destinationAddress!;
        debugPrint(
            "[RideRequestPage] Provider destination set from widget.destinationAddress: ${provider.destinationPosition}");
      } else {
        if (mounted) _destinationController.text = "Destino inválido";
        debugPrint(
            "[RideRequestPage] Provider destination (address geocode failed)");
      }
    } else {
      debugPrint("[RideRequestPage] No destination info from widget.");
      if (mounted) _destinationController.text = "Defina um destino";
    }

    try {
      Position currentGeoPosition = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      _logic.initialPosition =
          LatLng(currentGeoPosition.latitude, currentGeoPosition.longitude);
    } catch (e) {
      debugPrint(
          "[RideRequestPage] Error getting current position for _logic.initialPosition: $e");
      if (provider.originPosition != null &&
          (widget.originCoordinates == null && widget.originAddress == null)) {
        _logic.initialPosition = provider.originPosition!;
      }
    }

    if (provider.originPosition != null &&
        provider.destinationPosition != null) {
      await provider.restoreMapState();
      debugPrint(
          "[RideRequestPage] Initial map state restored/updated via provider.");
    } else {
      debugPrint(
          "[RideRequestPage] Cannot restore map state fully: origin or destination is null in provider.");
      await provider.updateMarkersAndCircles();
    }

    debugPrint("[RideRequestPage] _initializeRideDataAndMap CONCLUÍDO.");
    debugPrint("  Provider Origin após init: ${provider.originPosition}");
    debugPrint(
        "  Provider Destination após init: ${provider.destinationPosition}");
    _checkAndUpdateLocationsReady();
  }

  Future<void> _editLocation({required bool isOrigin}) async {
    debugPrint(
        "[RideRequestPage] _editLocation(isOrigin=$isOrigin) chamado...");
    final provider = Provider.of<RideProvider>(context, listen: false);

    // 1) Salva texto atual para possível restauração (UI)
    final oldText =
        isOrigin ? _originController.text : _destinationController.text;

    // 2) Abre a tela de edição no mapa --------------------------------------------------
    await _logic.editLocation(
      isOrigin: isOrigin,
      originController: _originController,
      destinationController: _destinationController,
      context: context,
      mapEditPageBuilder: (latLng, title) => MapEditPage(
        initialLocation: latLng,
        title: title,
      ),
    );

    // 3) Se o usuário cancelou, restaura texto/câmera/rota e encerra ----------
    if (_logic.updatedPosition == null) {
      setState(() {
        if (isOrigin) {
          _originController.text = oldText;
        } else {
          _destinationController.text = oldText;
        }
      });
      await provider.restoreMapState();
      return;
    }

    // 4) Captura localização atual para verificação de distância --------------
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _logic.initialPosition = LatLng(pos.latitude, pos.longitude);
    } catch (_) {}

    // 5) Confirma se o ponto escolhido está muito longe -----------------------
    if (_logic.initialPosition != null) {
      final ok = await confirmIfFar(
        context: context,
        currentLocation: _logic.initialPosition!,
        chosenPoint: _logic.updatedPosition!,
      );
      if (!ok) {
        // usuário desistiu ➜ restaura UI/estado e sai
        setState(() {
          if (isOrigin) {
            _originController.text = oldText;
          } else {
            _destinationController.text = oldText;
          }
        });
        await provider.restoreMapState();
        return;
      }
    }

    // 6) Persiste a nova posição no provider ----------------------------------
    if (isOrigin) {
      provider.originPosition = _logic.updatedPosition;
    } else {
      provider.destinationPosition = _logic.updatedPosition;
    }

    // 7) Reverse‑geocode para preencher o TextField ---------------------------
    try {
      final coords = _logic.updatedPosition!;
      final placemarks = await placemarkFromCoordinates(
        coords.latitude,
        coords.longitude,
      );
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final formatted = '${p.street}, ${p.subLocality}, ${p.locality}';
        setState(() {
          if (isOrigin) {
            _originController.text = formatted;
          } else {
            _destinationController.text = formatted;
          }
        });
      }
    } catch (e) {
      debugPrint("Reverse‑geocode pós‑edit falhou: $e");
    }

    // 8) Sincroniza lógica interna de rota ------------------------------------
    _logic
      ..originPosition = provider.originPosition
      ..destinationPosition = provider.destinationPosition;

    // 9) Atualiza o mapa -------------------------------------------------------
    if (provider.originPosition != null &&
        provider.destinationPosition != null) {
      await provider.restoreMapState();
    } else {
      await provider.updateMarkersAndCircles();
    }

    _checkAndUpdateLocationsReady();
  }

  bool _isBottomSheetOpen = false;
  // coloque o método inteiro no corpo da classe _RideRequestPageState
  void _exibirMotoristasProximos(List<Map<String, dynamic>> drivers) async {
    // 1. sincroniza posições atuais
    final rideProv = Provider.of<RideProvider>(context, listen: false);
    _logic.originPosition = rideProv.originPosition;
    _logic.destinationPosition = rideProv.destinationPosition;

    if (!mounted) return;

    // 2. evita abrir múltiplas folhas
    if (_isBottomSheetOpen && MotoristasProximosSheet.isCurrentlyOpen()) {
      MotoristasProximosSheet.updateDrivers(drivers);
      return;
    }

    setState(() => _isBottomSheetOpen = true);
    debugPrint("[RideRequestPage] Abrindo MotoristasProximosSheet…");

    String? sheetResult;
    try {
      sheetResult = await MotoristasProximosSheet.show(
        context,
        drivers: drivers,
        logic: _logic,
        prm: _prm,
        selectedCar: widget.selectedCar,

        // ───────── callbacks ─────────
        onTripAccepted: (resp) {
          if (!mounted) return;
          _rideSearchActive = false;
          Navigator.pop(context, 'internal'); // This correctly closes the sheet
          _navigateToTripPage(resp);
        },
        onDriverRefused: () {
          // NÃO fecha a folha: continua buscando
        },
        onDisconnectRide: () async {
          /// ① limpa tudo (flags, timers, PRM)
          await _disconnectRide(); // <-- já seta isRequestingRide = false

          /// ② fecha a folha, caso ainda esteja aberta
          if (mounted && Navigator.canPop(context)) {
            Navigator.of(context).pop('internal');
          }
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isBottomSheetOpen = false);
        // Só limpa tudo se o usuário arrastou para baixo (sheetResult == null)
        if (sheetResult == null) await _disconnectRide();
      }
      debugPrint("[RideRequestPage] Bottom-sheet fechado.");
    }
  }

  void _navigateToTripPage(Map<String, dynamic> response) {
    final passengerData = response['passenger'];
    final driverData = response['passenger']?['driver'] ?? response['driver'];

    final photoUrl = driverData['driver_photo'];

    if (passengerData == null || driverData == null) {
      debugPrint(
          "[RideRequestPage] ERRO: Dados insuficientes para navegar para a TripPage.");
      return;
    }

    // --- APLICAÇÃO DA SUA IDEIA: LIMPAR TUDO ANTES DE NAVEGAR ---
    // Você está 100% certo. Antes de ir para a tela da corrida,
    // precisamos garantir que o estado das telas anteriores seja limpo.
    // O `context` aqui é o da RideRequestPage, que ainda é válido.
    // Usamos `listen: false` porque estamos dentro de uma função/callback.
    Provider.of<PayForTravelProvider>(context, listen: false).resetState();

    final driverLocation =
        LatLng(driverData['latitude'], driverData['longitude']);
    final passengerLocation = LatLng(
        passengerData['initial_latitude'], passengerData['initial_longitude']);
    final passengerDestination = LatLng(
        passengerData['final_latitude'], passengerData['final_longitude']);
        
    // Esta é a maneira correta de "tirar tudo de anterior" da pilha de navegação.
    // A combinação da limpeza de estado acima com esta navegação resolve o problema.
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (context) => TripPage(
          driverLocation: driverLocation,
          passengerLocation: passengerLocation,
          passengerDestination: passengerDestination,
          driverName: driverData['name'] ?? 'Motorista Desconhecido',
          driverId: driverData['id'] ?? -1,
          vehicleCategory: widget.selectedCar,
          driverPhotoUrl: photoUrl,
        ),
      ),
      (route) => false, // Este predicado remove todas as rotas anteriores.
    );
  }

  Future<void> _handleNoBalance() async {
    // 1) Esconde overlay/bottom-sheet zerando flags
    setState(() {
      isRequestingRide = false;
      isWaitingDriverAcceptance = false;
      currentStep = 1;
    });

    // 2) Mostra alerta global
    await PopupHelper.showPaymentAlert(
      context: context,
      title: 'Atenção',
      message: 'Sem saldo suficiente para solicitar a corrida.',
      onGoToPayment: () {
        // Se o PopupHelper já faz pushNamed('/paymentScreen'), deixe vazio
        // Caso precise de algo extra depois de navegar, coloque aqui.
      },
      onCancel: () {
        // Se quiser acionar limpeza extra
      },
    );
  }

  Future<void> _disconnectRide() async {
    _rideSearchActive = false; // ← ADICIONE
    _driverTrackingTimer?.cancel();
    _driverTrackingTimer = null;
    _locationUpdateTimer?.cancel();
    _locationUpdateTimer = null;
    waitingTimer?.cancel();
    waitingTimer = null;
    if (mounted) {
      Provider.of<PayForTravelProvider>(context, listen: false).resetState();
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
                initialCameraPosition: CameraPosition(
                  target: rideProvider.originPosition ?? const LatLng(0, 0),
                  zoom: 15,
                ),
                markers: rideProvider.markers,
                polylines: rideProvider.polylines,
                circles: rideProvider.circles,
                myLocationButtonEnabled: false,
                myLocationEnabled: true,
                onMapCreated: (GoogleMapController controller) async {
                  rideProvider.mapController = controller;
                  if (rideProvider.originPosition != null) {
                    controller.animateCamera(
                      CameraUpdate.newLatLngZoom(
                          rideProvider.originPosition!, 30),
                    );
                  }
                  await rideProvider.restoreMapState();
                },
              );
            },
          ),
          Positioned(
            bottom: size.height * 0.107,
            right: size.width * 0.03,
            child: SizedBox(
              width: size.width * 0.1,
              height: size.width * 0.095,
              child: FloatingActionButton.small(
                backgroundColor: Colors.white,
                onPressed: () async {
                  final currentProvider =
                      Provider.of<RideProvider>(context, listen: false);
                  await currentProvider.initializeRealTimeLocation();
                  if (currentProvider.originPosition != null) {
                    if (mounted) {
                      _originController.text =
                          await _logic.getAddressFromLatLng(
                              currentProvider.originPosition!.latitude,
                              currentProvider.originPosition!.longitude);
                    }
                    currentProvider.mapController?.animateCamera(
                      CameraUpdate.newLatLngZoom(
                          currentProvider.originPosition!, 15),
                    );
                    if (currentProvider.destinationPosition != null) {
                      await currentProvider.restoreMapState();
                    } else {
                      await currentProvider.updateMarkersAndCircles();
                    }
                  }
                  _checkAndUpdateLocationsReady();
                },
                child: const Icon(Icons.my_location, color: Colors.blue),
              ),
            ),
          ),
          Positioned(
            bottom: size.height * 0.685,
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
          if (isRequestingRide || isWaitingDriverAcceptance)
            Positioned(
              bottom: size.height * 0.028,
              left: size.width * 0.15,
              right: size.width * 0.15,
              child: GradientButton(
                text: "Cancelar Corrida",
                onPressed: _disconnectRide,
              ),
            )
          else
            // ✅ ADICIONE ESTE NOVO BLOCO
            Positioned(
              bottom: size.height * 0.028,
              left: 0,
              right: 0,
              child: isRequestingRide || isWaitingDriverAcceptance
                  ? GradientButton(
                      text: "Cancelar Corrida",
                      onPressed: _disconnectRide,
                    )
                  : PaymentActionFooter(
                      areLocationsReady: _areLocationsReady,
                      selectedCar: widget.selectedCar,
                      onPaymentConfirmed: () {
                        if (!mounted) return;

                        final rideProvider =
                            Provider.of<RideProvider>(context, listen: false);

                        setState(() {
                          isRequestingRide = true;
                          currentStep = 1;
                        });

                        _prm.startSearching(
                          origin: rideProvider.originPosition!,
                          destination: rideProvider.destinationPosition!,
                          vehicleCategory: widget.selectedCar,
                          onDriversFound: (drivers) {
                            // ✅ CORREÇÃO APLICADA AQUI
                            // Adiciona a verificação 'mounted' antes de chamar setState
                            if (!mounted) return;

                            _logic.originPosition = rideProvider.originPosition;
                            _logic.destinationPosition =
                                rideProvider.destinationPosition;
                            setState(() => currentStep = 2);
                            _exibirMotoristasProximos(drivers);
                          },
                          onError: (err) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(
                                      "Ocorreu um erro: ${err.toString()}")),
                            );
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
            onCancel: () async {
              await _disconnectRide();
            },
          ),
        ],
      ),
    );
  }
}
