import 'dart:async';
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geocoding/geocoding.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/chat/data/provider/chat_manager.dart';
import 'package:syt/chat/data/service/unusead_chat_listeners.dart';
import 'package:syt/historyTrips/data/service/HistoryService.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/Ui/widgets/DrawerBadget.dart';
import 'package:syt/passengerHomeScreen/data/provider/AnimateCamera.dart';
import 'package:syt/passengerHomeScreen/data/service/PassengerService.dart';
import 'package:syt/passengerHomeScreen/data/service/PermissionContacts.dart';
import 'package:syt/requestRidePage/data/provider/determineposition/LogicRide.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/passengerHomeScreen/Ui/adress/AdressService.dart';
import 'package:syt/passengerHomeScreen/Ui/widgets/AdressInput.dart';
import 'package:syt/passengerHomeScreen/Ui/widgets/CarOptionCard.dart';
import 'package:syt/destinationList/Ui/destionation_list.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/DrawerConfig.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/settings/settings_menu.dart';
import 'package:syt/requestRidePage/Ui/RideRequestPage.dart';
import 'package:syt/requestRidePage/data/provider/funcs/RideProvider.dart';
import 'package:syt/reviewTrips/Ui/review_page.dart';
import 'package:syt/reviewTrips/data/service/ReviewService.dart';
import 'package:syt/tripPage/Ui/tripPage/TripPage.dart';

class PassengerHomeScreenState extends State<PassengerHomeScreen> {
  late RideRequestLogic _logic;
  late final String selectedCar;
  GoogleMapController? _mapController;
  final TextEditingController _addressController = TextEditingController();
  final PermissionService _locationService = PermissionService();
  String _selectedCar = '';

  LatLng _currentPosition = const LatLng(0, 0);
  LatLng? _selectedDestination;
  Set<Marker> _markers = {};
  final String API = dotenv.env['APIMAPS'] ?? '';
  bool _isOnSettingsPage = false;
  bool _isOnMainMenu = true;
  double _travelRadius = 2.0;
  bool _showTravelRadiusSlider = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isInTrip = false;
  final TextEditingController _originController = TextEditingController();
  StreamSubscription<Position>? _positionStreamSubscription;
  final String driverName = 'Default Driver';
  bool _locationGranted = false;

  // Constante para o zoom padrão do mapa
  static const double _defaultZoom = 15.0;
  final Completer<GoogleMapController> _mapReady = Completer();

  late final AnimateCamera _locProv;

  late PassengerChatListenerService _chatListenerService;

@override
void initState() {
  super.initState();
  _chatListenerService = PassengerChatListenerService();

  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (!mounted) return;

    final unreadProvider = context.read<PassengerUnreadMessagesProvider>();
    final notificationsBox = await Hive.openBox<AppNotification>('notifications');
    final timestampsBox = await Hive.openBox<String>('lastProcessedMessageTimestamps');

    await _chatListenerService.setup(
      unreadProvider: unreadProvider,
      notificationsBox: notificationsBox,
      timestampsBox: timestampsBox,
      // opcional: loggedInUserEmailParam: 'usuario@exemplo.com',
    );
  });

  _locProv = context.read<AnimateCamera>();

  // escuta as mudanças assim que o mapa estiver pronto
  _mapReady.future.then((_) {
    _locProv.addListener(() {
      final pos = _locProv.current;
      if (pos != null) {
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(pos, _defaultZoom),
        );
      }
    });
  });

  _solicitarPermissoes();
  _ensureLocation();
  _initPendingReviewCheck();
}

//   Future<void> _setupChatListenersForPassenger() async {
//   debugPrint(
//       "[PassengerHomeScreen_ChatListener] ETAPA 1: Iniciando _setupChatListenersForPassenger...");

//   // Obter email do usuário atual do SharedPreferences (CORRETO AQUI)
//   final prefs = await SharedPreferences.getInstance();
//   final String currentUserEmail = prefs.getString('user_email') ?? '';
//   debugPrint(
//       "[PassengerHomeScreen_ChatListener] Email do usuário atual: $currentUserEmail");

