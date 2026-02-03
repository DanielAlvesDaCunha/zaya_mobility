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
import 'package:syt/feature/chat/data/provider/chat_manager.dart';
import 'package:syt/feature/chat/data/provider/chat_orchestrator.dart';
import 'package:syt/logout/Ui/logout_config.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/Ui/widgets/DrawerBadget.dart';
import 'package:syt/passengerHomeScreen/data/provider/AnimateCamera.dart';
import 'package:syt/passengerHomeScreen/data/service/PassengerService.dart';
import 'package:syt/passengerHomeScreen/data/service/PermissionContacts.dart';
import 'package:syt/popUp/notDriver/not_passenger_pop_up.dart';
import 'package:syt/requestRidePage/data/provider/determineposition/logic_ride.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/passengerHomeScreen/Ui/widgets/AdressInput.dart';
import 'package:syt/passengerHomeScreen/Ui/widgets/CarOptionCard.dart';
import 'package:syt/destinationList/Ui/destionation_list.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/drawer_config.dart';
import 'package:syt/drawer/Ui/widgetsDrawer/settings/settings_menu.dart';
import 'package:syt/requestRidePage/Ui/ride_request_page.dart';
import 'package:syt/requestRidePage/data/provider/funcs/ride_provider.dart';
import 'package:syt/reviewTrips/Ui/review_page.dart';
import 'package:syt/reviewTrips/data/service/review_service.dart';
import 'package:syt/tripPage/Ui/tripPage/trip_page.dart';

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
  bool _isRequesting = false; // Flag para prevenir múltiplos cliques no FAB
  
  // Constante para o zoom padrão do mapa
  static const double _defaultZoom = 15.0;
  final Completer<GoogleMapController> _mapReady = Completer();

  late final AnimateCamera _locProv;

  late final PassengerChatOrchestrator _chatOrchestrator; // <<< MUDANÇA

   @override
  void initState() {
    super.initState();
    _chatOrchestrator = PassengerChatOrchestrator(); // <<< MUDANÇA

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      // As dependências continuam as mesmas
      final unreadProvider = context.read<PassengerUnreadMessagesProvider>();
      final notificationsBox =
          await Hive.openBox<AppNotification>('notifications');

      // O Orquestrador agora se chama 'initialize' e não precisa mais do timestampsBox
      // pois essa lógica foi simplificada ou internalizada.
      await _chatOrchestrator.initialize(
        // <<< MUDANÇA
        unreadProvider: unreadProvider,
        notificationsBox: notificationsBox,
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

  bool _isShowingNotPassengerDialog = false;

  // ▼▼▼ ADICIONE ESTA NOVA FUNÇÃO ▼▼▼
  void _onNotAPassengerError() {
    if (_isShowingNotPassengerDialog) return;

    setState(() {
      _isShowingNotPassengerDialog = true;
    });

    // Pare processos específicos da tela, se houver
    _positionStreamSubscription?.cancel();

    // Chame o pop-up externo, passando a lógica de logout
    showNotAPassengerPopup(context, () {
      LogoutConfig.performLogout();
    });
  }
  final List<StreamSubscription> _chatSubscriptions = [];

  void _initPendingReviewCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingReview();
    });
  }

  Future<void> _checkPendingReview() async {
    final pendingId = await ReviewService.fetchPendingTravelId();
    debugPrint('pendingId recebido: $pendingId');

    if (pendingId == null || !mounted) return;

    // Verifica se já mostramos a tela de avaliação para esta viagem
    final box = await Hive.openBox('review_prompts_shown');
    final alreadyShown = box.get('travel_$pendingId', defaultValue: false);

    if (!alreadyShown) {
      // Marca que já mostramos a tela de avaliação para esta viagem
      await box.put('travel_$pendingId', true);

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReviewPage(travelId: pendingId),
          ),
        );
      }
    } else {
      debugPrint('[PassengerHomeScreen] Tela de avaliação já foi mostrada para travel_id: $pendingId');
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

      String street = place.thoroughfare ?? '';
      String streetNumber = place.subThoroughfare ?? '';
      String city = place.locality ?? '';
      String postalCode = place.postalCode ?? '';
      String country = place.country ?? '';

      if (streetNumber.isNotEmpty && street.contains(streetNumber)) {
        streetNumber = '';
      }

      String fullStreet = streetNumber.isNotEmpty ? "$street $streetNumber" : street;

      // Cria uma lista com todas as partes do endereço
      final addressParts = [
        fullStreet,
        city,
        postalCode,
        country,
      ];

      // Filtra as partes que não estão vazias e as une com ", "
      return addressParts.where((part) => part.isNotEmpty).join(', ');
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

      // Chama o serviço para verificar o status da corrida
      final response = await PassengerService.requestTravelComfort(
        initialLatitude: _currentPosition.latitude,
        initialLongitude: _currentPosition.longitude,
        finalLatitude: _currentPosition.latitude,
        finalLongitude: _currentPosition.longitude,
        maxDistance: 5000,
      );

      debugPrint("[PassengerHomeScreen] Resposta da API: $response");

      if (response.containsKey('error')) {
        final errorMessage = response['error'].toString();
        debugPrint(
            "[PassengerHomeScreen] Erro na resposta da API: $errorMessage");
        if (errorMessage.contains("404")) {
          debugPrint("[PassengerHomeScreen] Nenhum motorista disponível.");
        }
        return;
      }

      // --- CORREÇÃO APLICADA AQUI ---
      // A API agora pode retornar a estrutura 'driver_status' quando uma corrida está ativa.
      // Esta lógica extrai os dados de qualquer uma das estruturas.
      final driverStatus = response['driver_status'];
      final passengerData = driverStatus?['passenger'] ?? response['passenger'];

      // Verifica se o passageiro está em viagem (in_trip: true)
      if (passengerData != null && passengerData['in_trip'] == true && driverStatus != null) {
        debugPrint("[PassengerHomeScreen] Passageiro está em uma corrida. Navegando para a TripPage.");
        
        // Navega para a tela da corrida com todos os dados necessários
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TripPage(
              passengerLocation: LatLng(
                passengerData['initial_latitude'],
                passengerData['initial_longitude'],
              ),
              passengerDestination: LatLng(
                passengerData['final_latitude'],
                passengerData['final_longitude'],
              ),
              driverLocation: LatLng(
                driverStatus['latitude'],
                driverStatus['longitude'],
              ),
              driverName: driverStatus['driver_name'],
              driverId: driverStatus['driver_id'],
              vehicleCategory: 'SytComf', // Categoria da corrida, pode ser dinâmica se necessário
              driverPhotoUrl: driverStatus['driver_photo'], // URL da foto do motorista
              travelId: passengerData['travel_id'], // ID da viagem
              isQueuedInitially: passengerData['queued'] ?? false, // Status da fila
            ),
          ),
        );
      } else {
        debugPrint("[PassengerHomeScreen] Passageiro não está em uma corrida.");
      }
    } catch (e) {
      debugPrint("[PassengerHomeScreen] Erro na solicitação: $e");
      _onNotAPassengerError();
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
  final unreadCount =
      context.watch<PassengerUnreadMessagesProvider>().totalUnreadMessages;
  final screenWidth = MediaQuery.of(context).size.width;
  final screenHeight = MediaQuery.of(context).size.height;
  final unreadProvider = context.watch<PassengerUnreadMessagesProvider>();
  final int totalUnreadCount = unreadProvider.totalUnreadMessages;
  final alturaDoPainelInferior = screenHeight * 0.455;
  final espacamento = 16.0;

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
      body: Column(
        children: [
          // PARTE DE CIMA: O mapa e seus botões sobrepostos
          Expanded(
            flex: 5, // O mapa ocupa 50% do espaço (ajuste o flex se desejar)
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _currentPosition,
                    zoom: _defaultZoom,
                  ),
                  myLocationEnabled: _locationGranted,
                  myLocationButtonEnabled: false,
                  markers: _markers,
                  onMapCreated: (controller) {
                    _mapController = controller;
                    if (!_mapReady.isCompleted) {
                      _mapReady.complete(controller);
                    }
                    if (_currentPosition != const LatLng(0, 0)) {
                      _mapController!.moveCamera(
                        CameraUpdate.newLatLngZoom(_currentPosition, _defaultZoom),
                      );
                    }
                  },
                  onTap: _onMapTap,
                ),
                // Botão de menu hambúrguer sobre o mapa
                Positioned(
                  top: screenHeight * 0.1, // Ajuste a posição vertical conforme necessário
                  left: screenWidth * 0.07, // Ajuste a posição horizontal conforme necessário
                  child: HamburgerWithBadge(
                    unreadCount: unreadCount,
                    onTap: () => _scaffoldKey.currentState!.openDrawer(),
                  ),
                ),
                // Botão de localização sobre o mapa
                
              ],
            ),
          ),
          // PARTE DE BAIXO: O painel de controle
          Expanded(
            flex: 4, // O painel ocupa os outros 50% do espaço
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              color: Colors.white, // Cor de fundo para a área de controle
              child: SingleChildScrollView( // Permite rolagem se o conteúdo for maior
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                    const SizedBox(height: 8),
                    AddressInput(
                      controller: _addressController,
                      onSubmitted: (address) async {
                        if (address.isNotEmpty) {
                          final coords =
                              await _getCoordinatesFromAddress(address);
                          if (coords != null) {
                            setState(() {
                              _selectedDestination = coords;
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
                    const SizedBox(height: 8),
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
          ),
        ],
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

                  final response = await PassengerService.requestTravel(
                    initialLatitude: _currentPosition.latitude,
                    initialLongitude: _currentPosition.longitude,
                    finalLatitude: _selectedDestination!.latitude,
                    finalLongitude: _selectedDestination!.longitude,
                    maxDistance: 5000,
                    vehicleCategory: _selectedCar,
                  );


                  await Navigator.push(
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
                  if (mounted) {
                    setState(() {
                      _isRequesting = false; // libera clique ao finalizar
                      _markers.clear(); // limpa marcadores após retornar da corrida
                      _selectedDestination = null; // reseta destino selecionado
                      _addressController.clear(); // limpa campo de endereço
                      _selectedCar = ''; // reseta carro selecionado
                    });
                  }
                }
              }
            : null,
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
