import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hive_ce/hive.dart';
import 'package:hive_ce_flutter/adapters.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/chat/data/provider/chat_orchestrator.dart';
import 'package:syt/feature/chat/data/provider/trip_chat_provider.dart';
import 'package:syt/destinationList/data/provider/favorite_adress_Provider.dart';
import 'package:syt/enterScreen/Ui/enter_screen.dart';
import 'package:syt/feature/pay_for_travel/provider/pay_for_travel_provider.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.initialize();

  await Hive.initFlutter();

  Hive.registerAdapter(AppNotificationAdapter());

  await Hive.openBox<AppNotification>('notifications');
  await Hive.openBox<String>('lastProcessedMessageTimestamps');
  await Hive.openBox('user_data'); // Box para dados gerais do usuário

  await dotenv.load(fileName: "assets/.env");

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppInitializationProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => RideProviderA()),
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
        ChangeNotifierProvider(create: (_) => PaymentProviderRevolut()),
        ChangeNotifierProvider(create: (_) => PayForTravelProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  // Otimização: ThemeData criado uma única vez
  static final ThemeData _sytAppTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    useMaterial3: true,
  );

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
    // Usa o Hive para salvar o estado do app
    final userBox = Hive.box('user_data');

    if (state == AppLifecycleState.paused) {
      debugPrint("🔵 Aplicativo minimizado.");
      userBox.put('isAppInBackground', true);
    } else if (state == AppLifecycleState.resumed) {
      debugPrint("🟢 Aplicativo reaberto.");
      userBox.put('isAppInBackground', false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Otimizado: Selector só reconstrói quando isInitialized muda
    return Selector<AppInitializationProvider, bool>(
      selector: (_, provider) => provider.isInitialized,
      builder: (context, isInitialized, child) {
        if (!isInitialized) {
          return MaterialApp(
            theme: _sytAppTheme,
            home: const EnterScreen(),
          );
        }

        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          title: 'SYT',
          theme: _sytAppTheme,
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
      },
    );
  }
}
