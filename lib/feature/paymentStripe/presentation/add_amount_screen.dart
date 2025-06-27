// add_amount_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:http/http.dart' as http;
import 'package:syt/feature/paymentStripe/service/mock.dart';

class AddAmountScreen extends StatefulWidget {
  const AddAmountScreen({super.key});

  @override
  _AddAmountScreenState createState() => _AddAmountScreenState();
}

class _AddAmountScreenState extends State<AddAmountScreen> {
  final TextEditingController _amountController = TextEditingController();
  bool _isLoading = false;
  bool useMockBackend = true;

  @override
  void initState() {
    super.initState();
    _formatAmount();
    _amountController.addListener(_formatAmount);
  }

  @override
  void dispose() {
    _amountController.removeListener(_formatAmount);
    _amountController.dispose();
    super.dispose();
  }
  
  void _formatAmount() {
    String text = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (text.isEmpty) text = '0';
    double value = int.parse(text) / 100;
    String newText = "€ ${value.toStringAsFixed(2).replaceAll('.', ',')}";
    _amountController.value = _amountController.value.copyWith(
        text: newText,
        selection: TextSelection.fromPosition(TextPosition(offset: newText.length)),
    );
  }

  void _setAmount(int amount) {
    _amountController.text = (amount * 100).toString(); 
  }

  Future<void> _handlePayment() async {
    final String cleanText = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanText.isEmpty) return;
    final int amountInCents = int.parse(cleanText);

    if (amountInCents <= 50) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('O valor deve ser de no mínimo € 0,51.')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final paymentSheetParams = await _createPaymentSheetParams(amountInCents);

      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          merchantDisplayName: 'Syt Teste',
          paymentIntentClientSecret: paymentSheetParams['paymentIntent'],
          customerEphemeralKeySecret: paymentSheetParams['ephemeralKey'],
          customerId: paymentSheetParams['customer'],
          allowsDelayedPaymentMethods: true,
          style: ThemeMode.dark,
        ),
      );

      await Stripe.instance.presentPaymentSheet();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pagamento de ${_amountController.text} realizado com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.of(context).pop(true);

    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro no pagamento: ${e.error.localizedMessage ?? e.error.message}')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ocorreu um erro inesperado: $e')));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<Map<String, dynamic>> _createPaymentSheetParams(int amountInCents) async {
  
  if (useMockBackend) {
    // SE ESTIVER USANDO O MOCK, CHAME O SERVIÇO FALSO
    final mockService = MockApiService();
    return await mockService.createSubscriptionIntent(); // Ou a outra função, dependendo do caso

  } else {
    // QUANDO O BACKEND ESTIVER PRONTO, O CÓDIGO REAL SERÁ EXECUTADO
    final url = Uri.parse('https://sua-api.com/api/subscriptions/create-intent/');
    
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        // 'Authorization': 'Bearer SEU_TOKEN_JWT', // Adicionar autenticação real
      },
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Falha ao criar parâmetros do PaymentSheet: ${response.body}');
    }
  }
}


  @override
  Widget build(BuildContext context) {
    // O build da UI continua o mesmo
    return Scaffold( 
       backgroundColor: const Color(0xFF121212), 
       appBar: AppBar( 
         title: const Text('Adicionar saldo', style: TextStyle(color: Colors.white)), 
         backgroundColor: Colors.transparent, 
         elevation: 0, 
         iconTheme: const IconThemeData(color: Colors.white), 
       ), 
       body: Padding( 
         padding: const EdgeInsets.all(16.0), 
         child: Column( 
           crossAxisAlignment: CrossAxisAlignment.start, 
           children: [ 
             const Text('Quanto você quer adicionar ao seu saldo?', style: TextStyle(color: Colors.white70, fontSize: 18)), 
             const SizedBox(height: 20), 
             TextFormField( 
               controller: _amountController, 
               textAlign: TextAlign.center, 
               style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold), 
               decoration: const InputDecoration( 
                 border: InputBorder.none, 
                 hintText: "€ 0,00", 
                 hintStyle: TextStyle(color: Colors.white24, fontSize: 48, fontWeight: FontWeight.bold) 
               ), 
               keyboardType: TextInputType.number, 
               inputFormatters: [FilteringTextInputFormatter.digitsOnly], 
             ), 
             const Divider(color: Colors.white24), 
             const SizedBox(height: 8), 
             const Text('Insira um valor ou escolha uma das opções abaixo.', style: TextStyle(color: Colors.white60, fontSize: 14)), 
             const SizedBox(height: 20), 
             Row( 
               mainAxisAlignment: MainAxisAlignment.spaceEvenly, 
               children: [ 
                 _buildAmountButton(10), 
                 _buildAmountButton(20), 
                 _buildAmountButton(50), 
               ], 
             ), 
             const Spacer(),
             SizedBox( 
               width: double.infinity, 
               child: ElevatedButton( 
                 style: ElevatedButton.styleFrom( 
                   backgroundColor: Colors.white, 
                   foregroundColor: Colors.black, 
                   padding: const EdgeInsets.symmetric(vertical: 16), 
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), 
                 ), 
                 onPressed: _isLoading ? null : _handlePayment, 
                 child: _isLoading 
                     ? const SizedBox( height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.black)) 
                     : const Text('Adicionar saldo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), 
               ), 
             ), 
           ], 
         ), 
       ), 
     ); 
  }

  Widget _buildAmountButton(int amount) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: OutlinedButton(
          onPressed: () => _setAmount(amount),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            side: const BorderSide(color: Colors.white30),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Text('€$amount', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}