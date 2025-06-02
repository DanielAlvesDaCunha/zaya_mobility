import 'dart:async';
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:syt/historyTrips/data/service/HistoryService.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/Ui/chat_manager.dart';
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

  @override
  void initState() {
    super.initState();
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
    _setupChatListenersForPassenger();
  }

  Future<void> _setupChatListenersForPassenger() async {
    debugPrint(
        "[PassengerHomeScreen_ChatListener] ETAPA 1: Iniciando _setupChatListenersForPassenger...");

    // 1. Garanta que as conexões de chat ativas sejam (re)abertas
    // PassengerChatManager.openAllActive() tentará abrir chats para viagens no histórico
    // que ainda são válidas (dentro de 24h do início da viagem).
    await PassengerChatManager.openAllActive();
    debugPrint(
        "[PassengerHomeScreen_ChatListener] ETAPA 2: PassengerChatManager.openAllActive() concluído.");

    // 2. Obtenha o histórico de viagens do passageiro
    // Use o mesmo serviço que o PassengerChatManager usa para consistência.
    final history = await HistoryService.getTravelHistory();

    if (!mounted) {
      // Verificação crucial após qualquer await
      debugPrint(
          "[PassengerHomeScreen_ChatListener] ETAPA 3.1: Widget não montado após obter histórico (PASSAGEIRO). Saindo.");
      return;
    }

    if (history == null) {
      debugPrint(
          "[PassengerHomeScreen_ChatListener] ETAPA 3: Histórico de viagens do PASSAGEIRO é nulo. Saindo.");
      return;
    }

    debugPrint(
        "[PassengerHomeScreen_ChatListener] ETAPA 3.2: Histórico de viagens do PASSAGEIRO obtido com ${history.length} itens.");

    if (history.isEmpty) {
      debugPrint(
          "[PassengerHomeScreen_ChatListener] ETAPA 3.3: Histórico de viagens do PASSAGEIRO vazio. Nada a fazer.");
      return;
    }

    // 3. Obtenha a instância do Provider para mensagens não lidas do passageiro
    // Certifique-se que o PassengerUnreadMessagesProvider está devidamente registrado no seu widget tree.
    final unreadMessagesProviderInstance =
        Provider.of<PassengerUnreadMessagesProvider>(context, listen: false);

    // 4. Itere sobre o histórico e configure listeners para chats elegíveis
    for (var tripData in history) {
      final int? travelId = tripData['travel_id'] as int?;
      // No histórico do passageiro, você provavelmente terá o nome do motorista
      final String chatName = tripData['driver_name'] as String? ??
          'Chat da Viagem #${travelId ?? "Desconhecido"}';
      final String? startDateString = tripData['start_date'] as String?;

      if (travelId == null) {
        debugPrint(
            "[PassengerHomeScreen_ChatListener] Viagem com ID nulo no histórico do passageiro. Pulando.");
        continue;
      }

      if (startDateString == null) {
        debugPrint(
            "[PassengerHomeScreen_ChatListener] Viagem #$travelId (PASSAGEIRO) sem 'start_date'. Pulando listener.");
        continue;
      }

      final DateTime? tripStartTime = DateTime.tryParse(startDateString);
      if (tripStartTime == null) {
        debugPrint(
            "[PassengerHomeScreen_ChatListener] Falha ao parsear 'start_date' ($startDateString) para viagem #$travelId (PASSAGEIRO). Pulando listener.");
        continue;
      }

      // Verifica se o chat para esta viagem deve estar ativo (expira em 24h)
      // O PassengerChatManager.openAllActive já fez essa lógica, mas é bom
      // filtrar aqui também para não tentar ouvir um stream que não foi aberto.
      final DateTime chatShouldExpireTime =
          tripStartTime.add(const Duration(hours: 24));
      if (DateTime.now().isAfter(chatShouldExpireTime)) {
        debugPrint(
            "[PassengerHomeScreen_ChatListener] Chat para viagem #$travelId (PASSAGEIRO) (iniciada $tripStartTime) já expirou. Não configurando listener.");
        continue;
      }

      debugPrint(
          "[PassengerHomeScreen_ChatListener] ETAPA 4: Configurando listener para travelId: $travelId ($chatName) (PASSAGEIRO)");

      try {
        // PassengerChatManager.streamFor(travelId) retornará o stream se a conexão foi aberta
        // por openAllActive. Se não foi (ex: expirada, erro de token), lançará um StateError.
        var subscription = PassengerChatManager.streamFor(travelId).listen(
          (chatMessageString) {
            debugPrint(
                "[PassengerHomeScreen_ChatListener] ✅ MENSAGEM (PASSAGEIRO) para #$travelId: '$chatMessageString'");

            if (!mounted) {
              debugPrint(
                  "[PassengerHomeScreen_ChatListener] Widget não montado ao receber msg para #$travelId (PASSAGEIRO). Ignorando.");
              return;
            }

            // 1. Incrementar contagem de não lidas (usando o provider do passageiro)
            unreadMessagesProviderInstance.incrementUnreadCount(travelId);
            debugPrint(
                "[PassengerHomeScreen_ChatListener] -> Chamou incrementUnreadCount para #$travelId (PASSAGEIRO). Nova contagem: ${unreadMessagesProviderInstance.getUnreadCountForTravel(travelId)}");

            // 2. Lógica para decidir se mostra a notificação PUSH
            bool showPushNotification = true;

            // Acessa os estados de foco do PassengerUnreadMessagesProvider
            final int? currentFocusedTripId =
                unreadMessagesProviderInstance.focusedTripPageId;
            final int? currentOpenedChatId =
                unreadMessagesProviderInstance.openedChatSheetId;

            if (currentOpenedChatId == travelId) {
              showPushNotification = false;
              debugPrint(
                  "[PassengerHomeScreen_NotificationLogic] Chat para #$travelId (PASSAGEIRO) está ABERTO. Notificação SUPRIMIDA.");
            } else if (currentFocusedTripId != null) {
              // Se o usuário está na tela de detalhes de ALGUMA viagem
              if (currentFocusedTripId != travelId) {
                // E é uma viagem DIFERENTE da mensagem que chegou
                showPushNotification = false;
                debugPrint(
                    "[PassengerHomeScreen_NotificationLogic] Em tela de detalhes da viagem #$currentFocusedTripId (PASSAGEIRO). Notificação para chat de background #$travelId SUPRIMIDA.");
              } else {
                // Usuário está na tela de detalhes DESTA viagem, mas o Chat NÃO está aberto.
                debugPrint(
                    "[PassengerHomeScreen_NotificationLogic] Em tela de detalhes da viagem #$travelId (PASSAGEIRO), ChatBottomSheet fechado. Notificação PERMITIDA.");
              }
            } else {
              // Usuário não está em nenhuma TripPage (tela de detalhes da viagem) em foco,
              // nem com o chat específico aberto.
              debugPrint(
                  "[PassengerHomeScreen_NotificationLogic] Na PassengerHomeScreen (ou similar, nenhuma tela de viagem/chat em foco). Notificação para #$travelId (PASSAGEIRO) PERMITIDA.");
            }

            if (showPushNotification) {
              final String msgContent = chatMessageString.trim();
              String notificationTitle =
                  "$chatName (Viagem #$travelId)"; // Ex: "Motorista João (Viagem #123)"
              String notificationBody = msgContent;

              // Chame seu NotificationService.
              // Adapte os channelId, channelName, etc., para o contexto do passageiro.
              NotificationService.showNotification(
                id: travelId, // Usar travelId como ID da notificação ajuda a agrupá-las ou substituí-las
                title: notificationTitle,
                body: notificationBody,
                payload:
                    '{"type": "chat_passenger", "travel_id": $travelId}', // Payload para deep linking
                channelId:
                    'passenger_chat_messages', // Um ID de canal para notificações de chat do passageiro
                channelName: 'Mensagens de Viagem (Passageiro)',
                channelDescription:
                    'Notificações de mensagens de motoristas durante viagens.',
                // soundFileName: 'passenger_message_tone.mp3', // Opcional: som customizado
                threadIdentifier:
                    "chat_passenger_$travelId", // Para agrupar no iOS
              );
              debugPrint(
                  "[PassengerHomeScreen_ChatListener] Notificação PUSH (PASSAGEIRO) disparada para #$travelId.");
            }
          },
          onError: (error) {
            debugPrint(
                "[PassengerHomeScreen_ChatListener] ❌ Erro no stream para #$travelId (PASSAGEIRO): $error");
            // O PassengerChatManager já lida com o fechamento da conexão em caso de erro no WebSocket.
          },
          onDone: () {
            debugPrint(
                "[PassengerHomeScreen_ChatListener] 🏁 Stream para #$travelId (PASSAGEIRO) concluído.");
            // O PassengerChatManager também lida com a limpeza quando o stream é fechado.
          },
        );

        // Adiciona a subscrição à lista para gerenciamento no dispose
        if (mounted) {
          _chatSubscriptions.add(subscription);
        } else {
          // Se o widget foi desmontado enquanto o loop assíncrono rodava (improvável aqui, mas seguro)
          subscription.cancel();
          debugPrint(
              "[PassengerHomeScreen_ChatListener] Widget não montado após criar subscription para #$travelId (PASSAGEIRO). Subscription cancelada.");
        }

        debugPrint(
            "[PassengerHomeScreen_ChatListener] ETAPA 5: Listener para travelId: $travelId (PASSAGEIRO) configurado com SUCESSO.");
      } catch (e) {
        // Isso ocorre se PassengerChatManager.streamFor(travelId) lança um StateError.
        // Significa que o chat não foi aberto/considerado elegível por openAllActive (ex: expirado, sem token).
        debugPrint(
            "[PassengerHomeScreen_ChatListener] 💥 EXCEÇÃO ao tentar obter streamFor ou configurar listener para travelId: $travelId (PASSAGEIRO). Chat pode não estar ativo. Erro: $e");
      }
    }
    debugPrint(
        "[PassengerHomeScreen_ChatListener] ETAPA 6: _setupChatListenersForPassenger totalmente concluído.");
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

    final apiKey = dotenv.env['APITOMTOM'] ?? '';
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
    final unreadCount  = context.watch<PassengerUnreadMessagesProvider>()
                              .totalUnreadMessages;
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
