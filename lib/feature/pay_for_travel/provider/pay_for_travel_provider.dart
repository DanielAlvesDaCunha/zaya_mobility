import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:syt/feature/pay_for_travel/service/pay_for_travel_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Enum para gerenciar o estado complexo do nosso fluxo de pagamento.
enum CheckoutStatus {
  initial,
  loading,
  priceDiscovered_InsufficientBalance,
  balanceVerified_ReadyToConfirm,
  paymentConfirmed,
  error,
}

class PayForTravelProvider with ChangeNotifier {
  CheckoutStatus _status = CheckoutStatus.initial;
  double? _estimatedPrice;
  String? _checkoutUrl;
  String _errorMessage = '';

  // --- Getters para a UI ---
  CheckoutStatus get status => _status;
  double? get estimatedPrice => _estimatedPrice;
  String get errorMessage => _errorMessage;

  /// Retorna o texto do botão com base no estado atual.
  String get buttonText {
    switch (_status) {
      case CheckoutStatus.initial:
        // Enquanto as localizações não estão prontas, o botão deve estar desabilitado
        // mas podemos mostrar um texto padrão.
        return 'Confirmar Corrida';
      case CheckoutStatus.loading:
        return 'Verificando...';
      case CheckoutStatus.priceDiscovered_InsufficientBalance:
        return 'Adicionar Saldo (€${_estimatedPrice!.toStringAsFixed(2)})';
      case CheckoutStatus.balanceVerified_ReadyToConfirm:
        return 'Confirmar Corrida';
      case CheckoutStatus.error:
        return 'Tentar Novamente';
      default:
        return 'Confirmar';
    }
  }

  /// Reseta o provedor para seu estado inicial.
  void resetState() {
    _status = CheckoutStatus.initial;
    _estimatedPrice = null;
    _checkoutUrl = null;
    _errorMessage = '';
    notifyListeners();
  }

  /// ESTE É O MÉTODO QUE ESTAVA FALTANDO.
  /// Ele é chamado automaticamente pela tela para iniciar a verificação.
  Future<void> checkPriceAndBalance({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    // Só executa se estiver no estado inicial para evitar chamadas duplicadas.
    if (_status != CheckoutStatus.initial) return;

    _status = CheckoutStatus.loading;
    notifyListeners();

    final result = await PayForTravelService.callPayForTravelApi(
      origin: origin,
      destination: destination,
      vehicleCategory: vehicleCategory,
    );

    switch (result.status) {
      case 'NEEDS_EXTERNAL_PAYMENT':
        _estimatedPrice = (result.data!['paymentAmount'] as num).toDouble();
        _checkoutUrl = result.data!['checkout_url'];
        _status = CheckoutStatus.priceDiscovered_InsufficientBalance;
        break;
      case 'SUCCESS_HAS_BALANCE':
        _status = CheckoutStatus.balanceVerified_ReadyToConfirm;
        break;
      case 'ERROR':
        _errorMessage = result.errorMessage ?? 'Ocorreu um erro inesperado.';
        _status = CheckoutStatus.error;
        break;
    }
    
    notifyListeners();
  }

  /// Este método é chamado apenas quando o USUÁRIO CLICA no botão.
  Future<void> handlePaymentAction({
    required LatLng origin,
    required LatLng destination,
    required String vehicleCategory,
  }) async {
    // Se o estado já foi verificado e o usuário tem saldo, confirma o pagamento.
    if (_status == CheckoutStatus.balanceVerified_ReadyToConfirm) {
      _status = CheckoutStatus.paymentConfirmed;
      notifyListeners();
      return;
    }

    // Se o preço foi descoberto e o usuário precisa adicionar saldo, abre a URL.
    if (_status == CheckoutStatus.priceDiscovered_InsufficientBalance && _checkoutUrl != null) {
      await launchUrl(Uri.parse(_checkoutUrl!), mode: LaunchMode.externalApplication);
      return;
    }

    // Se houve um erro, o clique no botão tenta a verificação novamente.
    if (_status == CheckoutStatus.error) {
       // Reseta o estado para permitir uma nova verificação
       resetState();
       await checkPriceAndBalance(
        origin: origin,
        destination: destination,
        vehicleCategory: vehicleCategory
      );
    }
  }
}
