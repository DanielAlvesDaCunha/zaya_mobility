// <<<<<<< HEAD
// import 'dart:async';

// import 'package:flutter/material.dart';
// import 'package:flutter_dotenv/flutter_dotenv.dart';
// import 'package:geocoding/geocoding.dart';
// import 'package:google_maps_flutter/google_maps_flutter.dart';
// import 'package:geolocator/geolocator.dart';
// import 'package:provider/provider.dart';
// import 'package:syt/main.dart';
// import 'package:syt/requestRidePage/Ui/popUp/PopUpSaldo.dart';
// import 'package:syt/requestRidePage/Ui/popUpConfirm/ConfirmPopUp.dart';
// import 'package:syt/requestRidePage/Ui/widgets/currentStep/CurrentStep.dart';
// import 'package:syt/requestRidePage/Ui/widgets/driver/MotoristasSheet.dart';
// import 'package:syt/requestRidePage/data/provider/determineposition/LogicRide.dart';
// import 'package:syt/requestRidePage/Ui/widgets/editLocation/MapEditPage.dart';
// import 'package:syt/requestRidePage/data/provider/funcs/RideProvider.dart';
// import 'package:syt/requestRidePage/Ui/widgets/editLocation/LocationInputRow.dart';
// import 'package:syt/requestRidePage/data/provider/funcs/insertPassenger/PassengerRequestManager.dart';
// import 'package:syt/tripPage/Ui/tripPage/TripPage.dart';
// import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/RoutesTripPage.dart';
// import 'package:syt/universalWidgets/GradientButton.dart';

// class RideRequestPage extends StatefulWidget {
//   final String selectedCar;
//   final String? originAddress;
//   final String? destinationAddress;
//   final LatLng? originCoordinates;
//   final LatLng? destinationCoordinates;

//   const RideRequestPage({
//     Key? key,
//     required this.selectedCar,
//     required this.originCoordinates,
//     required this.destinationCoordinates,
//     this.originAddress,
//     this.destinationAddress,
//   }) : super(key: key);

//   @override
//   _RideRequestPageState createState() => _RideRequestPageState();
// }

// class _RideRequestPageState extends State<RideRequestPage>
//     with SingleTickerProviderStateMixin {
//   final TextEditingController _originController = TextEditingController();
//   final TextEditingController _destinationController = TextEditingController();
//   late RideRequestLogic _logic;

//   bool isWaitingDriver = false;
//   bool isDriverConfirmed = false;
//   bool isRequestingRide = false;
//   bool isWaitingDriverAcceptance = false;
//   Timer? _driverTrackingTimer;
//   Timer? _locationUpdateTimer;
//   Timer? waitingTimer;
//   String? originAddress;
//   String? destinationAddress;
//   Set<Polyline> polylines = {};
//   int currentStep = 1;
//   bool _areLocationsReady = false;

//   late AnimationController _blinkController;
//   late Animation<double> _opacityAnimation;
//   late double screenWidth;
//   late double screenHeight;
//   late final PassengerRequestManager _prm;
//   bool _rideSearchActive = false; // ← novo flag
//   @override
//   void initState() {
//     super.initState();
//     _logic = RideRequestLogic(apiKey: dotenv.env['APIMAPS']!);
//     _prm = PassengerRequestManager();

//     _prm.setOnDriverRefusedCallback(() {
//       if (!mounted || !_rideSearchActive)
//         return; // 🚫 folha fechada manualmente

//       _rideSearchActive = true; // ← ADICIONE

//       setState(() {
//         currentStep = 1;
//         isWaitingDriverAcceptance = false;
//         isRequestingRide = false;
//       });
//       final provider = Provider.of<RideProvider>(context, listen: false);
//       if (provider.originPosition != null &&
//           provider.destinationPosition != null) {
//         _rideSearchActive = true; // ← garante que o sheet possa abrir
//         _prm.startSearching(
//           origin: provider.originPosition!,
//           destination: provider.destinationPosition!,
//           vehicleCategory: widget.selectedCar,
//           onDriversFound: (drivers) {
//             if (!mounted) return;

//             _logic.originPosition = provider.originPosition;
//             _logic.destinationPosition = provider.destinationPosition;
//             setState(() => currentStep = 2);
//             _exibirMotoristasProximos(drivers);
//           },
//           onError: (err) {},
//         );
//       } else {
//         debugPrint(
//             "[RideRequestPage] PRM DriverRefused: Origin/Destination no provider é null.");
//       }
//     });

