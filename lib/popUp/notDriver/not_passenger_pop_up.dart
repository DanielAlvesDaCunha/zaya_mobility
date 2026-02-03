// Em lib/utils/dialog_utils.dart

import 'package:flutter/material.dart';

// ... (sua função showNotADriverPopup já deve estar aqui)

/// Exibe um pop-up de "Acesso Negado" para usuários que não são passageiros.
void showNotAPassengerPopup(BuildContext context, VoidCallback onConfirm) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text("Acesso Negado"),
        content: const Text(
            "Sua conta não foi identificada como passageiro. Você será desconectado."),
        actions: <Widget>[
          TextButton(
            child: const Text("OK"),
            onPressed: onConfirm,
          ),
        ],
      );
    },
  );
}