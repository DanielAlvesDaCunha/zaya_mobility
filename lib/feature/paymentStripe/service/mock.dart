// lib/services/mock_api_service.dart

import 'dart:async';

class MockApiService {

  // Simula a chamada para criar uma intenção de assinatura
  Future<Map<String, dynamic>> createSubscriptionIntent() async {
    print("--- USANDO BACKEND MOCK: createSubscriptionIntent ---");
    // Atraso para simular uma chamada de rede
    await Future.delayed(const Duration(seconds: 1));

    // !! IMPORTANTE !!
    // Substitua estes valores por chaves de TESTE REAIS que você gerou
    // no seu Stripe Dashboard ou via Stripe CLI.
    return {
      'paymentIntent': 'pi_3PbgG8LkdIwHu7ix0s8s2Vwa_secret_o9u1vBzaI35z2sE6kG4T4SgSm',
      'ephemeralKey': 'ek_test_YWNjdF8xT1pldDBMa2RJd0h1N2l4LDNacVF2Nml4TjlVYmR1U3pIY0E4MHF5T0hMM0ZTeUk_00ex0fGyQW',
      'customer': 'cus_Q8NJiG3a2V8g3d',
    };
  }

  // Simula a chamada para adicionar saldo (pagamento único)
  Future<Map<String, dynamic>> createOneTimePaymentIntent({required int amount}) async {
    print("--- USANDO BACKEND MOCK: createOneTimePaymentIntent com o valor $amount ---");
    await Future.delayed(const Duration(seconds: 1));

    // Para este, o ideal é gerar um novo PaymentIntent com o valor correto via CLI/Dashboard
    // e colar o novo client_secret aqui para testar.
    return {
      'paymentIntent': 'pi_3PbgHILkdIwHu7ix1pQ2yX5q_secret_3s9a8s7d6f5g4h3j2k1l0p9o8',
      'ephemeralKey': 'ek_test_YWNjdF8xT1pldDBMa2RJd0h1N2l4LDNacVF2Nml4TjlVYmR1U3pIY0E4MHF5T0hMM0ZTeUk_00ex0fGyQW',
      'customer': 'cus_Q8NJiG3a2V8g3d',
    };
  }
}