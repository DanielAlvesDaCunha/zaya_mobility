import 'dart:async';
import 'package:flutter/material.dart';
import 'package:syt/main.dart'; // Import para ter acesso ao navigatorKey
import 'package:syt/paymentRevolut/Ui/payment_web_view.dart';
import 'package:syt/paymentRevolut/data/service/api_service_revolut.dart';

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
      // Lida com saldo sendo int ou double
      final double valor = (rawSaldo is int) ? rawSaldo / 100.0 : double.tryParse(rawSaldo.toString()) ?? 0.0;
      
      // Apenas notifica se o saldo realmente mudou
      if (_saldoSyt != valor) {
        _saldoSyt = valor;
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Erro ao carregar saldo: $e");
    }
  }

  /// Faz a recarga: chama o endpoint e abre a WebView.
  Future<void> topUp(BuildContext context, double amount) async {
    // Evita múltiplas chamadas
    if (_isProcessingPayment) return;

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
      
      if (!context.mounted) return;

      final paymentResult = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => PaymentWebViewScreen(url: checkoutUrl),
        ),
      );

      debugPrint("Resultado da WebView: $paymentResult");

      if (paymentResult == true) {
        debugPrint("Iniciando verificação de saldo após WebView.");
        // ✅ CORREÇÃO: Não passamos mais o context para o método de loop
        _startCheckBalanceLoop();
      } else {
        _isProcessingPayment = false;
        notifyListeners();
      }
    } catch (e, stack) {
      debugPrint("Erro ao abrir checkout: $e\n$stack");
      _isProcessingPayment = false;
      notifyListeners();
    }
  }

  /// Checa saldo periodicamente até mudar ou por um tempo limite.
  // ✅ CORREÇÃO: O método não recebe mais o BuildContext
  void _startCheckBalanceLoop() {
    _pollingTimer?.cancel();

    const interval = Duration(seconds: 5);
    const timeout = Duration(minutes: 2);
    final endTime = DateTime.now().add(timeout);

    _pollingTimer = Timer.periodic(interval, (timer) async {
      // ✅ CORREÇÃO: Obtém um contexto seguro usando a chave global
      final context = navigatorKey.currentContext;

      if (DateTime.now().isAfter(endTime)) {
        timer.cancel();
        if (_isProcessingPayment) {
           _isProcessingPayment = false;
           notifyListeners();
           // Usa o contexto seguro para mostrar a SnackBar
           if(context != null) {
              
           }
        }
        debugPrint("Tempo limite atingido. Parando polling de saldo.");
        return;
      }

      await loadBalanceData();
      if (_saldoSyt != _saldoAntesPagamento) {
        debugPrint(
            "Saldo mudou de $_saldoAntesPagamento para $_saldoSyt. Concluindo pagamento.");
        _isProcessingPayment = false;
        timer.cancel();
        notifyListeners();
         // Usa o contexto seguro para mostrar a SnackBar
         if(context != null) {
            
         }
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }
}

