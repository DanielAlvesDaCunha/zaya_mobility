import 'package:flutter/material.dart';
import 'package:syt/main.dart';

class PopupHelper {
  static Future<void> showPaymentAlert({
    required BuildContext context,
    required String title,
    required String message,
    required VoidCallback onGoToPayment,
    required VoidCallback onCancel,
  }) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (contextDialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(contextDialog).pop();
              onCancel();
            },
            child: const Text('Fechar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(contextDialog).pop();
              // Usar o contexto original (externo) para navegar:
// Usando o navigatorKey
              navigatorKey.currentState?.pushNamed('/paymentScreen');
              onGoToPayment();
            },
            child: const Text('Ir para Pagamento'),
          ),
        ],
      ),
    );
  }
}
