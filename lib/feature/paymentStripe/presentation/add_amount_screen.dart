import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/paymentStripe/provider/payment_provider.dart';
import 'package:syt/payment/data/provider/PaymentProvider.dart';

class AddAmountScreen extends StatefulWidget {
  const AddAmountScreen({super.key});

  @override
  _AddAmountScreenState createState() => _AddAmountScreenState();
}

class _AddAmountScreenState extends State<AddAmountScreen> {
  final TextEditingController _amountController = TextEditingController();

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

  // A TELA AGORA APENAS CHAMA O PROVIDER
  Future<void> _handlePayment() async {
    final String cleanText = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanText.isEmpty) return;
    final int amountInCents = int.parse(cleanText);

    if (amountInCents <= 50) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('O valor deve ser de no mínimo € 0,51.')));
      return;
    }

    // Pega o provider, sem escutar mudanças de estado
    final paymentProvider = context.read<PaymentProvider>();
    final success = await paymentProvider.addAmount(amountInCents);

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pagamento de ${_amountController.text} realizado com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop(true);
    } else if (!success && mounted) {
       ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ocorreu um erro no pagamento.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Usamos Consumer aqui para que o botão seja desabilitado enquanto o provider está ocupado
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
         child: Consumer<PaymentProvider>(
           builder: (context, provider, child) {
             return Column( 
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
                     onPressed: provider.isLoading ? null : _handlePayment, 
                     child: provider.isLoading
                         ? const SizedBox( height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.black)) 
                         : const Text('Adicionar saldo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), 
                   ), 
                 ), 
               ], 
             );
           },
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