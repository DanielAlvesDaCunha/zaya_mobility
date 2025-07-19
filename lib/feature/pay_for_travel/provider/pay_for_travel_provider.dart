import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:syt/main.dart'; // Adicione se precisar do navigatorKey
import 'package:syt/paymentRevolut/Ui/payment_web_view.dart';
import 'package:syt/feature/pay_for_travel/service/pay_for_travel_service.dart';

/// Enum para gerenciar o estado do fluxo de pagamento.
enum CheckoutStatus {
  initial,
  loading,
  priceDiscovered_InsufficientBalance,
  balanceVerified_ReadyToConfirm,
  paymentConfirmed,
  error,
}

class PayForTravelProvider with ChangeNotifier {
  // Suas propriedades existentes...
  CheckoutStatus _status = CheckoutStatus.initial;
  double? _estimatedPrice;
  String? _checkoutUrl;
  String _errorMessage = '';
  bool _isDisposed = false;

  // --- Getters ---
  CheckoutStatus get status => _status;
  double? get estimatedPrice => _estimatedPrice;
  String get errorMessage => _errorMessage;

  /// 🎯 GETTER DE TEXTO DO BOTÃO REFINADO
  /// Agora, cada estado tem um texto único para o usuário saber exatamente o que está acontecendo.
  String get buttonText {
    switch (_status) {
      case CheckoutStatus.loading:
        return 'Verificando...';
      case CheckoutStatus.priceDiscovered_InsufficientBalance:
        // Deixa claro que a ação é pagar um valor específico
        return 'Pagar €${estimatedPrice?.toStringAsFixed(2) ?? '...'}';
      case CheckoutStatus.balanceVerified_ReadyToConfirm:
        // Texto específico para quando o saldo está OK e pronto para confirmar
        return 'Confirmar Corrida';
      case CheckoutStatus.paymentConfirmed:
        return 'Buscando Motorista...';
      case CheckoutStatus.error:
        return 'Tentar Novamente';
      case CheckoutStatus.initial:
      default:
        // O estado inicial pode ter um texto genérico
        return 'Confirmar Corrida';
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  void resetState() {
    _status = CheckoutStatus.initial;
    _estimatedPrice = null;
    _checkoutUrl = null;
    _errorMessage = '';
    notifyListeners();
  }

  /// MÉTODO DE VERIFICAÇÃO AUTOMÁTICA (sem alterações, já está perfeito)
  // Dentro da classe PayForTravelProvider

// Dentro da sua classe PayForTravelProvider

Future<void> checkPriceAndBalance({
  required LatLng origin,
  required LatLng destination,
  required String vehicleCategory,
}) async {
  if (status == CheckoutStatus.loading) return;

  _status = CheckoutStatus.loading;
  notifyListeners();

  final result = await PayForTravelService.callPayForTravelApi(
    origin: origin,
    destination: destination,
    vehicleCategory: vehicleCategory,
  );

  // ✅ CORREÇÃO APLICADA AQUI
  // Agora o código é "à prova de falhas" e não quebra se a API retornar dados nulos.
  switch (result.status) {
    case 'SUCCESS_HAS_BALANCE':
      // Usamos uma variável local e verificamos se ela não é nula.
      final data = result.data;
      if (data != null && data['trip_value'] != null) {
        _estimatedPrice = (data['trip_value'] as num).toDouble();
        _status = CheckoutStatus.balanceVerified_ReadyToConfirm;
      } else {
        // Se 'data' ou 'trip_value' for nulo, consideramos um erro.
        _errorMessage = 'Resposta da API inválida: dados da corrida ausentes.';
        _status = CheckoutStatus.error;
      }
      break;
      
    case 'NEEDS_EXTERNAL_PAYMENT':
      // Aplicamos a mesma segurança aqui.
      final data = result.data;
      if (data != null && data['paymentAmount'] != null && data['checkout_url'] != null) {
        _estimatedPrice = (data['paymentAmount'] as num).toDouble();
        _checkoutUrl = data['checkout_url'];
        _status = CheckoutStatus.priceDiscovered_InsufficientBalance;
      } else {
        // Se 'data' ou outros campos essenciais forem nulos, é um erro.
        _errorMessage = 'Resposta da API inválida: dados de pagamento ausentes.';
        _status = CheckoutStatus.error;
      }
      break;
      
    case 'ERROR':
      _errorMessage = result.errorMessage ?? 'Ocorreu um erro inesperado.';
      _status = CheckoutStatus.error;
      break;
  }
  notifyListeners();
}
  /// 🎯 HANDLEPAYMENTACTION REFINADO COM SWITCH
  /// Usar um `switch` torna a lógica de cada estado mais fácil de ler e garante que apenas
  /// o código para o estado atual seja executado.
  Future<void> handlePaymentAction({
    required BuildContext context,
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    // Previne cliques múltiplos enquanto uma ação já está em andamento
    if (_status == CheckoutStatus.loading || _status == CheckoutStatus.paymentConfirmed) {
      return;
    }

    switch (_status) {
      // CASO PRINCIPAL: Saldo já verificado. Ação: Apenas confirma.
      case CheckoutStatus.balanceVerified_ReadyToConfirm:
        print("✅ Saldo OK. Apenas confirmando a corrida (sem re-verificar).");
        _status = CheckoutStatus.paymentConfirmed;
        notifyListeners(); // Isso notificará o PaymentActionFooter para iniciar a corrida.
        break;

      // CASO DE PAGAMENTO EXTERNO: Saldo insuficiente. Ação: Abrir WebView.
      case CheckoutStatus.priceDiscovered_InsufficientBalance:
        print("💳 Saldo insuficiente. Abrindo WebView de pagamento.");
        if (_checkoutUrl != null && context.mounted) {
          final bool? paymentResult = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (context) => PaymentWebViewScreen(url: _checkoutUrl!)),
          );

          if (paymentResult == true && context.mounted) {
            await _verifyBalanceAfterPayment(context, origin: origin, destination: destination, vehicleCategory: vehicleCategory);
          } else if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Pagamento cancelado."), backgroundColor: Colors.red),
            );
          }
        }
        break;

      // CASO DE FALLBACK: Estado inicial ou erro. Ação: Forçar nova verificação.
      case CheckoutStatus.initial:
      case CheckoutStatus.error:
      default:
        print("🔄 Estado inicial/erro. Forçando nova verificação manual.");
        await checkPriceAndBalance(
          origin: origin,
          destination: destination,
          vehicleCategory: vehicleCategory,
        );
        break;
    }
  }

  /// Método privado para verificar o saldo APÓS o pagamento (sem alterações)
  Future<void> _verifyBalanceAfterPayment(BuildContext context, {
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Pagamento recebido! Verificando novo saldo..."), backgroundColor: Colors.blue),
    );
    // Aqui a re-verificação é NECESSÁRIA e esperada.
    await checkPriceAndBalance(
      origin: origin,
      destination: destination,
      vehicleCategory: vehicleCategory,
    );
  }
}