//   // 1. Reabrir conexões ativas de chat
//   await PassengerChatManager.openAllActive();
//   debugPrint(
//       "[PassengerHomeScreen_ChatListener] ETAPA 2: PassengerChatManager.openAllActive() concluído.");

//   // 2. Obter histórico de viagens
//   final history = await HistoryService.getTravelHistory();

//   if (!mounted) {
//     debugPrint(
//         "[PassengerHomeScreen_ChatListener] Widget não montado após obter histórico. Saindo.");
//     return;
//   }

//   if (history == null) {
//     debugPrint(
//         "[PassengerHomeScreen_ChatListener] Histórico é nulo. Saindo.");
//     return;
//   }

//   if (history.isEmpty) {
//     debugPrint(
//         "[PassengerHomeScreen_ChatListener] Histórico vazio. Nada a fazer.");
//     return;
//   }

//   final unreadMessagesProviderInstance =
//       Provider.of<PassengerUnreadMessagesProvider>(context, listen: false);

//   for (var tripData in history) {
//     final int? travelId = tripData['travel_id'] as int?;
//     final String chatName = tripData['driver_name'] as String? ??
//         'Chat da Viagem #${travelId ?? "Desconhecido"}';
//     final String? startDateString = tripData['start_date'] as String?;

//     if (travelId == null || startDateString == null) {
//       debugPrint(
//           "[PassengerHomeScreen_ChatListener] Dados incompletos para viagem. Pulando.");
//       continue;
//     }

//     final DateTime? tripStartTime = DateTime.tryParse(startDateString);
//     if (tripStartTime == null) {
//       debugPrint(
//           "[PassengerHomeScreen_ChatListener] Data inválida para viagem #$travelId. Pulando.");
//       continue;
//     }

//     final DateTime chatShouldExpireTime =
//         tripStartTime.add(const Duration(hours: 24));
//     if (DateTime.now().isAfter(chatShouldExpireTime)) {
//       debugPrint(
//           "[PassengerHomeScreen_ChatListener] Chat para viagem #$travelId expirou. Pulando.");
//       continue;
//     }

//     debugPrint(
//         "[PassengerHomeScreen_ChatListener] Configurando listener para viagem #$travelId.");

//     try {
//       var subscription = PassengerChatManager.streamFor(travelId).listen(
//         (chatMessageString) { // Callback SÍNCRONO
//           debugPrint(
//               "[PassengerHomeScreen_ChatListener] Mensagem recebida para #$travelId: $chatMessageString");

//           if (!mounted) {
//             debugPrint(
//                 "[PassengerHomeScreen_ChatListener] Widget desmontado ao receber mensagem para #$travelId. Ignorando.");
//             return;
//           }

//           Map<String, dynamic>? messageData;
//           if (chatMessageString.trim().startsWith('{')) {
//             try {
//               messageData = jsonDecode(chatMessageString);
//             } catch (e) {
//               debugPrint(
//                   "[PassengerHomeScreen_ChatListener] Falha ao decodificar JSON para mensagem #$travelId: $e. Conteúdo: $chatMessageString");
//               // messageData permanecerá null
//             }
//           }

//           String senderEmail = '';
//           String messageText = chatMessageString; // Valor padrão é a string completa recebida

//           if (messageData != null) {
//             senderEmail =
//                 (messageData['user'] ?? '').toString().toLowerCase().trim();
//             messageText = messageData['message'] ?? chatMessageString; // Extrai o texto específico da mensagem
//           }
//           // Se messageData for null (não era JSON ou falhou o parse):
//           // - senderEmail continuará ''
//           // - messageText continuará sendo a chatMessageString original (que pode ser apenas texto)

//           // Utiliza a variável 'currentUserEmail' obtida no escopo externo.
//           final currentUserEmailNormalized =
//               currentUserEmail.toLowerCase().trim();

//           // Se for mensagem do próprio usuário, ignora notificações e contagem de não lidas.
//           if (currentUserEmailNormalized.isNotEmpty &&
//               senderEmail == currentUserEmailNormalized) {
//             debugPrint(
//                 "[PassengerHomeScreen_ChatListener] Mensagem do próprio usuário ($senderEmail) para #$travelId ignorada. Não notificando.");
//             return; // Não processa mais esta mensagem para notificações/contagem.
//           }

