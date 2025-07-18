import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:syt/paymentRevolut/Ui/payment_web_view.dart';
import 'package:syt/paymentRevolut/data/provider/payment_provider_revolut.dart';
import 'package:syt/feature/pay_for_travel/service/pay_for_travel_service.dart';

/// Enum para gerenciar o estado do fluxo de pagamento.
enum CheckoutStatus {
  initial,
  loading,
  priceDiscovered_InsufficientBalance,
  balanceVerified_ReadyToConfirm,
  paymentConfirmed,
  error, needsTopUp,
}

class PayForTravelProvider with ChangeNotifier {
  final PaymentProviderRevolut? _paymentProvider;

  PayForTravelProvider(this._paymentProvider);

  CheckoutStatus _status = CheckoutStatus.initial;
  double? _estimatedPrice;
  String? _checkoutUrl;
  String _errorMessage = '';
  bool _isDisposed = false;

  // --- Getters ---
  CheckoutStatus get status => _status;
  double? get estimatedPrice => _estimatedPrice;
  String get errorMessage => _errorMessage;

  String get buttonText {
    switch (_status) {
      case CheckoutStatus.loading:
        return 'Verificando...';
      case CheckoutStatus.needsTopUp:
        return 'Adicionar Saldo';
      case CheckoutStatus.error:
        return 'Tentar Novamente';
      default: // initial, paymentConfirmed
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

  /// ⭐ MÉTODO ADICIONADO AQUI ⭐
  /// Este método é chamado AUTOMATICAMENTE pela RideRequestPage
  /// para iniciar a verificação de saldo assim que os endereços são definidos.
  Future<void> checkPriceAndBalance({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    // Previne chamadas múltiplas se já estiver a carregar.
    if (_status == CheckoutStatus.loading) return;

    _status = CheckoutStatus.loading;
    notifyListeners();

    final result = await PayForTravelService.callPayForTravelApi(
      origin: origin,
      destination: destination,
      vehicleCategory: vehicleCategory,
    );

    switch (result.status) {
      case 'SUCCESS_HAS_BALANCE':
        _status = CheckoutStatus.balanceVerified_ReadyToConfirm;
        break;
      case 'NEEDS_EXTERNAL_PAYMENT':
        _estimatedPrice = (result.data!['paymentAmount'] as num).toDouble();
        _checkoutUrl = result.data!['checkout_url'];
        _status = CheckoutStatus.priceDiscovered_InsufficientBalance;
        break;
      case 'ERROR':
        _errorMessage = result.errorMessage ?? 'Ocorreu um erro inesperado.';
        _status = CheckoutStatus.error;
        break;
    }
    notifyListeners();
  }

  /// Este método é chamado apenas quando o UTILIZADOR CLICA no botão.
  Future<void> handlePaymentAction({
    required BuildContext context,
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    // Se o saldo já foi verificado, confirma a corrida.
    if (_status == CheckoutStatus.balanceVerified_ReadyToConfirm) {
      _status = CheckoutStatus.paymentConfirmed;
      notifyListeners();
      return;
    }

    // Se o estado for para adicionar saldo, abre a WebView.
    if (_status == CheckoutStatus.priceDiscovered_InsufficientBalance) {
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
      return;
    }

    // Se o estado for inicial ou erro, o clique no botão força uma nova verificação.
    if (_status == CheckoutStatus.initial || _status == CheckoutStatus.error) {
       await checkPriceAndBalance(
        origin: origin,
        destination: destination,
        vehicleCategory: vehicleCategory,
      );
    }
  }

  /// Método privado para verificar o saldo após o pagamento na WebView.
  Future<void> _verifyBalanceAfterPayment(BuildContext context, {
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Pagamento recebido! Atualizando saldo..."), backgroundColor: Colors.blue),
    );

    // Re-chama a verificação principal para obter o novo status do saldo.
    await checkPriceAndBalance(
      origin: origin,
      destination: destination,
      vehicleCategory: vehicleCategory,
    );
  }
}
