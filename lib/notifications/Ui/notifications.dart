import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart'; // Para o GlobalKey

// Global Key para navegação (se necessário ao tocar na notificação)
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    // Configurações de inicialização para Android
    const AndroidInitializationSettings androidInitializationSettings =
        AndroidInitializationSettings(
            'ic_launcher'); // Nome do seu ícone em drawable

    // Configurações de inicialização para iOS
    const DarwinInitializationSettings darwinInitializationSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true, // Solicita permissão de alerta
      requestBadgePermission:
          true, // Solicita permissão de badge (bolinha vermelha no ícone do app)
      requestSoundPermission: true, // Solicita permissão de som
      // onDidReceiveLocalNotification: onDidReceiveLocalNotification, // Callback para iOS < 10
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: androidInitializationSettings,
      iOS: darwinInitializationSettings,
    );

    // Inicializa o plugin
    // onDidReceiveNotificationResponse é chamado quando o usuário toca na notificação
    // e o app está em primeiro/segundo plano.
    // onDidReceiveBackgroundNotificationResponse é para quando o app está terminado (requer @pragma('vm:entry-point'))
    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: onDidReceiveNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    // Solicitar permissão no Android 13+
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImplementation
        ?.requestNotificationsPermission(); // Para Android 13+
    // Para versões anteriores (Android 12 e abaixo), você pode precisar de androidImplementation?.requestPermission();
  }

  // Callback para quando uma notificação é recebida enquanto o app está em foreground no iOS < 10
  static void onDidReceiveLocalNotification(
      int id, String? title, String? body, String? payload) async {
    // Pode exibir um diálogo ou fazer algo se necessário
    debugPrint(
        'onDidReceiveLocalNotification: id ($id), title ($title), body ($body), payload ($payload)');
  }

  // Callback para quando o usuário toca na notificação (app em foreground/background)
  static void onDidReceiveNotificationResponse(
      NotificationResponse notificationResponse) async {
    final String? payload = notificationResponse.payload;
    debugPrint('notification payload: $payload');
    if (payload != null) {
      // Aqui você pode decodificar o payload (ex: JSON com chat_id)
      // e navegar para a tela de chat específica.
      // Exemplo: Navegar para uma tela de chat se o payload for "chat_123"
      // navigatorKey.currentState?.pushNamed('/chat', arguments: payload);
      // Ou, no seu caso, abrir a conversa específica dentro do histórico de viagens.
      // Você precisará passar o ID da viagem/chat aqui.
    }
  }

  // Callback para quando o usuário toca na notificação (app terminado)
  @pragma('vm:entry-point')
  static void notificationTapBackground(
      NotificationResponse notificationResponse) {
    // Lógica similar ao onDidReceiveNotificationResponse, mas este é um isolate separado.
    debugPrint(
        'notificationTapBackground payload: ${notificationResponse.payload}');
    // A navegação direta é mais complexa aqui. Geralmente, você armazena o payload
    // e lida com ele quando o app é totalmente iniciado.
  }

  // Método para exibir uma notificação
  static Future<void> showNotification({
    required int id, // ID único para cada notificação (ex: travel_id)
    required String title,
    required String body,
    String?
        payload, // Dados para passar quando a notificação é tocada (ex: JSON com travel_id)
    String? channelId, // Para Android
    String? channelName, // Para Android
    String? channelDescription, // Para Android
    String? soundFileName, // Nome do arquivo de som (sem extensão) em res/raw
    String?
        threadIdentifier, // Para agrupar notificações no iOS (ex: travel_id.toString())
  }) async {
    // Configurações específicas para Android
    final AndroidNotificationDetails androidNotificationDetails =
        AndroidNotificationDetails(
      channelId ?? 'chat_messages', // ID do canal
      channelName ?? 'Mensagens de Chat', // Nome do canal
      channelDescription:
          channelDescription ?? 'Notificações para novas mensagens de chat.',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: soundFileName != null
          ? RawResourceAndroidNotificationSound(soundFileName)
          : null,
      // groupKey: 'com.syt.driver.CHAT_GROUP_KEY', // Para agrupar notificações no Android
      // tag: threadIdentifier, // Para atualizar notificações específicas no Android
      // onlyAlertOnce: true, // Só alerta na primeira vez para este tag/id
    );

    // Configurações específicas para iOS
    final DarwinNotificationDetails darwinNotificationDetails =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true, // Atualiza o badge do app
      presentSound: true,
      sound: soundFileName != null
          ? '$soundFileName.caf'
          : null, // iOS usa .caf, .aiff, .wav
      threadIdentifier: threadIdentifier, // Agrupa notificações no iOS
      // badgeNumber: 1, // Defina o número do badge (precisa de lógica para incrementar/resetar)
    );

    final NotificationDetails notificationDetails = NotificationDetails(
      android: androidNotificationDetails,
      iOS: darwinNotificationDetails,
    );

    await _notificationsPlugin.show(
      id, // ID da notificação
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  // Para a "bolinha vermelha" (badge) no ícone do app (principalmente iOS)
  // No Android, o badge no ícone é mais dependente da Launcher.
  // Você pode usar o pacote `flutter_app_badger` para uma melhor compatibilidade no Android.
  static Future<void> updateAppBadge(int count) async {
    // O flutter_local_notifications lida com o badge no iOS através do `presentBadge`
    // e `badgeNumber` na DarwinNotificationDetails.
    // Para Android, pode ser necessário usar flutter_app_badger
    // if (Platform.isIOS) {
    //   _notificationsPlugin.show( /* uma notificação com badgeNumber atualizado ou apenas atualizar via API nativa */);
    // } else if (Platform.isAndroid) {
    //   if (await FlutterAppBadger.isAppBadgeSupported()) {
    //     FlutterAppBadger.updateBadgeCount(

    //   }
    // }
  }

  static Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }

  static Future<void> cancelAllNotifications() async {
    await _notificationsPlugin.cancelAll();
  }

  /// Mostra uma notificação persistente durante a busca de motorista
  /// ID fixo: 9999 para busca de motorista
  static Future<void> showSearchingDriverNotification() async {
    const int searchNotificationId = 9999;

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'driver_search',
      'Busca de Motorista',
      channelDescription: 'Notificação durante a busca de motorista',
      importance: Importance.low, // Baixa para não fazer barulho
      priority: Priority.low,
      ongoing: true, // Notificação persistente (não pode ser deslizada)
      autoCancel: false, // Não cancela automaticamente ao tocar
      playSound: false, // Sem som
      showProgress: true, // Mostra barra de progresso indeterminada
      indeterminate: true, // Progresso indeterminado (animação giratória)
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: false,
      presentSound: false,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notificationsPlugin.show(
      searchNotificationId,
      'Procurando motorista',
      'Aguarde enquanto procuramos um motorista disponível...',
      notificationDetails,
      payload: 'searching_driver',
    );
  }

  /// Atualiza a notificação quando motoristas são encontrados
  static Future<void> showDriversFoundNotification({required int driversCount}) async {
    const int searchNotificationId = 9999;

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'driver_search',
      'Busca de Motorista',
      channelDescription: 'Notificação durante a busca de motorista',
      importance: Importance.high, // Alta para fazer som
      priority: Priority.high,
      ongoing: false, // Pode ser deslizada
      autoCancel: true, // Cancela ao tocar
      playSound: true, // Com som
      showProgress: false,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notificationsPlugin.show(
      searchNotificationId,
      'Motorista${driversCount > 1 ? 's' : ''} encontrado${driversCount > 1 ? 's' : ''}! 🎉',
      'Encontramos $driversCount motorista${driversCount > 1 ? 's' : ''} disponível${driversCount > 1 ? 'veis' : ''}. Toque para visualizar.',
      notificationDetails,
      payload: 'drivers_found',
    );
  }

  /// Cancela a notificação de busca de motorista
  static Future<void> cancelSearchingDriverNotification() async {
    const int searchNotificationId = 9999;
    await _notificationsPlugin.cancel(searchNotificationId);
  }
}