//     debugPrint(
//         "[RideRequestPage] initState() - selectedCar=${widget.selectedCar}, "
//         "originCoordinates=${widget.originCoordinates}, destinationCoordinates=${widget.destinationCoordinates}");

//     _blinkController = AnimationController(
//       vsync: this,
//       duration: const Duration(seconds: 3),
//     )..repeat(reverse: true);

//     _opacityAnimation = Tween<double>(begin: 1.0, end: 0.4).animate(
//       CurvedAnimation(parent: _blinkController, curve: Curves.easeInOut),
//     );

//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (mounted) {
//         setState(() {
//           screenWidth = MediaQuery.of(context).size.width;
//           screenHeight = MediaQuery.of(context).size.height;
//         });
//         _initializeRideDataAndMap();
//       }
//     });
//   }

//   @override
//   void dispose() {
//     _driverTrackingTimer?.cancel();
//     _locationUpdateTimer?.cancel();
//     waitingTimer?.cancel();
//     _blinkController.dispose();
//     super.dispose();
//     _prm.dispose();
//   }

//   void _checkAndUpdateLocationsReady() {
//     if (!mounted) return;
//     final provider = Provider.of<RideProvider>(context, listen: false);
//     setState(() {
//       _areLocationsReady = provider.originPosition != null &&
//           provider.destinationPosition != null;
//     });
//     debugPrint(
//         "[RideRequestPage] _checkAndUpdateLocationsReady: $_areLocationsReady (Provider Origin: ${provider.originPosition}, Provider Dest: ${provider.destinationPosition})");
//   }

//   Future<void> _initializeRideDataAndMap() async {
//     if (!mounted) return;
//     final provider = Provider.of<RideProvider>(context, listen: false);

//     if (widget.originCoordinates != null) {
//       provider.originPosition = widget.originCoordinates;
//       final addr = widget.originAddress ??
//           await _logic.getAddressFromLatLng(widget.originCoordinates!.latitude,
//               widget.originCoordinates!.longitude);
//       if (mounted) _originController.text = addr;
//       debugPrint(
//           "[RideRequestPage] Provider origin set from widget.originCoordinates: ${provider.originPosition}");
//     } else if (widget.originAddress != null) {
//       final coords =
//           await provider.getCoordinatesFromAddress(widget.originAddress!);
//       if (coords != null) {
//         provider.originPosition = coords;
//         if (mounted) _originController.text = widget.originAddress!;
//         debugPrint(
//             "[RideRequestPage] Provider origin set from widget.originAddress: ${provider.originPosition}");
//       } else {
//         await provider.initializeRealTimeLocation();
//         if (mounted && provider.originPosition != null) {
//           _originController.text = await _logic.getAddressFromLatLng(
//               provider.originPosition!.latitude,
//               provider.originPosition!.longitude);
//         }
//         debugPrint(
//             "[RideRequestPage] Provider origin (address geocode failed, used real-time): ${provider.originPosition}");
//       }
//     } else {
//       await provider.initializeRealTimeLocation();
//       if (mounted && provider.originPosition != null) {
//         _originController.text = await _logic.getAddressFromLatLng(
//             provider.originPosition!.latitude,
//             provider.originPosition!.longitude);
//       }
//       debugPrint(
//           "[RideRequestPage] Provider origin (defaulted to real-time): ${provider.originPosition}");
//     }

//     if (widget.destinationCoordinates != null) {
//       provider.destinationPosition = widget.destinationCoordinates;
//       final addr = widget.destinationAddress ??
//           await _logic.getAddressFromLatLng(
//               widget.destinationCoordinates!.latitude,
//               widget.destinationCoordinates!.longitude);
//       if (mounted) _destinationController.text = addr;
//       debugPrint(
//           "[RideRequestPage] Provider destination set from widget.destinationCoordinates: ${provider.destinationPosition}");
//     } else if (widget.destinationAddress != null) {
//       final coords =
//           await provider.getCoordinatesFromAddress(widget.destinationAddress!);
//       if (coords != null) {
//         provider.destinationPosition = coords;
//         if (mounted) _destinationController.text = widget.destinationAddress!;
//         debugPrint(
//             "[RideRequestPage] Provider destination set from widget.destinationAddress: ${provider.destinationPosition}");
//       } else {
//         if (mounted) _destinationController.text = "Destino inválido";
//         debugPrint(
//             "[RideRequestPage] Provider destination (address geocode failed)");
//       }
//     } else {
//       debugPrint("[RideRequestPage] No destination info from widget.");
//       if (mounted) _destinationController.text = "Defina um destino";
//     }

