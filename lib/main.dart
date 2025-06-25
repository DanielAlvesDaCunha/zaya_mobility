import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hive_ce/hive.dart';
import 'package:hive_ce_flutter/adapters.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/feature/chat/data/provider/chat_orchestrator.dart';
import 'package:syt/feature/chat/data/provider/trip_chat_provider.dart';
import 'package:syt/destinationList/data/provider/favorite_adress_Provider.dart';
import 'package:syt/enterScreen/Ui/EnterScreen.dart';
import 'package:syt/login/Ui/LoginPassenger.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/data/provider/AnimateCamera.dart';
import 'package:syt/payment/Ui/PaymentScreen.dart';
import 'package:syt/payment/data/provider/PaymentProvider.dart';
import 'package:syt/requestRidePage/data/provider/funcs/RideProvider.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/RoutesTripPage.dart';
import 'package:syt/tripPage/data/provider/CodeTrip.dart';
import 'package:syt/tripPage/data/provider/Notifications.dart';
import 'package:syt/tripPage/data/provider/EstimativeArrival.dart';
import 'package:syt/enterScreen/data/service/LocationProvider.dart';
import 'package:syt/requestRidePage/Ui/RideRequestPage.dart';
import 'package:syt/uappInitliaze/AppInitialize.dart';
import 'package:syt/universalServices/TokenService.dart';

const String taskName = "locationTracking";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.initialize();

  await Hive.initFlutter(); // <<< INICIALIZAÇÃO IMPORTANTE

  Hive.registerAdapter(AppNotificationAdapter());

  // Abrir as boxes que vão usar globalmente, antes do runApp()
  await Hive.openBox<AppNotification>('notifications');
  await Hive.openBox<String>('lastProcessedMessageTimestamps');

  await dotenv.load(
      fileName: "assets/.env"); // Carregue aqui, antes do runApp()

  // Inicializa o WorkManager se o rastreamento estiver habilitado
  SharedPreferences prefs = await SharedPreferences.getInstance();

  String? lastScreen = await _getLastScreen();

  // Inicializa o MultiProvider e o MyApp
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppInitializationProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => PaymentProvider()),
        ChangeNotifierProvider(create: (_) => RideProviderA()),
        ChangeNotifierProvider(create: (_) => RideProvider()),
        ChangeNotifierProvider(
            create: (_) => PassengerUnreadMessagesProvider()),
        ChangeNotifierProvider(
            create: (_) => PassengerChatOrchestrator()),
        ChangeNotifierProvider(create: (_) {
          final provider = PassengerUnreadMessagesProvider();
          provider.syncCountsFromHive(); // Chame aqui
          return provider;
        }),
        ChangeNotifierProvider(create: (context) {
          // É crucial que as boxes estejam abertas ANTES daqui
          final unreadProvider = Provider.of<PassengerUnreadMessagesProvider>(
              context,
              listen: false);
          final notificationsBox = Hive.box<AppNotification>('notifications');
          final timestampsBox =
              Hive.box<String>('lastProcessedMessageTimestamps');
          // loggedInUserId pode ser buscado aqui ou deixado para o provider buscar

          final manager = PassengerChatOrchestrator();
          // Não precisa mais passar loggedInUserId aqui se o provider vai buscar
          manager.initialize(
            unreadProvider: unreadProvider,
            notificationsBox: notificationsBox,
            // loggedInUserId: null, // Deixe o provider buscar, ou passe se já tiver
          );
          return manager;
        }), // <--- ADICIONE AQUI

        ChangeNotifierProvider(
            create: (_) => RideProvider(
                  routeApi:
                      TomTomRouteApi(apiKey: dotenv.env['TOMTOM_API_KEY']!),
                )),
        ChangeNotifierProvider(create: (_) => EstimatedArrivalProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => TripCodeProvider()),
        ChangeNotifierProvider(create: (_) => FavoriteAddressProvider()),
        ChangeNotifierProvider<AnimateCamera>(
          // <- tipo explícito
          create: (_) => AnimateCamera(),
        ),
      ],
      child: MyApp(lastScreen: lastScreen),
    ),
  );
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatefulWidget {
  final String? lastScreen;
  const MyApp({super.key, this.lastScreen});

  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppInitializationProvider>().initializeApp();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    if (state == AppLifecycleState.paused) {
      debugPrint("🔵 Aplicativo minimizado.");
      prefs.setBool('isAppInBackground', true);
    } else if (state == AppLifecycleState.resumed) {
      debugPrint("🟢 Aplicativo reaberto.");
      prefs.setBool('isAppInBackground', false);
      // Ao retomar, tenta atualizar o token novamente.
      await TokenService.getToken();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appInit = context.watch<AppInitializationProvider>();

    // Crie uma variável para o seu tema para não repetir código
    final sytAppTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue, // <<-- SUA COR PRINCIPAL AQUI
      ),
      useMaterial3: true,
    );

    if (!appInit.isInitialized) {
      return MaterialApp(
        // Adicione o tema aqui também
        theme: sytAppTheme,
        home: const EnterScreen(),
      );
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'SYT',

      // <<--- É AQUI QUE VOCÊ ADICIONA O TEMA PRINCIPAL!
      theme: sytAppTheme,

      home: const EnterScreen(),
      routes: {
        '/login': (context) => const LoginPassenger(),
        '/rideRequest': (context) => RideRequestPage(
              selectedCar: 'default',
              originCoordinates: const LatLng(0, 0),
              destinationCoordinates: const LatLng(0, 0),
            ),
        '/paymentScreen': (context) => PaymentScreen(),
      },
    );
  }
}

Future<void> _saveLastScreen(String routeName) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString('lastScreen', routeName);
}

Future<String?> _getLastScreen() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString('lastScreen');
}
