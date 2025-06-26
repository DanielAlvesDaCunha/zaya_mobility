import 'dart:convert';
import 'package:syt/feature/paymentStripe/models/payment_method.dart';
import 'package:syt/feature/paymentStripe/presentation/wallet_screen.dart';
import 'package:syt/feature/paymentStripe/repo/stripe_repository.dart';
import 'package:syt/feature/paymentStripe/service/stripe_api_service.dart';


class StripeRepositoryImpl implements StripeRepository {
  final StripeApiService _apiService = StripeApiService();

  @override
  Future<Map<String, dynamic>> createPaymentSheetParams({required int amount, required String currency}) async {
    // SIMULAÇÃO ATUAL - DEPOIS VAI USAR A API REAL
    print("REPOSITÓRIO: A simular criação de PaymentSheet...");
    await Future.delayed(const Duration(seconds: 1));
    // Quando a API estiver pronta, o código será:
    /*
    final response = await _apiService.post('create-payment-sheet', {
      'amount': amount,
      'currency': currency,
    });
    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Falha ao criar parâmetros do PaymentSheet.');
    }
    */
    // Por agora, retornamos dados falsos para a UI não quebrar.
    return {
      'paymentIntent': 'pi_fake_123',
      'ephemeralKey': 'ek_fake_123',
      'customer': 'cus_fake_123',
    };
  }

  @override
  Future<Map<String, dynamic>> createSetupIntentParams({required String currency}) async {
    // SIMULAÇÃO ATUAL
    print("REPOSITÓRIO: A simular criação de SetupIntent...");
    await Future.delayed(const Duration(seconds: 1));
    return {
      'setupIntent': 'seti_fake_123',
      'ephemeralKey': 'ek_fake_123',
      'customer': 'cus_fake_123',
    };
  }

  @override
  Future<List<PaymentMethod>> getSavedPaymentMethods() async {
    // SIMULAÇÃO ATUAL
    print("REPOSITÓRIO: A simular busca por cartões salvos...");
    await Future.delayed(const Duration(seconds: 1));
    return [
      PaymentMethod(id: 'pm_123abc', brand: 'visa', last4: '4242'),
      PaymentMethod(id: 'pm_456def', brand: 'mastercard', last4: '5555'),
    ];
  }
}