//     try {
//       Position currentGeoPosition = await Geolocator.getCurrentPosition(
//           desiredAccuracy: LocationAccuracy.high);
//       _logic.initialPosition =
//           LatLng(currentGeoPosition.latitude, currentGeoPosition.longitude);
//     } catch (e) {
//       debugPrint(
//           "[RideRequestPage] Error getting current position for _logic.initialPosition: $e");
//       if (provider.originPosition != null &&
//           (widget.originCoordinates == null && widget.originAddress == null)) {
//         _logic.initialPosition = provider.originPosition!;
//       }
//     }

//     if (provider.originPosition != null &&
//         provider.destinationPosition != null) {
//       await provider.restoreMapState();
//       debugPrint(
//           "[RideRequestPage] Initial map state restored/updated via provider.");
//     } else {
//       debugPrint(
//           "[RideRequestPage] Cannot restore map state fully: origin or destination is null in provider.");
//       await provider.updateMarkersAndCircles();
//     }

//     debugPrint("[RideRequestPage] _initializeRideDataAndMap CONCLUÍDO.");
//     debugPrint("  Provider Origin após init: ${provider.originPosition}");
//     debugPrint(
//         "  Provider Destination após init: ${provider.destinationPosition}");
//     _checkAndUpdateLocationsReady();
//   }

//   Future<void> _editLocation({required bool isOrigin}) async {
//     debugPrint(
//         "[RideRequestPage] _editLocation(isOrigin=$isOrigin) chamado...");
//     final provider = Provider.of<RideProvider>(context, listen: false);

//     // 1) Salva texto atual para possível restauração (UI)
//     final oldText =
//         isOrigin ? _originController.text : _destinationController.text;

//     // 2) Abre a tela de edição no mapa --------------------------------------------------
//     await _logic.editLocation(
//       isOrigin: isOrigin,
//       originController: _originController,
//       destinationController: _destinationController,
//       context: context,
//       mapEditPageBuilder: (latLng, title) => MapEditPage(
//         initialLocation: latLng,
//         title: title,
//       ),
//     );

//     // 3) Se o usuário cancelou, restaura texto/câmera/rota e encerra ----------
//     if (_logic.updatedPosition == null) {
//       setState(() {
//         if (isOrigin) {
//           _originController.text = oldText;
//         } else {
//           _destinationController.text = oldText;
//         }
//       });
//       await provider.restoreMapState();
//       return;
//     }

//     // 4) Captura localização atual para verificação de distância --------------
//     try {
//       final pos = await Geolocator.getCurrentPosition(
//         desiredAccuracy: LocationAccuracy.high,
//       );
//       _logic.initialPosition = LatLng(pos.latitude, pos.longitude);
//     } catch (_) {}

//     // 5) Confirma se o ponto escolhido está muito longe -----------------------
//     if (_logic.initialPosition != null) {
//       final ok = await confirmIfFar(
//         context: context,
//         currentLocation: _logic.initialPosition!,
//         chosenPoint: _logic.updatedPosition!,
//       );
//       if (!ok) {
//         // usuário desistiu ➜ restaura UI/estado e sai
//         setState(() {
//           if (isOrigin) {
//             _originController.text = oldText;
//           } else {
//             _destinationController.text = oldText;
//           }
//         });
//         await provider.restoreMapState();
//         return;
//       }
//     }

//     // 6) Persiste a nova posição no provider ----------------------------------
//     if (isOrigin) {
//       provider.originPosition = _logic.updatedPosition;
//     } else {
//       provider.destinationPosition = _logic.updatedPosition;
//     }

//     // 7) Reverse‑geocode para preencher o TextField ---------------------------
//     try {
//       final coords = _logic.updatedPosition!;
//       final placemarks = await placemarkFromCoordinates(
//         coords.latitude,
//         coords.longitude,
//       );
//       if (placemarks.isNotEmpty) {
//         final p = placemarks.first;
//         final formatted = '${p.street}, ${p.subLocality}, ${p.locality}';
//         setState(() {
//           if (isOrigin) {
//             _originController.text = formatted;
//           } else {
//             _destinationController.text = formatted;
//           }
//         });
//       }
//     } catch (e) {
//       debugPrint("Reverse‑geocode pós‑edit falhou: $e");
//     }

//     // 8) Sincroniza lógica interna de rota ------------------------------------
//     _logic
//       ..originPosition = provider.originPosition
//       ..destinationPosition = provider.destinationPosition;

//     // 9) Atualiza o mapa -------------------------------------------------------
//     if (provider.originPosition != null &&
//         provider.destinationPosition != null) {
//       await provider.restoreMapState();
//     } else {
//       await provider.updateMarkersAndCircles();
//     }

