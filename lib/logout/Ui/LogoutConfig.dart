// logout_config.dart
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/chat/data/provider/chat_manager.dart';
import 'package:syt/logout/data/service/LogoutService.dart';
import 'package:syt/main.dart';
import 'package:syt/notifications/Ui/notifications.dart' hide navigatorKey;
import 'package:syt/notifications/data/models/notifications_persistent.dart'
    show AppNotification;
import 'package:syt/notifications/data/provider/notifications_provider.dart';
import 'package:syt/universalServices/TokenService.dart';

class LogoutConfig {
  static void showLogoutDialog() {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;

    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar logout'),
        content: const Text('Deseja realmente sair?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _performLogout();
            },
            child: const Text('Sim'),
          ),
        ],
      ),
    );
  }

  /// faz o logout completo e limpa tudo
static Future<void> _performLogout() async {
  final ctx = navigatorKey.currentContext;

  //---------------------------------------------------------------
  // 1. encerra sessão no backend
  //---------------------------------------------------------------
  await LogoutService.logout();

  //---------------------------------------------------------------
  // 2. fecha WebSockets em andamento
  //---------------------------------------------------------------
  await PassengerChatManager.closeAll();

  //---------------------------------------------------------------
  // 3. cancela TODAS as notificações locais visíveis
  //---------------------------------------------------------------
  await NotificationService.cancelAllNotifications();

  //---------------------------------------------------------------
  // 4. zera contadores que estão em RAM
  //---------------------------------------------------------------
  if (ctx != null && ctx.mounted) {
    ctx.read<PassengerUnreadMessagesProvider?>()?.clearAllUnreadCounts();
  }

  //---------------------------------------------------------------
  // 5. apaga/zera caixas Hive ligadas a notificações e timestamps
  //---------------------------------------------------------------
  String? email = await TokenService.getLoggedInUserEmail();
  for (final name in [
    'notifications',
    if (email != null) 'notifications_${email.toLowerCase()}',
    'timestamps',
  ]) {
    if (await Hive.boxExists(name)) {
      if (name.startsWith('notifications')) {
        // ---- caixas com AppNotification ----
        final Box<AppNotification> box = Hive.isBoxOpen(name)
            ? Hive.box<AppNotification>(name)
            : await Hive.openBox<AppNotification>(name);

        await box.clear();
        await box.close();
      } else {
        // ---- caixa de timestamps (String) ----
        final Box<String> box = Hive.isBoxOpen(name)
            ? Hive.box<String>(name)
            : await Hive.openBox<String>(name);

        await box.clear();
        await box.close();
      }
    }
  }

  //---------------------------------------------------------------
  // 6. limpa FlutterSecureStorage + tokens
  //---------------------------------------------------------------
  final _secureStorage = FlutterSecureStorage();
  await _secureStorage.delete(key: 'access_token');
  await _secureStorage.delete(key: 'refresh_token');
  await _secureStorage.delete(key: 'user_email');
  await TokenService.clearTokens();

  //---------------------------------------------------------------
  // 7. redireciona para a tela de login
  //---------------------------------------------------------------
  if (ctx != null && ctx.mounted) {
    Navigator.of(ctx).pushNamedAndRemoveUntil('/login', (_) => false);
  }
}
}
