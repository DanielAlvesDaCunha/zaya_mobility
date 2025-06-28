import 'dart:async';
import 'package:flutter/material.dart';
import 'package:syt/payment/data/service/ApiServiceRevolut.dart';
import 'package:url_launcher/url_launcher.dart';

class PaymentProviderRevolut extends ChangeNotifier {
  double _saldoSyt = 0.0;
  double get saldoSyt => _saldoSyt;

  bool _isProcessingPayment = false;
  bool get isProcessingPayment => _isProcessingPayment;

  double? _saldoAntesPagamento;
  Timer? _pollingTimer; // Timer para checar saldo periodicamente

  final ApiService _apiService = ApiService();

  PaymentProvider() {
    loadBalanceData();
  }

  /// Carrega o saldo inicial
  Future<void> loadBalanceData() async {
    try {
      final data = await _apiService.fetchBalance();
      final rawSaldo = data['balance'];
      final int saldoInteiro = int.tryParse(rawSaldo.toString()) ?? 0;
      // Divide por 100 para converter de centavos para euros
      final double valor = saldoInteiro / 100;
      _saldoSyt = valor;
      notifyListeners();
    } catch (e) {
      debugPrint("Erro ao carregar saldo: $e");
    }
  }

  /// Faz a recarga: chama o endpoint, abre o link do checkout
  Future<void> topUp(double amount) async {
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

      final uri = Uri.parse(checkoutUrl);

      // Abre link
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);

        // Inicia polling para checar saldo periodicamente
        _startCheckBalanceLoop();
      } else {
        throw "Não foi possível abrir a URL: $checkoutUrl";
      }
    } catch (e, stack) {
      debugPrint("Erro ao abrir checkout: $e\n$stack");
      _isProcessingPayment = false;
      notifyListeners();
    }
  }

  /// Checa saldo periodicamente até mudar ou até 2 minutos
  void _startCheckBalanceLoop() {
    // Cancela qualquer timer antigo antes de criar um novo
    _pollingTimer?.cancel();

    // Intervalo de 5 segundos (exemplo)
    const interval = Duration(seconds: 5);
    // Tempo limite total (exemplo: 2 minutos)
    const timeout = Duration(minutes: 2);
    final endTime = DateTime.now().add(timeout);

    _pollingTimer = Timer.periodic(interval, (timer) async {
      // Se passou o tempo limite, para de checar
      if (DateTime.now().isAfter(endTime)) {
        timer.cancel();
        debugPrint("Tempo limite atingido. Parando polling de saldo.");
        return;
      }

      // Carrega o saldo e compara
      await loadBalanceData();
      if (_saldoSyt != _saldoAntesPagamento) {
        // Saldo mudou => finaliza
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
}