//     _checkAndUpdateLocationsReady();
//   }

//   bool _isBottomSheetOpen = false;
//   // coloque o método inteiro no corpo da classe _RideRequestPageState
//   void _exibirMotoristasProximos(List<Map<String, dynamic>> drivers) async {
//     // 1. sincroniza posições atuais
//     final rideProv = Provider.of<RideProvider>(context, listen: false);
//     _logic.originPosition = rideProv.originPosition;
//     _logic.destinationPosition = rideProv.destinationPosition;

//     if (!mounted) return;

//     // 2. evita abrir múltiplas folhas
//     if (_isBottomSheetOpen && MotoristasProximosSheet.isCurrentlyOpen()) {
//       MotoristasProximosSheet.updateDrivers(drivers);
//       return;
//     }

//     setState(() => _isBottomSheetOpen = true);
//     debugPrint("[RideRequestPage] Abrindo MotoristasProximosSheet…");

//     String? sheetResult;
//     try {
//       sheetResult = await MotoristasProximosSheet.show(
//         context,
//         drivers: drivers,
//         logic: _logic,
//         prm: _prm,
//         selectedCar: widget.selectedCar,

//         // ───────── callbacks ─────────
//         onTripAccepted: (resp) {
//           if (!mounted) return;
//           _rideSearchActive = false; // ← ADICIONE
//           Navigator.pop(context, 'internal'); // fecha folha
//           _navigateToTripPage(resp); // vai para TripPage
//         },
//         onDriverRefused: () {
//           // NÃO fecha a folha: continua buscando
//         },
//         onDisconnectRide: () async {
//           /// ① limpa tudo (flags, timers, PRM)
//           await _disconnectRide(); // <-- já seta isRequestingRide = false

//           /// ② fecha a folha, caso ainda esteja aberta
//           if (mounted && Navigator.canPop(context)) {
//             Navigator.of(context).pop('internal');
//           }
//         },
//       );
//     } finally {
//       if (mounted) {
//         setState(() => _isBottomSheetOpen = false);
//         // Só limpa tudo se o usuário arrastou para baixo (sheetResult == null)
//         if (sheetResult == null) await _disconnectRide();
//       }
//       debugPrint("[RideRequestPage] Bottom-sheet fechado.");
//     }
//   }

//   void _navigateToTripPage(Map<String, dynamic> response) {
//     final passengerData = response['passenger'];
//     final driverData = response['passenger']?['driver'] ?? response['driver'];

//     final photoUrl = driverData['driver_photo'];

//     if (passengerData == null || driverData == null) {
//       debugPrint(
//           "[RideRequestPage] ERRO: Dados insuficientes para navegar para a TripPage.");
//       return;
//     }
//     final driverLocation =
//         LatLng(driverData['latitude'], driverData['longitude']);
//     final passengerLocation = LatLng(
//         passengerData['initial_latitude'], passengerData['initial_longitude']);
//     final passengerDestination = LatLng(
//         passengerData['final_latitude'], passengerData['final_longitude']);
//     navigatorKey.currentState?.pushAndRemoveUntil(
//       MaterialPageRoute(
//         builder: (context) => TripPage(
//           driverLocation: driverLocation,
//           passengerLocation: passengerLocation,
//           passengerDestination: passengerDestination,
//           driverName: driverData['name'] ?? 'Motorista Desconhecido',
//           driverId: driverData['id'] ?? -1,
//           vehicleCategory: widget.selectedCar,
//           driverPhotoUrl: photoUrl,
//         ),
//       ),
//       (route) => false,
//     );
//   }

//   Future<void> _handleNoBalance() async {
//     // 1) Esconde overlay/bottom-sheet zerando flags
//     setState(() {
//       isRequestingRide = false;
//       isWaitingDriverAcceptance = false;
//       currentStep = 1;
//     });

//     // 2) Mostra alerta global
//     await PopupHelper.showPaymentAlert(
//       context: context,
//       title: 'Atenção',
//       message: 'Sem saldo suficiente para solicitar a corrida.',
//       onGoToPayment: () {
//         // Se o PopupHelper já faz pushNamed('/paymentScreen'), deixe vazio
//         // Caso precise de algo extra depois de navegar, coloque aqui.
//       },
//       onCancel: () {
//         // Se quiser acionar limpeza extra
//       },
//     );
//   }

