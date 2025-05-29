
// logout_config.dart
import 'package:flutter/material.dart';
import 'package:syt/logout/data/service/LogoutService.dart';
import 'package:syt/main.dart';

class LogoutConfig {
  /// Mostra confirmação usando navigatorKey
  static void showLogoutDialog() {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;

    showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar Logout'),
        content: const Text('Deseja realmente sair?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _performLogout();
            },
            child: const Text('Sim'),
          ),
        ],
      ),
    );
  }

  static Future<void> _performLogout() async {
    final result = await LogoutService.logout();
    final ctx = navigatorKey.currentContext;
    if (result['success'] == true) {
      Navigator.of(ctx!).pushReplacementNamed('/login');
    } else if (ctx != null) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'Erro ao fazer logout')),
      );
    }
  }
}
