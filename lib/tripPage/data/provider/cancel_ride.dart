// lib/tripPage/data/provider/cancel_ride.dart
import 'package:flutter/material.dart';

enum CancellationReason {
  changedMind,           // a. Mudei de ideia
  driverRequested,       // b. O motorista pediu para eu cancelar
  driverNotMoving,       // c. O carro foi em outra direção ou continua parado
}

class CancelRideDialog {
  /// Exibe o pop-up de cancelamento e retorna um mapa com o resultado
  ///
  /// Retorna:
  /// - {'confirmed': true, 'waitExtra': false} -> Cancelar com taxa
  /// - {'confirmed': true, 'waitExtra': true} -> Aguardar 4 minutos extras
  /// - {'confirmed': false} -> Não cancelar
  ///
  /// * [createdAt] – instante em que a viagem foi criada
  /// * [feeAfter] – duração em minutos após a qual passa a existir taxa (padrão: 4 minutos)
  static Future<Map<String, dynamic>> show({
    required BuildContext context,
    required DateTime createdAt,
    int feeAfter = 4,
  }) async {
    final int minutesSinceRequest = DateTime.now().difference(createdAt).inMinutes;

    // Regra 1: Até 4 minutos - sem custos
    if (minutesSinceRequest < feeAfter) {
      final result = await _showFreeCancellationDialog(context, feeAfter);
      return {'confirmed': result, 'waitExtra': false};
    }

    // Regra 2: Após 4 minutos - tarifa mínima + enquete
    return await _showPaidCancellationWithSurvey(context, feeAfter);
  }

  /// Dialog para cancelamento gratuito (até 4 minutos)
  static Future<bool> _showFreeCancellationDialog(
    BuildContext context,
    int feeAfter,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancelar corrida'),
        content: const Text(
          'Deseja cancelar esta corrida?\n\n'
          'O motorista já está a caminho.\n\n'
          'Cancelamentos frequentes podem afetar sua avaliação.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Sim, cancelar',
              style: TextStyle(color: Color(0xFFc62828)),
            ),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  /// Dialog para cancelamento pago (após 4 minutos) com enquete
  static Future<Map<String, dynamic>> _showPaidCancellationWithSurvey(
    BuildContext context,
    int feeAfter,
  ) async {
    if (!context.mounted) return {'confirmed': false, 'waitExtra': false};

    // Primeiro mostra o aviso de cobrança
    final showSurvey = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancelar corrida'),
        content: Text(
          'A solicitação tem mais de $feeAfter minutos.\n\n'
          'Ao cancelar agora será cobrada a tarifa mínima para compensar o motorista.\n\n'
          'Deseja continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Sim',
              style: TextStyle(color: Color(0xFFc62828)),
            ),
          ),
        ],
      ),
    );

    if (showSurvey != true || !context.mounted) {
      return {'confirmed': false, 'waitExtra': false};
    }

    // Mostra a enquete de motivo
    final reason = await _showReasonSurvey(context);

    if (reason == null || !context.mounted) {
      return {'confirmed': false, 'waitExtra': false};
    }

    // Processa a resposta baseado no motivo escolhido
    return await _handleReasonResponse(context, reason);
  }

  /// Mostra a enquete com os 3 motivos
  static Future<CancellationReason?> _showReasonSurvey(BuildContext context) async {
    return await showDialog<CancellationReason>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('O que aconteceu?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Por favor, nos diga o motivo do cancelamento:',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 16),

            // Opção a: Mudei de ideia
            _buildReasonOption(
              context,
              icon: Icons.psychology,
              text: 'Mudei de ideia',
              reason: CancellationReason.changedMind,
            ),
            const SizedBox(height: 8),

            // Opção b: Motorista pediu para cancelar
            _buildReasonOption(
              context,
              icon: Icons.person,
              text: 'O motorista pediu para eu cancelar',
              reason: CancellationReason.driverRequested,
            ),
            const SizedBox(height: 8),

            // Opção c: Carro parado ou em outra direção
            _buildReasonOption(
              context,
              icon: Icons.directions_car,
              text: 'O carro foi em outra direção ou continua parado',
              reason: CancellationReason.driverNotMoving,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Voltar'),
          ),
        ],
      ),
    );
  }

  /// Constrói um botão de opção na enquete
  static Widget _buildReasonOption(
    BuildContext context, {
    required IconData icon,
    required String text,
    required CancellationReason reason,
  }) {
    return InkWell(
      onTap: () => Navigator.pop(context, reason),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF0a488c)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Processa a resposta baseado no motivo escolhido
  static Future<Map<String, dynamic>> _handleReasonResponse(
    BuildContext context,
    CancellationReason reason,
  ) async {
    // Para opções a e b: "Tem certeza? A tarifa mínima será cobrada."
    if (reason == CancellationReason.changedMind ||
        reason == CancellationReason.driverRequested) {
      return await _showFeeConfirmation(context);
    }

    // Para opção c: Oferecer espera de 4 minutos
    if (reason == CancellationReason.driverNotMoving) {
      return await _showWaitOfferDialog(context);
    }

    return {'confirmed': false, 'waitExtra': false};
  }

  /// Confirmação de cobrança de taxa (para opções a e b)
  static Future<Map<String, dynamic>> _showFeeConfirmation(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Tem certeza?'),
        content: const Text('A tarifa mínima será cobrada.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Sim',
              style: TextStyle(color: Color(0xFFc62828)),
            ),
          ),
        ],
      ),
    );

    return {
      'confirmed': confirmed ?? false,
      'waitExtra': false,
    };
  }

  /// Oferece espera de 4 minutos extras (para opção c)
  static Future<Map<String, dynamic>> _showWaitOfferDialog(BuildContext context) async {
    final wantsToWait = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Podemos aguardar?'),
        content: const Text(
          'Se nos próximos quatro minutos o motorista não chegar, '
          'cancelamos sua viagem sem custo.\n\n'
          'Pode esperar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Sim',
              style: TextStyle(color: Color(0xFF0a488c)),
            ),
          ),
        ],
      ),
    );

    // Se escolheu NÃO esperar, volta para a confirmação de taxa
    if (wantsToWait == false) {
      if (!context.mounted) return {'confirmed': false, 'waitExtra': false};
      return await _showFeeConfirmation(context);
    }

    // Se escolheu SIM, inicia a espera de 4 minutos
    if (wantsToWait == true) {
      return {
        'confirmed': false,
        'waitExtra': true,
      };
    }

    // Se fechou o dialog, cancela tudo
    return {'confirmed': false, 'waitExtra': false};
  }
}
