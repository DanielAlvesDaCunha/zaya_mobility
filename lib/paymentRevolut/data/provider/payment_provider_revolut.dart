// payment_provider_revolut.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:syt/paymentRevolut/Ui/payment_web_view.dart';
import 'package:syt/paymentRevolut/data/service/api_service_revolut.dart';
// Importe a nova tela da WebView que você criou

class PaymentProviderRevolut extends ChangeNotifier {
  double _saldoSyt = 0.0;
  double get saldoSyt => _saldoSyt;

  bool _isProcessingPayment = false;
  bool get isProcessingPayment => _isProcessingPayment;

  double? _saldoAntesPagamento;
  Timer? _pollingTimer;

  final ApiService _apiService = ApiService();

  PaymentProviderRevolut() {
    loadBalanceData();
  }

  /// Carrega o saldo inicial
  Future<void> loadBalanceData() async {
    try {
      final data = await _apiService.fetchBalance();
      final rawSaldo = data['balance'];
      final int saldoInteiro = int.tryParse(rawSaldo.toString()) ?? 0;
      final double valor = saldoInteiro / 100;
      _saldoSyt = valor;
      notifyListeners();
    } catch (e) {
      debugPrint("Erro ao carregar saldo: $e");
    }
  }

  /// Faz a recarga: chama o endpoint e abre a WebView.
  Future<void> topUp(BuildContext context, double amount) async {
    try {
      _saldoAntesPagamento = _saldoSyt;
      _isProcessingPayment = true;
      notifyListeners();

      final bannerData = await _apiService.fetchPromotionalBannerParams(
        paymentAmount: amount,
        currency: 'EUR',
      );
      final checkoutUrl = bannerData['checkout_url'];
      if (checkoutUrl == null) {
        throw "checkout_url não retornado pelo backend";
      }

      // NAVEGA PARA A TELA DA WEBVIEW
      final paymentResult = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => PaymentWebViewScreen(url: checkoutUrl),
        ),
      );

      // O código abaixo só roda DEPOIS que a WebView for fechada (Navigator.pop)
      debugPrint("Resultado da WebView: $paymentResult");

      // Se o pagamento foi bem-sucedido (ou o usuário completou o fluxo),
      // iniciamos a verificação do saldo.
      if (paymentResult == true) {
        debugPrint("Iniciando verificação de saldo após WebView.");
        _startCheckBalanceLoop();
      } else {
        // Se a WebView foi fechada sem sucesso, cancelamos o processamento.
        _isProcessingPayment = false;
        notifyListeners();
      }
    } catch (e, stack) {
      debugPrint("Erro ao abrir checkout: $e\n$stack");
      _isProcessingPayment = false;
      notifyListeners();
    }
  }

  /// Checa saldo periodicamente até mudar ou até 2 minutos
  void _startCheckBalanceLoop() {
    _pollingTimer?.cancel();

    const interval = Duration(seconds: 5);
    const timeout = Duration(minutes: 2);
    final endTime = DateTime.now().add(timeout);

    _pollingTimer = Timer.periodic(interval, (timer) async {
      if (DateTime.now().isAfter(endTime)) {
        timer.cancel();
        _isProcessingPayment = false; // Garante que o estado de processamento termine
        notifyListeners();
        debugPrint("Tempo limite atingido. Parando polling de saldo.");
        // OPCIONAL: Mostrar uma mensagem para o usuário informando que o saldo
        // ainda não foi atualizado e para ele verificar mais tarde.
        return;
      }

      await loadBalanceData();
      if (_saldoSyt != _saldoAntesPagamento) {
        debugPrint(
            "Saldo mudou de $_saldoAntesPagamento para $_saldoSyt. Concluindo pagamento.");
        _isProcessingPayment = false;
        notifyListeners();
        timer.cancel();
      }
    });
  }

  /// Se quiser chamar manualmente
  Future<void> checkPaymentStatus() async {
    await loadBalanceData();
    if (_saldoAntesPagamento != null && _saldoSyt != _saldoAntesPagamento) {
      _isProcessingPayment = false;
      notifyListeners();
    }
  }

  // Cancela o timer se o provider for descartado para evitar memory leaks
  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }
}