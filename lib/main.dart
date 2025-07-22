import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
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
import 'package:syt/enterScreen/Ui/enter_screen.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
import 'package:syt/feature/paymentStripe/payment/provider/payment_provider.dart';
import 'package:syt/login/Ui/login_passenger.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/data/provider/AnimateCamera.dart';
import 'package:syt/paymentRevolut/Ui/payment_revolut.dart';
import 'package:syt/paymentRevolut/data/provider/payment_provider_revolut.dart';
import 'package:syt/requestRidePage/data/provider/funcs/ride_provider.dart';
import 'package:syt/tripPage/Ui/tripPage/tripPageRoutes/routes_trip_page.dart';
import 'package:syt/tripPage/data/provider/code_trip.dart';
import 'package:syt/tripPage/data/provider/notifications.dart';
import 'package:syt/tripPage/data/provider/estimate_arrival.dart';
import 'package:syt/requestRidePage/Ui/ride_request_page.dart';
import 'package:syt/uappInitliaze/app_initialize.dart';
import 'package:syt/universalServices/token_service.dart';

const String taskName = "locationTracking";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.initialize();

  await Hive.initFlutter();

  Hive.registerAdapter(AppNotificationAdapter());

  await Hive.openBox<AppNotification>('notifications');
  await Hive.openBox<String>('lastProcessedMessageTimestamps');

  await dotenv.load(fileName: "assets/.env");
  Stripe.publishableKey = dotenv.env['STRIPE_PUBLISHABLE_KEY']!;

  SharedPreferences prefs = await SharedPreferences.getInstance();

  String? lastScreen = await _getLastScreen();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppInitializationProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => RideProviderA()),
        ChangeNotifierProvider(create: (_) => RideProvider()),
        ChangeNotifierProvider(
          create: (_) => RideProvider(
            routeApi: TomTomRouteApi(apiKey: dotenv.env['TOMTOM_API_KEY']!),
          ),
        ),
        ChangeNotifierProvider(create: (_) => EstimatedArrivalProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => TripCodeProvider()),
        ChangeNotifierProvider(create: (_) => FavoriteAddressProvider()),
        ChangeNotifierProvider(create: (_) => AnimateCamera()),

        // ⭐ PROVIDERS ADICIONADOS AQUI PARA CORRIGIR O ERRO ⭐
        ChangeNotifierProvider<PassengerUnreadMessagesProvider>(
          create: (_) {
            final unread = PassengerUnreadMessagesProvider();
            unread.syncCountsFromHive();
            return unread;
          },
        ),
        ChangeNotifierProxyProvider<PassengerUnreadMessagesProvider,
            PassengerChatOrchestrator>(
          create: (_) => PassengerChatOrchestrator(),
          update: (_, unreadProvider, orchestrator) {
            orchestrator ??= PassengerChatOrchestrator();
            orchestrator.initialize(
              unreadProvider: unreadProvider,
              notificationsBox: Hive.box<AppNotification>('notifications'),
            );
            return orchestrator;
          },
        ),
        // ⭐ FIM DA CORREÇÃO ⭐

        ChangeNotifierProvider(create: (_) => PaymentProviderRevolut()),

        ChangeNotifierProvider(create: (_) => PayForTravelProvider()),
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
  @override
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
      // A linha abaixo foi removida.
      // await TokenService.getToken(); // ❌ REMOVA ESTA LINHA
    }
  }

  @override
  Widget build(BuildContext context) {
    final appInit = context.watch<AppInitializationProvider>();

    final sytAppTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
      ),
      useMaterial3: true,
    );

    if (!appInit.isInitialized) {
      return MaterialApp(
        theme: sytAppTheme,
        home: const EnterScreen(),
      );
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'SYT',
      theme: sytAppTheme,
      home: const EnterScreen(),
      routes: {
        '/login': (context) => const LoginPassenger(),
        '/rideRequest': (context) => RideRequestPage(
              selectedCar: 'default',
              originCoordinates: const LatLng(0, 0),
              destinationCoordinates: const LatLng(0, 0),
            ),
        '/paymentScreen': (context) => const PaymentScreenRevolut(),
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
