import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart' as stripe; // Damos um prefixo ao stripe também por segurança

// AQUI ESTÁ A CORREÇÃO PRINCIPAL: Usamos 'as' para dar um apelido.
import 'package:syt/feature/paymentStripe/models/payment_method.dart' as app_models;

import 'package:syt/feature/paymentStripe/repo/stripe_repository.dart';
import 'package:syt/feature/paymentStripe/repo/stripe_repository_impl.dart';

class PaymentProvider extends ChangeNotifier {
  final StripeRepository _stripeRepository = StripeRepositoryImpl();

  // Estados da UI
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  // Usamos o nosso tipo com o apelido/prefixo
  List<app_models.PaymentMethod> _paymentMethods = [];
  List<app_models.PaymentMethod> get paymentMethods => _paymentMethods;

  String _userBalance = "0,00";
  String get userBalance => _userBalance;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  // Lógicas de Negócio
  Future<void> loadWalletData() async {
    _setLoading(true);
    _paymentMethods = await _stripeRepository.getSavedPaymentMethods();
    _userBalance = "192,92"; // Valor de exemplo
    _setLoading(false);
  }

  Future<bool> addCreditCard() async {
    _setLoading(true);
    try {
      final params = await _stripeRepository.createSetupIntentParams(currency: 'eur');
      await stripe.Stripe.instance.initPaymentSheet(
        paymentSheetParameters: stripe.SetupPaymentSheetParameters(
          merchantDisplayName: 'Syt Teste',
          setupIntentClientSecret: params['setupIntent'],
          customerEphemeralKeySecret: params['ephemeralKey'],
          customerId: params['customer'],
          style: ThemeMode.dark,
        ),
      );
      await stripe.Stripe.instance.presentPaymentSheet();
      _setLoading(false);
      await loadWalletData();
      return true;
    } catch (e) {
      _setLoading(false);
      debugPrint("Erro ao adicionar cartão: $e");
      return false;
    }
  }

  Future<bool> addAmount(int amountInCents) async {
    _setLoading(true);
    try {
      final params = await _stripeRepository.createPaymentSheetParams(amount: amountInCents, currency: 'eur');
      await stripe.Stripe.instance.initPaymentSheet(
        paymentSheetParameters: stripe.SetupPaymentSheetParameters(
          merchantDisplayName: 'Syt Teste',
          paymentIntentClientSecret: params['paymentIntent'],
          customerEphemeralKeySecret: params['ephemeralKey'],
          customerId: params['customer'],
          style: ThemeMode.dark,
        ),
      );
      await stripe.Stripe.instance.presentPaymentSheet();
      _setLoading(false);
      return true;
    } catch (e) {
      _setLoading(false);
      debugPrint("Erro ao adicionar saldo: $e");
      return false;
    }
  }
}