//           // Incrementa contagem de mensagens não lidas (APENAS para mensagens de OUTROS)
//           unreadMessagesProviderInstance.incrementUnreadCount(travelId);

//           // Lógica para decidir se mostra a notificação PUSH
//           bool showPushNotification = true;
//           final int? currentFocusedTripId =
//               unreadMessagesProviderInstance.focusedTripPageId;
//           final int? currentOpenedChatId =
//               unreadMessagesProviderInstance.openedChatSheetId;

//           if (currentOpenedChatId == travelId) {
//             showPushNotification = false;
//             debugPrint(
//                 "[PassengerHomeScreen_NotificationLogic] Chat aberto para #$travelId. Notificação suprimida.");
//           } else if (currentFocusedTripId != null) {
//             if (currentFocusedTripId != travelId) {
//               showPushNotification = false;
//               debugPrint(
//                   "[PassengerHomeScreen_NotificationLogic] Tela de outra viagem (#$currentFocusedTripId) em foco. Notificação suprimida para #$travelId.");
//             } else {
//               // Tela da viagem correta está aberta, mas o chat específico pode estar fechado.
//               debugPrint(
//                   "[PassengerHomeScreen_NotificationLogic] Tela da viagem #$travelId aberta, chat fechado. Notificação permitida.");
//             }
//           } else {
//             debugPrint(
//                 "[PassengerHomeScreen_NotificationLogic] Nenhuma tela de viagem/chat em foco. Notificação permitida para #$travelId.");
//           }

//           if (showPushNotification) {
//             // Usa 'messageText' que foi processado (seja do JSON ou a string original)
//             String notificationTitle = "$chatName (Viagem #$travelId)";
//             // String notificationBody = messageText; // 'messageText' já contém o valor correto.
//                                                 // A linha anterior 'messageData?['message']?.toString() ?? '' ' é redundante se messageText já é o fallback.
//                                                 // Para ser explícito como no seu código original:
//             String notificationBody = messageData?['message']?.toString() ?? messageText; // Se messageData for null ou não tiver 'message', usa messageText (que é chatMessageString nesse caso)


//             NotificationService.showNotification(
//               id: travelId, // Considere se este ID precisa ser mais único para evitar sobreposição de notificações se não for desejado.
//               title: notificationTitle,
//               body: notificationBody,
//               payload: '{"type": "chat_passenger", "travel_id": $travelId}',
//               channelId: 'passenger_chat_messages',
//               channelName: 'Mensagens de Viagem (Passageiro)',
//               channelDescription:
//                   'Notificações de mensagens de motoristas durante viagens.',
//               threadIdentifier: "chat_passenger_$travelId",
//             );
//             debugPrint(
//                 "[PassengerHomeScreen_ChatListener] Notificação PUSH disparada para #$travelId.");
//           }
//         },
//         onError: (error) {
//           debugPrint(
//               "[PassengerHomeScreen_ChatListener] Erro no stream para #$travelId: $error");
//         },
//         onDone: () {
//           debugPrint(
//               "[PassengerHomeScreen_ChatListener] Stream para #$travelId concluído.");
//         },
//       );

//       if (mounted) {
//         _chatSubscriptions.add(subscription);
//       } else {
//         subscription.cancel();
//         debugPrint(
//             "[PassengerHomeScreen_ChatListener] Widget desmontado após criar subscription para #$travelId. Subscription cancelada.");
//       }
//     } catch (e) {
//       debugPrint(
//           "[PassengerHomeScreen_ChatListener] Exceção ao configurar listener para #$travelId: $e");
//     }
//   }

