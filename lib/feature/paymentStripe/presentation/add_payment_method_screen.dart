// add_payment_method_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:http/http.dart' as http;

class AddPaymentMethodScreen extends StatefulWidget {
  const AddPaymentMethodScreen({super.key});

  @override
  _AddPaymentMethodScreenState createState() => _AddPaymentMethodScreenState();
}

class _AddPaymentMethodScreenState extends State<AddPaymentMethodScreen> {
  bool _isLoading = false;

  Future<void> _handleAddCreditCard() async {
    setState(() => _isLoading = true);

    try {
      final setupIntentParams = await _createSetupIntentParams();

      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          merchantDisplayName: 'Syt Teste',
          setupIntentClientSecret: setupIntentParams['setupIntent'],
          customerEphemeralKeySecret: setupIntentParams['ephemeralKey'],
          customerId: setupIntentParams['customer'],
          style: ThemeMode.dark,
        ),
      );

      await Stripe.instance.presentPaymentSheet();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cartão adicionado com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.of(context).pop(true);

    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao adicionar cartão: ${e.error.localizedMessage ?? e.error.message}')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ocorreu um erro inesperado: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<Map<String, dynamic>> _createSetupIntentParams() async {
    final url = Uri.parse('https://stripe-mobile-payment-sheet.glitch.me/payment-sheet');
    
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'setup_future_usage': 'off_session', 
        'currency': 'eur',
      }),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Falha ao criar SetupIntent. Status: ${response.statusCode}, Body: ${response.body}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        // =======================================================
        // >> MUDANÇA VISUAL PARA TESTE AQUI <<
        // =======================================================
        title: const Text('Adicionar Pagamento (v2)', style: TextStyle(color: Colors.white)),
        // =======================================================
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Stack(
        children: [
          ListView(
            children: [
              _buildPaymentOptionTile(
                icon: Icons.credit_card,
                text: 'Cartão de crédito ou de débito',
                onTap: _handleAddCreditCard,
              ),
              _buildPaymentOptionTile(
                icon: Icons.paypal, 
                text: 'PayPal',
                onTap: () {},
              ),
              _buildPaymentOptionTile(
                icon: Icons.card_giftcard,
                text: 'Cartão de Oferta',
                onTap: () {},
              ),
            ],
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPaymentOptionTile({required IconData icon, required String text, VoidCallback? onTap}) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(text, style: const TextStyle(color: Colors.white)),
      onTap: _isLoading ? null : onTap,
      trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 16),
    );
  }
}