//   Future<void> _disconnectRide() async {
//     _rideSearchActive = false; // ← ADICIONE
//     _driverTrackingTimer?.cancel();
//     _driverTrackingTimer = null;
//     _locationUpdateTimer?.cancel();
//     _locationUpdateTimer = null;
//     waitingTimer?.cancel();
//     waitingTimer = null;
//     setState(() {
//       isRequestingRide = false;
//       isWaitingDriverAcceptance = false;
//       currentStep = 1;
//     });
//     _prm.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     debugPrint(
//         "[RideRequestPage] build() - isRequestingRide=$isRequestingRide, isWaitingDriverAcceptance=$isWaitingDriverAcceptance, isDriverConfirmed=$isDriverConfirmed, currentStep=$currentStep");
//     final size = MediaQuery.of(context).size;
//     final screenWidth = MediaQuery.of(context).size.width;
//     final screenHeight = MediaQuery.of(context).size.height;
//     final rideProvider = Provider.of<RideProvider>(context);

//     return Scaffold(
//       body: Stack(
//         children: [
// // Google Map

//           Consumer<RideProvider>(
//             builder: (context, rideProvider, child) {
//               return GoogleMap(
//                 initialCameraPosition: CameraPosition(
//                   target: rideProvider.originPosition ?? LatLng(0, 0),
//                   zoom: 15,
//                 ),

//                 markers: rideProvider.markers,

//                 polylines:
//                     rideProvider.polylines, // Garante que a rota seja exibida

//                 circles: rideProvider.circles,

//                 myLocationEnabled: true, // Garante que os círculos apareçam

//                 onMapCreated: (GoogleMapController controller) async {
//                   rideProvider.mapController = controller;

//                   if (rideProvider.originPosition != null) {
//                     controller.animateCamera(
//                       CameraUpdate.newLatLngZoom(
//                           rideProvider.originPosition!, 15),
//                     );
//                   }

//                   debugPrint("📌 [RideRequestPage] Atualizando mapa...");

//                   await rideProvider.restoreMapState();
//                 },
//               );
//             },
//           ),

//           Positioned(
//             bottom: size.height * 0.11,
//             right: size.width * 0.01,
//             child: FloatingActionButton(
//               backgroundColor: Colors.white,

// // No onPressed do FloatingActionButton "Minha Localização"

//               onPressed: () async {
//                 final currentProvider = Provider.of<RideProvider>(context,
//                     listen:
//                         false); // Renomeado para evitar conflito com o rideProvider do Consumer

//                 await currentProvider.initializeRealTimeLocation();

//                 if (currentProvider.originPosition != null) {
//                   final pos = currentProvider.originPosition!;
//                   final placemarks = await placemarkFromCoordinates(
//                       pos.latitude, pos.longitude);
//                   if (placemarks.isNotEmpty) {
//                     final p = placemarks.first;
//                     _originController.text =
//                         '${p.street}, ${p.subLocality}, ${p.locality}';
//                   } // Atualiza o campo de texto

//                   currentProvider.mapController?.animateCamera(
//                     CameraUpdate.newLatLngZoom(
//                         currentProvider.originPosition!, 15),
//                   );

// // Se o destino já estiver definido, a rota pode ser recalculada

// // e as localizações podem estar prontas

//                   if (currentProvider.destinationPosition != null) {
//                     await currentProvider.restoreMapState();
//                   } else {
//                     await currentProvider
//                         .updateMarkersAndCircles(); // Apenas atualiza o marcador de origem
//                   }
//                 }

//                 _checkAndUpdateLocationsReady(); // <<<< ADICIONE ESTA LINHA
//               },

//               child: const Icon(Icons.my_location, color: Colors.blue),
//             ),
//           ),

// // Caixa de entrada Origem/Destino

//           Positioned(
//             bottom: size.height * 0.685,
//             left: size.width * 0.05,
//             right: size.width * 0.05,
//             child: LocationInputCard(
//               size: size,
//               originController: _originController,
//               destinationController: _destinationController,
//               onEditOrigin: () => _editLocation(isOrigin: true),
//               onEditDestination: () => _editLocation(isOrigin: false),
//             ),
//           ),

// // Botão Confirmar/Cancelar

//           Positioned(
//             bottom: size.height * 0.028,
//             left: size.width * 0.15,
//             right: size.width * 0.15,
//             child: isRequestingRide || isWaitingDriverAcceptance
//                 ? GradientButton(
//                     text: "Cancelar Corrida",
//                     onPressed: () {
//                       debugPrint(
//                           "[RideRequestPage] Botão 'Cancelar Corrida' pressionado.");

//                       setState(() {
//                         isRequestingRide = false;

//                         isWaitingDriverAcceptance = false;

