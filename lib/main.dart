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
import 'package:syt/enterScreen/Ui/EnterScreen.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
import 'package:syt/feature/paymentStripe/payment/provider/payment_provider.dart';
import 'package:syt/login/Ui/LoginPassenger.dart';
import 'package:syt/notifications/Ui/notifications.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/passengerHomeScreen/data/provider/AnimateCamera.dart';
import 'package:syt/paymentRevolut/Ui/payment_revolut.dart';
import 'package:syt/paymentRevolut/data/provider/payment_provider_revolut.dart';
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

  await Hive.initFlutter(); 

  Hive.registerAdapter(AppNotificationAdapter());

  await Hive.openBox<AppNotification>('notifications');
  await Hive.openBox<String>('lastProcessedMessageTimestamps');

  await dotenv.load(
      fileName: "assets/.env"); 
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

        ChangeNotifierProxyProvider<PaymentProviderRevolut, PayForTravelProvider>(
          create: (context) => PayForTravelProvider(null),
          update: (context, paymentProvider, previous) => PayForTravelProvider(paymentProvider),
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
      await TokenService.getToken();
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
