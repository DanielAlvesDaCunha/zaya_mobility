import 'dart:async';

class MockApiService {
  // Simula a chamada para adicionar saldo (pagamento único)
  Future<Map<String, dynamic>> createOneTimePaymentIntent({required int amount}) async {
    print("--- MOCK: Criando OneTimePaymentIntent para o valor $amount ---");
    await Future.delayed(const Duration(seconds: 1));
    return {
      'paymentIntent': 'pi_3PcS3aLkdIwHu7ix0p4Tn9OH_secret_pI7S2uQjS8q2h3t4y5u6i7o8',
      'ephemeralKey': 'ek_test_YWNjdF8xT1pldDBMa2RJd0h1N2l4LGRzVW5nNFBYRkRLSjd2c2lEMHRzOXVDVjZySmdKRTQ_00lCoXmuvc',
      'customer': 'cus_Q8NJiG3a2V8g3d',
    };
  }

  // Simula a chamada para salvar um cartão sem cobrar
  Future<Map<String, dynamic>> createSetupIntent() async {
    print("--- MOCK: Criando SetupIntent ---");
    await Future.delayed(const Duration(seconds: 1));
    return {
      'setupIntent': 'seti_1Pc0hdLkdIwHu7ix3X49wTzS_secret_Q8rN3sL2f1g9vJkE4H5a6b7c8d9e0f1',
      'ephemeralKey': 'ek_test_YWNjdF8xT1pldDBMa2RJd0h1N2l4LGRzVW5nNFBYRkRLSjd2c2lEMHRzOXVDVjZySmdKRTQ_00lCoXmuvc',
      'customer': 'cus_Q8NJiG3a2V8g3d',
    };
  }

  // Simula a chamada para criar uma assinatura (pagamento direto)
  Future<Map<String, dynamic>> createSubscriptionIntent() async {
    print("--- MOCK: Criando SubscriptionIntent ---");
    await Future.delayed(const Duration(seconds: 1));
    return {
      'paymentIntent': 'pi_3PbgG8LkdIwHu7ix0s8s2Vwa_secret_o9u1vBzaI35z2sE6kG4T4SgSm',
      'ephemeralKey': 'ek_test_YWNjdF8xT1pldDBMa2RJd0h1N2l4LGRzVW5nNFBYRkRLSjd2c2lEMHRzOXVDVjZySmdKRTQ_00lCoXmuvc',
      'customer': 'cus_Q8NJiG3a2V8g3d',
    };
  }
}