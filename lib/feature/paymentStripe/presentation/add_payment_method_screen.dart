import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/paymentStripe/provider/payment_provider.dart';
import 'package:syt/payment/data/provider/PaymentProvider.dart';

class AddPaymentMethodScreen extends StatefulWidget {
  const AddPaymentMethodScreen({super.key});

  @override
  _AddPaymentMethodScreenState createState() => _AddPaymentMethodScreenState();
}

class _AddPaymentMethodScreenState extends State<AddPaymentMethodScreen> {
  
  // A TELA AGORA APENAS CHAMA O PROVIDER
  Future<void> _handleAddCreditCard() async {
    final paymentProvider = context.read<PaymentProvider>();
    final success = await paymentProvider.addCreditCard();

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cartão adicionado com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop(true);
    } else if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ocorreu um erro ao adicionar o cartão.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: const Text('Adicionar Pagamento', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Consumer<PaymentProvider>(
        builder: (context, provider, child) {
          return Stack(
            children: [
              ListView(
                children: [
                  _buildPaymentOptionTile(
                    icon: Icons.credit_card,
                    text: 'Cartão de crédito ou de débito',
                    onTap: provider.isLoading ? null : _handleAddCreditCard,
                  ),
                  _buildPaymentOptionTile(
                    icon: Icons.paypal, 
                    text: 'PayPal',
                    onTap: () {}, // A ser implementado
                  ),
                ],
              ),
              if (provider.isLoading)
                Container(
                  color: Colors.black.withOpacity(0.5),
                  child: const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPaymentOptionTile({required IconData icon, required String text, VoidCallback? onTap}) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(text, style: const TextStyle(color: Colors.white)),
      onTap: onTap,
      trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 16),
    );
  }
}