//                         currentStep = 1;
//                       });
//                     },
//                   )
//                 : GradientButton(
//                     text: isDriverConfirmed
//                         ? 'Cancelar Corrida'
//                         : 'Confirmar Corrida',

//                     onPressed: (isDriverConfirmed ||
//                             _areLocationsReady) // Habilita se motorista confirmado OU localizações prontas

//                         ? () {
//                             if (isDriverConfirmed) {
// // Lógica para "Cancelar Corrida" (quando motorista já foi confirmado)

//                               debugPrint(
//                                   "[RideRequestPage] Botão 'Cancelar Corrida' (driver confirmed) pressionado.");

//                               setState(() {
//                                 isDriverConfirmed = false;

//                                 isRequestingRide = false;

//                                 isWaitingDriverAcceptance = false;

//                                 currentStep = 1;
//                               });

//                               _disconnectRide();
//                             } else {
// // Lógica para "Confirmar Corrida"

// // Neste ponto, _areLocationsReady é true, então provider.originPosition e provider.destinationPosition não são nulos.

//                               final provider = Provider.of<RideProvider>(
//                                   context,
//                                   listen: false);

// // Verificação defensiva extra (opcional, pois _areLocationsReady já deveria garantir)

//                               if (provider.originPosition == null ||
//                                   provider.destinationPosition == null) {
//                                 ScaffoldMessenger.of(context).showSnackBar(SnackBar(
//                                     content: Text(
//                                         "Erro: Origem ou destino não definidos. Por favor, tente novamente.")));

//                                 return;
//                               }

//                               setState(() {
//                                 isRequestingRide = true;

//                                 currentStep = 1;
//                               });
//                               _prm.startSearching(
//                                 origin: provider.originPosition!,
//                                 destination: provider.destinationPosition!,
//                                 vehicleCategory: widget.selectedCar,
//                                 onDriversFound: (drivers) {
//                                   if (!mounted) return;

//                                   // 🔄 NEW ─ sincroniza antes de exibir
//                                   _logic.originPosition =
//                                       provider.originPosition;
//                                   _logic.destinationPosition =
//                                       provider.destinationPosition;
//                                   // ──────────────────────────────

//                                   setState(() => currentStep = 2);
//                                   _exibirMotoristasProximos(drivers);
//                                 },
//                                 onError: (err) {
//                                   if (err.code == 'INSUFFICIENT_BALANCE') {
//                                     _handleNoBalance(); // 👈 chama popup/limpeza
//                                   } else {
//                                     // trate outros erros
//                                   }
//                                 },
//                               );
//                             }
//                           }
//                         : null, // Botão desabilitado se não estiver em estado de cancelar OU se localizações não estiverem prontas
//                   ),
//           ),

//           RideRequestStatusOverlay(
//             screenHeight: screenHeight,
//             screenWidth: screenWidth,
//             currentStep: currentStep,
//             opacityAnimation: _opacityAnimation,
//             isRequestingRide: isRequestingRide,
//             isWaitingDriverAcceptance: isWaitingDriverAcceptance,
//             onCancel: () async {
//               debugPrint(
//                   "[RideRequestPage] Botão 'Cancelar Solicitação' pressionado.");

//               await _disconnectRide();

//               setState(() {
//                 isRequestingRide = false;

//                 isWaitingDriverAcceptance = false;