//   debugPrint("[PassengerHomeScreen_ChatListener] Setup completo.");
// }
  
  
  
  
  
  final List<StreamSubscription> _chatSubscriptions = [];

  void _initPendingReviewCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingReview();
    });
  }

  Future<void> _checkPendingReview() async {
    final pendingId = await ReviewService.fetchPendingTravelId();
    debugPrint('pendingId recebido: $pendingId');
    if (pendingId != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewPage(travelId: pendingId),
        ),
      );
    }
  }

  Future<void> _solicitarPermissoes() async {
    final ok = await Permission.location.request().isGranted;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permissão de localização é necessária.')),
      );
      return;
    }

    // inicia o stream de localização do provider
    context.read<AnimateCamera>().start();

    // força rebuild para ligar a bolinha
    setState(() => _locationGranted = true);
  }

  Future<void> _ensureLocation() async {
    // 1. garante que o mapa já foi criado
    await _mapReady.future;

    // 2. obtém posição inicial
    Position pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    _currentPosition = LatLng(pos.latitude, pos.longitude);
    _originController.text = await getAddressFromLatLng(_currentPosition);

    // 3. move a câmera
    _mapController!.animateCamera(
      CameraUpdate.newLatLngZoom(_currentPosition, _defaultZoom),
    );

    // 4. começa o stream contínuo
    _startListeningToLocation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sendPassengerRequest();
    });
  }

  /* ------------------------------------------------------------------ */
  /*  STREAM DE LOCALIZAÇÃO CONTÍNUA                                     */
  /* ------------------------------------------------------------------ */

  void _startListeningToLocation() {
    _positionStreamSubscription?.cancel(); // evita streams duplicados
    _positionStreamSubscription =
        Geolocator.getPositionStream().listen((Position p) {
      _currentPosition = LatLng(p.latitude, p.longitude);
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(_currentPosition, _defaultZoom),
      );
      setState(() {}); // atualiza widgets dependentes
    });
  }

  Future<String> getAddressFromLatLng(LatLng position) async {
    debugPrint("[PassengerHomeScreen] _getAddressFromLatLng() chamado.");
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];

        String street = place.thoroughfare ?? ''; // Nome da rua
        String streetNumber = place.subThoroughfare ?? ''; // Número da casa
        String city = place.locality ?? ''; // Cidade
        String postalCode = place.postalCode ?? ''; // CEP
        String country = place.country ?? ''; // País

        // Evita duplicação se a rua já contém o número
        if (streetNumber.isNotEmpty && street.contains(streetNumber)) {
          streetNumber = '';
        }

        // Monta o endereço formatado corretamente
        String fullStreet =
            streetNumber.isNotEmpty ? "$street $streetNumber" : street;

        return fullStreet.isNotEmpty
            ? "$fullStreet, $city, $postalCode, $country".trim()
            : "$city, $postalCode, $country".trim();
      }
    } catch (e) {
      debugPrint("[PassengerHomeScreen] Erro ao converter coordenadas: $e");
    }
    return "Endereço não encontrado";
  }

  Future<void> _sendPassengerRequest() async {
    debugPrint("[PassengerHomeScreen] _sendPassengerRequest() chamado.");
    if (_currentPosition == null) {
      debugPrint(
          "[PassengerHomeScreen] Localização atual não definida. Abortando.");
      return;
    }

    try {
      debugPrint(
          "[PassengerHomeScreen] Enviando localização atual para a API: $_currentPosition");

      // Chama o helper que já envia 'SytComf' como vehicle_category
      final response = await PassengerService.requestTravelComfort(
        initialLatitude: _currentPosition.latitude,
        initialLongitude: _currentPosition.longitude,
        finalLatitude: _currentPosition.latitude,
        finalLongitude: _currentPosition.longitude,
        maxDistance: 5000,
      );

      debugPrint("[PassengerHomeScreen] Resposta da API: $response");

      // Verifica se há erro
      if (response.containsKey('error')) {
        final errorMessage = response['error'].toString();
        debugPrint(
            "[PassengerHomeScreen] Erro na resposta da API: $errorMessage");
        if (errorMessage.contains("404")) {
          debugPrint("[PassengerHomeScreen] Nenhum motorista disponível.");
        }
        return;
      }

      // Se o passageiro já estiver em uma corrida ativa, vai para a TripPage
      if (response['passenger'] != null &&
          response['passenger']['in_trip'] == true) {
        final p = response['passenger'];
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TripPage(
              passengerLocation: LatLng(
                p['initial_latitude'],
                p['initial_longitude'],
              ),
              passengerDestination: LatLng(
                p['final_latitude'],
                p['final_longitude'],
              ),
              driverLocation: LatLng(
                p['driver']['latitude'],
                p['driver']['longitude'],
              ),
              driverName: p['driver']['name'],
              driverId: p['driver']['id'],
              vehicleCategory: 'SytComf', // já embutido no helper
            ),
          ),
        );
      } else {
        debugPrint("[PassengerHomeScreen] Passageiro não está em uma corrida.");
      }
    } catch (e) {
      debugPrint("[PassengerHomeScreen] Erro na solicitação: $e");
    }
  }

  void _onMapTap(LatLng position) async {
    debugPrint(
        "[PassengerHomeScreen] _onMapTap() chamado com posição: $position");

    // Obtém o endereço detalhado da posição clicada
    String formattedAddress = await getAddressFromLatLng(position);

    if (formattedAddress == "Endereço não encontrado" ||
        formattedAddress.isEmpty) {
      formattedAddress =
          "Lat: ${position.latitude.toStringAsFixed(5)}, Lng: ${position.longitude.toStringAsFixed(5)}";
    }

    debugPrint("[PassengerHomeScreen] Endereço formatado: $formattedAddress");

    setState(() {
      _selectedDestination = position; // Guarda apenas as coordenadas
      _addressController.text =
          formattedAddress; // Mostra o endereço ao usuário

      // Atualiza marcadores
      _markers.clear(); // Remove todos os marcadores anteriores
      _markers.add(
        Marker(
          markerId: const MarkerId("selected_destination"),
          position: position,
          infoWindow: InfoWindow(title: "Destino", snippet: formattedAddress),
          icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueRed), // Opcional: cor diferente
        ),
      );
    });

    // Agora, atualize a rota após o novo destino ser selecionado
    final provider = Provider.of<RideProviderA>(context, listen: false);
    provider.destinationPosition = position; // Atualiza o destino
    provider.fetchRoute(); // Recalcula a rota
  }

  Future<LatLng?> _getCoordinatesFromAddress(String address) async {
    debugPrint("[PassengerHomeScreen] _getCoordinatesFromAddress() chamado.");
    final addressTrimmed = address.trim();
    if (addressTrimmed.isEmpty) {
      debugPrint("Endereço vazio. Não é possível buscar coordenadas.");
      return null;
    }

    final apiKey = dotenv.env['TOMTOM_API_KEY'] ?? '';
    if (apiKey.isEmpty) {
      debugPrint("Chave TomTom ausente.");
      return null;
    }

    final uri = Uri.parse(
      'https://api.tomtom.com/search/2/geocode/'
      '${Uri.encodeComponent(addressTrimmed)}.json'
      '?key=$apiKey'
      '&limit=1'
      '&language=pt-PT', // ajuste se precisar de outro idioma
    );

    try {
      debugPrint(
          "[PassengerHomeScreen] Buscando coordenadas (TomTom) para: $addressTrimmed");
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null && data['results'].isNotEmpty) {
          final pos = data['results'][0]['position'];
          final lat = pos['lat'] as double?;
          final lon = pos['lon'] as double?;
          if (lat != null && lon != null) {
            debugPrint(
                "[PassengerHomeScreen] Coordenadas encontradas: ($lat, $lon)");
            return LatLng(lat, lon);
          }
        } else {
          debugPrint(
              "Nenhum resultado encontrado para o endereço: $addressTrimmed");
        }
      } else {
        debugPrint("Erro TomTom: ${response.statusCode}");
        debugPrint("Resposta: ${response.body}");
      }
    } catch (e) {
      debugPrint("Exceção ao buscar coordenadas: $e");
    }
    return null;
  }

  // Função para fechar o overlay do AddressInput
  void _removeOverlay() {
    debugPrint("[PassengerHomeScreen] _removeOverlay() chamado.");
  }

  @override
  void dispose() {
    debugPrint("[PassengerHomeScreen] dispose() chamado.");

    // 1. Dispose dos TextEditingControllers do Passageiro
    _addressController.dispose();
    _originController.dispose();
    debugPrint("[PassengerHomeScreen] TextEditingControllers disposed.");

    // 2. Cancele a StreamSubscription de posição do Passageiro
    _positionStreamSubscription?.cancel();
    debugPrint("[PassengerHomeScreen] PositionStreamSubscription canceled.");

    // 3. Libere a referência do GoogleMapController
    _mapController =
        null; // Geralmente o widget do mapa cuida do dispose do controller em si.
    debugPrint("[PassengerHomeScreen] GoogleMapController reference released.");

    // 4. Cancele as StreamSubscriptions de chat do Passageiro
    debugPrint(
        "[PassengerHomeScreen] Disposing chat subscriptions (${_chatSubscriptions.length}).");
    for (var sub in _chatSubscriptions) {
      sub.cancel();
    }
    _chatSubscriptions.clear();

    // 5. Pare o AnimateCamera provider (que foi iniciado com .start())
    try {
      final locProv = context.read<
          AnimateCamera>(); // ou use a variável de instância _locProv se ainda for válida e acessível
      // Assumindo que 'stop()' é o método correto em AnimateCamera
      debugPrint(
          "[PassengerHomeScreen] AnimateCamera provider .stop() called.");
    } catch (e) {
      debugPrint(
          "[PassengerHomeScreen] Error calling .stop() on AnimateCamera: $e");
    }

    super.dispose();
    debugPrint("[PassengerHomeScreen] super.dispose() called.");
  }

  @override
  Widget build(BuildContext context) {
    final bool isCarSelected = _selectedCar.isNotEmpty;
    bool _isRequesting = false; // nova flag de controle
    final unreadCount =
        context.watch<PassengerUnreadMessagesProvider>().totalUnreadMessages;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final unreadProvider = context.watch<PassengerUnreadMessagesProvider>();
    final int totalUnreadCount = unreadProvider.totalUnreadMessages;
    return WillPopScope(
      // Retornando `false` faz com que o pop seja bloqueado:
      onWillPop: () async => false,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: SizedBox(
          width: screenWidth * 0.7,
          child: Drawer(
            backgroundColor: Colors.transparent,
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    color: Colors.white,
                    child: _isOnMainMenu
                        ? DrawerConfig(onSettingsTap: _navigateToSettings)
                        : _isOnSettingsPage
                            ? SettingsMenu(
                                onBackTap: _navigateBackToMainMenu,
                                onTravelRadiusTap: () {
                                  Navigator.pop(context);
                                },
                              )
                            : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: GestureDetector(
          onTap: _removeOverlay, // Fecha o overlay se tocar fora
          child: Stack(
            children: [
              Container(
                color: Colors.white,
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _currentPosition,
                    zoom: _defaultZoom,
                  ),
                  myLocationEnabled: _locationGranted,
                  myLocationButtonEnabled: true,
                  markers: _markers,
                  onMapCreated: (controller) {
                    _mapController = controller;

                    // 🚀 avisa que o mapa está pronto
                    if (!_mapReady.isCompleted) {
                      _mapReady.complete(controller);
                    }

                    // (opcional) se já tiver _currentPosition atualizado, reposiciona
                    if (_currentPosition != null &&
                        _currentPosition != const LatLng(0, 0)) {
                      _mapController!.moveCamera(
                        CameraUpdate.newLatLngZoom(
                            _currentPosition, _defaultZoom),
                      );
                    }
                  },
                  onTap: _onMapTap,
                ),
              ),
              HamburgerWithBadge(
                unreadCount: unreadCount,
                onTap: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              // 3) Conteúdo do rodapé (CarOptionsList + AddressInput + DestinationsList)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  // Reduzi o padding vertical para aproximar mais o conteúdo
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 5,
                        offset: const Offset(0, 3),
                      ),
                    ],
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Column(
                    mainAxisSize:
                        MainAxisSize.min, // só ocupa o espaço necessário
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CarOptionsList(
                        selectedCar: _selectedCar,
                        onSelectCar: (car) {
                          setState(() {
                            _selectedCar = (_selectedCar != car) ? car : '';
                          });
                        },
                        size: MediaQuery.of(context).size,
                      ),
                      // Reduzi o SizedBox de 8 para 4
                      const SizedBox(height: 4),
                      AddressInput(
                        controller: _addressController,
                        onSubmitted: (address) async {
                          if (address.isNotEmpty) {
                            final coords =
                                await _getCoordinatesFromAddress(address);
                            if (coords != null) {
                              debugPrint("Coordenadas do destino: $coords");
                              setState(() {
                                _selectedDestination = coords; // Atualize aqui
                              });
                            }
                          }
                        },
                        onDismiss: () {
                          debugPrint("Overlay de sugestões foi fechado");
                        },
                        size: MediaQuery.of(context).size,
                        apiKey: dotenv.env['TOMTOM_API_KEY'] ?? '',
                      ),
                      const SizedBox(height: 4),
                      DestinationsList(
                        controller: _addressController,
                        onSelectDestination: (destination) {
                          setState(() {
                            _addressController.text = destination;
                          });
                        },
                        size: MediaQuery.of(context).size,
                        scaffoldKey: _scaffoldKey,
                        onSettingsTap: _openDrawerWithSettings,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: isCarSelected && !_isRequesting
              ? () async {
                  setState(() {
                    _isRequesting = true; // bloqueia cliques enquanto processa
                  });

                  try {
                    debugPrint(
                        "[PassengerHomeScreen] Confirmar Corrida pressionado.");

                    // 1) Se ainda não tiver destino, tenta obter pelas sugestões
                    if (_selectedDestination == null &&
                        _addressController.text.isNotEmpty) {
                      final coords = await _getCoordinatesFromAddress(
                          _addressController.text);
                      if (coords != null) {
                        setState(() => _selectedDestination = coords);
                      }
                    }

                    if (_selectedDestination == null) {
                      debugPrint(
                          "[PassengerHomeScreen] Nenhum destino selecionado.");
                      return;
                    }

                    // 2) Chama a API passando o tipo de carro selecionado
                    final response = await PassengerService.requestTravel(
                      initialLatitude: _currentPosition.latitude,
                      initialLongitude: _currentPosition.longitude,
                      finalLatitude: _selectedDestination!.latitude,
                      finalLongitude: _selectedDestination!.longitude,
                      maxDistance: 5000,
                      vehicleCategory: _selectedCar,
                    );
                    debugPrint(
                        "[PassengerHomeScreen] Resposta da API: $response");

                    // 3) Navega para a tela de solicitação de corrida
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RideRequestPage(
                          selectedCar: _selectedCar,
                          originCoordinates: _currentPosition,
                          destinationCoordinates: _selectedDestination!,
                          originAddress: _originController.text,
                          destinationAddress: _addressController.text,
                        ),
                      ),
                    );
                  } finally {
                    setState(() {
                      _isRequesting = false; // libera clique ao finalizar
                    });
                  }
                }
              : null, // desabilita se não escolheu carro ou estiver processando
          child: _isRequesting
              ? const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                )
              : const Icon(Icons.directions_car, color: Colors.white),
          backgroundColor:
              isCarSelected && !_isRequesting ? Colors.blue : Colors.grey,
        ),
        floatingActionButtonLocation:
            _isInTrip ? FloatingActionButtonLocation.centerFloat : null,
      ),
    );
  }

  void _navigateToSettings() {
    debugPrint("[PassengerHomeScreen] Navegando para configurações.");
    setState(() {
      _isOnSettingsPage = true;
      _isOnMainMenu = false;
    });
  }

  void _openDrawerWithSettings() {
    _scaffoldKey.currentState?.openDrawer();
    _navigateToSettings();
  }

  void _navigateBackToMainMenu() {
    debugPrint("[PassengerHomeScreen] Navegando de volta ao menu principal.");
    setState(() {
      _isOnSettingsPage = false;
      _isOnMainMenu = true;
    });
  }
}
