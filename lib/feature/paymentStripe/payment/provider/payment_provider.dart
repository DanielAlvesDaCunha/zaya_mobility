// import 'dart:convert';

// import 'package:flutter/material.dart';
// import 'package:syt/feature/paymentStripe/addMethod/models/payment_method.dart' as app_models;
// import 'package:syt/feature/paymentStripe/payment/service/mock.dart';
// import 'package:http/http.dart' as http;

// // Flag para controlar o uso do backend mock ou real
// const bool useMockBackend = true;

// class PaymentProvider extends ChangeNotifier {
//   // O provider agora conhece o serviço de mock
//   final MockApiService _mockService = MockApiService();

//   bool _isLoading = false;
//   bool get isLoading => _isLoading;

//   List<app_models.PaymentMethod> _paymentMethods = [];
//   List<app_models.PaymentMethod> get paymentMethods => _paymentMethods;

//   String _userBalance = "0,00";
//   String get userBalance => _userBalance;

//   void _setLoading(bool value) {
//     _isLoading = value;
//     notifyListeners();
//   }

//   Future<void> loadWalletData() async {
//     // TODO: Conectar a um endpoint real para carregar os dados
//     _setLoading(true);
//     _paymentMethods = []; // Simula que não há cartões salvos
//     _userBalance = "192,92"; // Valor de exemplo
//     await Future.delayed(const Duration(milliseconds: 500));
//     _setLoading(false);
//   }

//   // LÓGICA PARA ADICIONAR CARTÃO (SETUP INTENT)
//   Future<bool> addCreditCard() async {
//     _setLoading(true);
//     try {
//       final params = await _createSetupIntentParams();
//       await stripe.Stripe.instance.initPaymentSheet(
//         paymentSheetParameters: stripe.SetupPaymentSheetParameters(
//           merchantDisplayName: 'Syt Teste',
//           setupIntentClientSecret: params['setupIntent'],
//           customerEphemeralKeySecret: params['ephemeralKey'],
//           customerId: params['customer'],
//           style: ThemeMode.dark,
//         ),
//       );
//       await stripe.Stripe.instance.presentPaymentSheet();
//       await loadWalletData(); // Recarrega os dados da carteira
//       _setLoading(false);
//       return true;
//     } catch (e) {
//       _setLoading(false);
//       debugPrint("Erro ao adicionar cartão: $e");
//       return false;
//     }
//   }

//   // LÓGICA PARA ADICIONAR SALDO (PAYMENT INTENT)
//   Future<bool> addAmount(int amountInCents) async {
//     _setLoading(true);
//     try {
//       final params = await _createPaymentSheetParams(amountInCents);
//       await stripe.Stripe.instance.initPaymentSheet(
//         paymentSheetParameters: stripe.SetupPaymentSheetParameters(
//           merchantDisplayName: 'Syt Teste',
//           paymentIntentClientSecret: params['paymentIntent'],
//           customerEphemeralKeySecret: params['ephemeralKey'],
//           customerId: params['customer'],
//           style: ThemeMode.dark,
//         ),
//       );
//       await stripe.Stripe.instance.presentPaymentSheet();
//       _setLoading(false);
//       return true;
//     } catch (e) {
//       _setLoading(false);
//       debugPrint("Erro ao adicionar saldo: $e");
//       return false;
//     }
//   }

//   // MÉTODOS PRIVADOS QUE DECIDEM ENTRE MOCK E API REAL
//   Future<Map<String, dynamic>> _createPaymentSheetParams(int amount) async {
//     if (useMockBackend) {
//       return await _mockService.createOneTimePaymentIntent(amount: amount);
//     } else {
//       final url = Uri.parse('https://sua-api.com/api/wallet/add-amount-intent/');
//       final response = await http.post(url, body: json.encode({'amount': amount}));
//       if (response.statusCode == 200) return json.decode(response.body);
//       throw Exception('Falha ao criar PaymentIntent real');
//     }
//   }

//   Future<Map<String, dynamic>> _createSetupIntentParams() async {
//     if (useMockBackend) {
//       return await _mockService.createSetupIntent();
//     } else {
//       final url = Uri.parse('https://sua-api.com/api/create-setup-intent/');
//       final response = await http.post(url);
//       if (response.statusCode == 200) return json.decode(response.body);
//       throw Exception('Falha ao criar SetupIntent real');
//     }
//   }
// }