//                 currentStep = 1;
//               });
//             },
//           ),
//         ],
//       ),
//     );
//   }
// }
// =======
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:syt/main.dart';
import 'package:syt/requestRidePage/Ui/popUp/PopUpSaldo.dart';
import 'package:syt/requestRidePage/Ui/popUpConfirm/ConfirmPopUp.dart';
import 'package:syt/requestRidePage/Ui/widgets/currentStep/CurrentStep.dart';
import 'package:syt/requestRidePage/Ui/widgets/driver/MotoristasSheet.dart';
import 'package:syt/requestRidePage/data/provider/determineposition/LogicRide.dart';
import 'package:syt/requestRidePage/Ui/widgets/editLocation/MapEditPage.dart';
import 'package:syt/requestRidePage/data/provider/funcs/RideProvider.dart';
import 'package:syt/requestRidePage/Ui/widgets/editLocation/LocationInputRow.dart';
import 'package:syt/requestRidePage/data/provider/funcs/insertPassenger/PassengerRequestManager.dart';
import 'package:syt/tripPage/Ui/tripPage/TripPage.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/RoutesTripPage.dart';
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

    _prm.setOnDriverRefusedCallback(() {
      if (!mounted || !_rideSearchActive)
        return; // 🚫 folha fechada manualmente

      _rideSearchActive = true; // ← ADICIONE

      setState(() {
        currentStep = 1;
        isWaitingDriverAcceptance = false;
        isRequestingRide = false;
      });
      final provider = Provider.of<RideProvider>(context, listen: false);
      if (provider.originPosition != null &&
          provider.destinationPosition != null) {
        _rideSearchActive = true; // ← garante que o sheet possa abrir
        _prm.startSearching(
          origin: provider.originPosition!,
          destination: provider.destinationPosition!,
          vehicleCategory: widget.selectedCar,
          onDriversFound: (drivers) {
            if (!mounted) return;

            _logic.originPosition = provider.originPosition;
            _logic.destinationPosition = provider.destinationPosition;
            setState(() => currentStep = 2);
            _exibirMotoristasProximos(drivers);
          },
          onError: (err) {},
        );
      } else {
        debugPrint(
            "[RideRequestPage] PRM DriverRefused: Origin/Destination no provider é null.");
      }
    });

    debugPrint(
        "[RideRequestPage] initState() - selectedCar=${widget.selectedCar}, "
        "originCoordinates=${widget.originCoordinates}, destinationCoordinates=${widget.destinationCoordinates}");

    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.4).animate(
      CurvedAnimation(parent: _blinkController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          screenWidth = MediaQuery.of(context).size.width;
          screenHeight = MediaQuery.of(context).size.height;
        });
        _initializeRideDataAndMap();
      }
    });
  }

  @override
  void dispose() {
    _driverTrackingTimer?.cancel();
    _locationUpdateTimer?.cancel();
    waitingTimer?.cancel();
    _blinkController.dispose();
    super.dispose();
    _prm.dispose();
  }

  void _checkAndUpdateLocationsReady() {
    if (!mounted) return;
    final provider = Provider.of<RideProvider>(context, listen: false);
    setState(() {
      _areLocationsReady = provider.originPosition != null &&
          provider.destinationPosition != null;
    });
    debugPrint(
        "[RideRequestPage] _checkAndUpdateLocationsReady: $_areLocationsReady (Provider Origin: ${provider.originPosition}, Provider Dest: ${provider.destinationPosition})");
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
          _rideSearchActive = false; // ← ADICIONE
          Navigator.pop(context, 'internal'); // fecha folha
          _navigateToTripPage(resp); // vai para TripPage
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
    final driverLocation =
        LatLng(driverData['latitude'], driverData['longitude']);
    final passengerLocation = LatLng(
        passengerData['initial_latitude'], passengerData['initial_longitude']);
    final passengerDestination = LatLng(
        passengerData['final_latitude'], passengerData['final_longitude']);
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
      (route) => false,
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
    setState(() {
      isRequestingRide = false;
      isWaitingDriverAcceptance = false;
      currentStep = 1;
    });
    _prm.dispose();
  }

  @override
  Widget build(BuildContext context) {
    debugPrint(
        "[RideRequestPage] build() - isRequestingRide=$isRequestingRide, isWaitingDriverAcceptance=$isWaitingDriverAcceptance, isDriverConfirmed=$isDriverConfirmed, currentStep=$currentStep");
    final size = MediaQuery.of(context).size;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final rideProvider = Provider.of<RideProvider>(context);

    return Scaffold(
      body: Stack(
        children: [
// Google Map

          Consumer<RideProvider>(
            builder: (context, rideProvider, child) {
              return GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: rideProvider.originPosition ?? LatLng(0, 0),
                  zoom: 15,
                ),

                markers: rideProvider.markers,

                polylines:
                    rideProvider.polylines, // Garante que a rota seja exibida

                circles: rideProvider.circles,
                myLocationButtonEnabled: false, //  ← remove o botão padrão

                myLocationEnabled: true, // Garante que os círculos apareçam

                onMapCreated: (GoogleMapController controller) async {
                  rideProvider.mapController = controller;

                  if (rideProvider.originPosition != null) {
                    controller.animateCamera(
                      CameraUpdate.newLatLngZoom(
                          rideProvider.originPosition!, 15),
                    );
                  }

                  debugPrint("📌 [RideRequestPage] Atualizando mapa...");

                  await rideProvider.restoreMapState();
                },
              );
            },
          ),
          Positioned(
            bottom: size.height * 0.1075,
            right: size.width * 0.018,
            child: FloatingActionButton.small(
              backgroundColor: Colors.white,
              onPressed: () async {
                final currentProvider = Provider.of<RideProvider>(context,
                    listen:
                        false); // Renomeado para evitar conflito com o rideProvider do Consumer
                await currentProvider.initializeRealTimeLocation();
                if (currentProvider.originPosition != null) {
                  if (mounted)
                    _originController.text = await _logic.getAddressFromLatLng(
                        currentProvider.originPosition!.latitude,
                        currentProvider.originPosition!
                            .longitude); // Atualiza o campo de texto
                  currentProvider.mapController?.animateCamera(
                    CameraUpdate.newLatLngZoom(
                        currentProvider.originPosition!, 15),
                  );
                  if (currentProvider.destinationPosition != null) {
                    await currentProvider.restoreMapState();
                  } else {
                    await currentProvider
                        .updateMarkersAndCircles(); // Apenas atualiza o marcador de origem
                  }
                }
                _checkAndUpdateLocationsReady(); // <<<< ADICIONE ESTA LINHA
              },
              child: const Icon(Icons.my_location, color: Colors.blue),
            ),
          ),

// Caixa de entrada Origem/Destino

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

// Botão Confirmar/Cancelar

          Positioned(
            bottom: size.height * 0.028,
            left: size.width * 0.15,
            right: size.width * 0.15,
            child: isRequestingRide || isWaitingDriverAcceptance
                ? GradientButton(
                    text: "Cancelar Corrida",
                    onPressed: () {
                      debugPrint(
                          "[RideRequestPage] Botão 'Cancelar Corrida' pressionado.");

                      setState(() {
                        isRequestingRide = false;

                        isWaitingDriverAcceptance = false;

                        currentStep = 1;
                      });
                    },
                  )
                : GradientButton(
                    text: isDriverConfirmed
                        ? 'Cancelar Corrida'
                        : 'Confirmar Corrida',

                    onPressed: (isDriverConfirmed ||
                            _areLocationsReady) // Habilita se motorista confirmado OU localizações prontas

                        ? () {
                            if (isDriverConfirmed) {
// Lógica para "Cancelar Corrida" (quando motorista já foi confirmado)

                              debugPrint(
                                  "[RideRequestPage] Botão 'Cancelar Corrida' (driver confirmed) pressionado.");

                              setState(() {
                                isDriverConfirmed = false;

                                isRequestingRide = false;

                                isWaitingDriverAcceptance = false;

                                currentStep = 1;
                              });

                              _disconnectRide();
                            } else {
// Lógica para "Confirmar Corrida"

// Neste ponto, _areLocationsReady é true, então provider.originPosition e provider.destinationPosition não são nulos.

                              final provider = Provider.of<RideProvider>(
                                  context,
                                  listen: false);

// Verificação defensiva extra (opcional, pois _areLocationsReady já deveria garantir)

                              if (provider.originPosition == null ||
                                  provider.destinationPosition == null) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                    content: Text(
                                        "Erro: Origem ou destino não definidos. Por favor, tente novamente.")));

                                return;
                              }

                              setState(() {
                                isRequestingRide = true;

                                currentStep = 1;
                              });
                              _prm.startSearching(
                                origin: provider.originPosition!,
                                destination: provider.destinationPosition!,
                                vehicleCategory: widget.selectedCar,
                                onDriversFound: (drivers) {
                                  if (!mounted) return;

                                  // 🔄 NEW ─ sincroniza antes de exibir
                                  _logic.originPosition =
                                      provider.originPosition;
                                  _logic.destinationPosition =
                                      provider.destinationPosition;
                                  // ──────────────────────────────

                                  setState(() => currentStep = 2);
                                  _exibirMotoristasProximos(drivers);
                                },
                                onError: (err) {
                                  if (err.code == 'INSUFFICIENT_BALANCE') {
                                    _handleNoBalance(); // 👈 chama popup/limpeza
                                  } else {
                                    // trate outros erros
                                  }
                                },
                              );
                            }
                          }
                        : null, // Botão desabilitado se não estiver em estado de cancelar OU se localizações não estiverem prontas
                  ),
          ),

          RideRequestStatusOverlay(
            screenHeight: screenHeight,
            screenWidth: screenWidth,
            currentStep: currentStep,
            opacityAnimation: _opacityAnimation,
            isRequestingRide: isRequestingRide,
            isWaitingDriverAcceptance: isWaitingDriverAcceptance,
            onCancel: () async {
              debugPrint(
                  "[RideRequestPage] Botão 'Cancelar Solicitação' pressionado.");

              await _disconnectRide();

              setState(() {
                isRequestingRide = false;

                isWaitingDriverAcceptance = false;

                currentStep = 1;
              });
            },
          ),
        ],
      ),
    );
  }
}
