import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Importamos o seu PaymentMethod com o MESMO APELIDO
import 'package:syt/feature/paymentStripe/models/payment_method.dart' as app_models;

// Corrija este import para o caminho CERTO do seu novo PaymentProvider

import 'package:syt/feature/paymentStripe/presentation/add_amount_screen.dart';
import 'package:syt/feature/paymentStripe/presentation/add_payment_method_screen.dart';
import 'package:syt/payment/data/provider/PaymentProvider.dart';


class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  _WalletScreenState createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  String? _selectedPaymentMethodId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PaymentProvider>().loadWalletData();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: const Text('Carteira', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Consumer<PaymentProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.paymentMethods.isEmpty) {
            return const Center(child: CircularProgressIndicator(color: Colors.white));
          }

          return RefreshIndicator(
            onRefresh: () => provider.loadWalletData(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildBalanceCard(context, provider.userBalance),
                  const SizedBox(height: 32),
                  const Text('Formas de Pagamento', style: TextStyle(color: Colors.white70, fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  ...provider.paymentMethods.map((method) => _buildPaymentMethodTile(method)),
                  _buildAddCardTile(context),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBalanceCard(BuildContext context, String balance) {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: const Color(0xFF2a2a2a),
        borderRadius: BorderRadius.circular(16.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Syt Credits', style: TextStyle(color: Colors.white70, fontSize: 18)),
          const SizedBox(height: 8),
          Text('€ $balance', style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddAmountScreen())),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.0)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            icon: const Icon(Icons.add_circle),
            label: const Text('Adicionar saldo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // A função agora espera um objeto do tipo app_models.PaymentMethod
  Widget _buildPaymentMethodTile(app_models.PaymentMethod method) {
    _selectedPaymentMethodId ??= method.id;

    return ListTile(
      onTap: () => setState(() => _selectedPaymentMethodId = method.id),
      leading: Icon(_getCardIcon(method.brand), color: Colors.white),
      title: Text('${method.brand.capitalize()} terminando em ${method.last4}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
      trailing: _selectedPaymentMethodId == method.id ? const Icon(Icons.check_circle, color: Colors.greenAccent) : null,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildAddCardTile(BuildContext context) {
    return ListTile(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddPaymentMethodScreen())),
      leading: const Icon(Icons.add, color: Colors.white),
      title: const Text('Adicionar forma de pagamento', style: TextStyle(color: Colors.white)),
      contentPadding: EdgeInsets.zero,
    );
  }

  IconData _getCardIcon(String brand) {
    if (brand.toLowerCase() == 'visa') return Icons.credit_card;
    if (brand.toLowerCase() == 'mastercard') return Icons.credit_card;
    return Icons.credit_card;
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return "";
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }
}