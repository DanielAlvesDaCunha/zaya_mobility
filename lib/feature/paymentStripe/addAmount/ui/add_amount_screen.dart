// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:provider/provider.dart';
// import 'package:syt/feature/paymentStripe/payment/provider/payment_provider.dart';

// class AddAmountScreen extends StatefulWidget {
//   const AddAmountScreen({super.key});

//   @override
//   _AddAmountScreenState createState() => _AddAmountScreenState();
// }

// class _AddAmountScreenState extends State<AddAmountScreen> {
//   final TextEditingController _amountController = TextEditingController();

//   @override
//   void initState() {
//     super.initState();
//     _formatAmount();
//     _amountController.addListener(_formatAmount);
//   }

//   @override
//   void dispose() {
//     _amountController.removeListener(_formatAmount);
//     _amountController.dispose();
//     super.dispose();
//   }
  
//   void _formatAmount() {
//     String text = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
//     if (text.isEmpty) text = '0';
//     double value = int.parse(text) / 100;
//     String newText = "€ ${value.toStringAsFixed(2).replaceAll('.', ',')}";
//     _amountController.value = _amountController.value.copyWith(
//         text: newText,
//         selection: TextSelection.fromPosition(TextPosition(offset: newText.length)),
//     );
//   }

//   void _setAmount(int amount) {
//     _amountController.text = (amount * 100).toString(); 
//   }

//   Future<void> _handlePayment() async {
//     final String cleanText = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
//     if (cleanText.isEmpty) return;
//     final int amountInCents = int.parse(cleanText);

//     if (amountInCents <= 50) {
//       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('O valor deve ser de no mínimo € 0,51.')));
//       return;
//     }

//     final paymentProvider = context.read<PaymentProvider>();
//     final success = await paymentProvider.addAmount(amountInCents);

//     if (success && mounted) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(
//           content: Text('Pagamento de ${_amountController.text} realizado com sucesso!'),
//           backgroundColor: Colors.green,
//         ),
//       );
//       Navigator.of(context).pop(true);
//     } else if (!success && mounted) {
//        ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Ocorreu um erro no pagamento.')),
//       );
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final mediaQuery = MediaQuery.of(context);
//     final screenWidth = mediaQuery.size.width;
//     final screenHeight = mediaQuery.size.height;

//     // Valores responsivos
//     final double amountFontSize = screenWidth < 360 ? 40.0 : 48.0;
//     final double titleFontSize = screenWidth < 360 ? 16.0 : 18.0;
//     final double bodyFontSize = screenWidth < 360 ? 12.0 : 14.0;
//     final double buttonFontSize = screenWidth < 360 ? 14.0 : 16.0;
//     final double verticalPadding = screenHeight * 0.02;
//     final double horizontalGutter = screenWidth * 0.02; // Espaço entre botões

//     return Scaffold( 
//        backgroundColor: Colors.white, 
//        appBar: AppBar(
      
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         automaticallyImplyLeading: false, // Mantém o botão de voltar
//         iconTheme: const IconThemeData(color: Colors.black),
//       ),
//        body: SingleChildScrollView(
//          child: Padding( 
//            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0), 
//            child: Consumer<PaymentProvider>(
//              builder: (context, provider, child) {
//                return Column( 
//                  crossAxisAlignment: CrossAxisAlignment.start, 
//                  children: [ 
//                    Text('Quanto você quer adicionar ao seu saldo?', style: TextStyle(color: Colors.black87, fontSize: titleFontSize)), 
//                    SizedBox(height: verticalPadding),
//                    TextFormField( 
//                      controller: _amountController, 
//                      textAlign: TextAlign.center, 
//                      style: TextStyle(color: Colors.black, fontSize: amountFontSize, fontWeight: FontWeight.bold), 
//                      decoration: InputDecoration( 
//                        border: InputBorder.none, 
//                        hintText: "€ 0,00", 
//                        hintStyle: TextStyle(color: Colors.black26, fontSize: amountFontSize, fontWeight: FontWeight.bold) 
//                      ), 
//                      keyboardType: TextInputType.number, 
//                      inputFormatters: [FilteringTextInputFormatter.digitsOnly], 
//                    ), 
//                    const Divider(color: Colors.black26), 
//                    SizedBox(height: screenHeight * 0.01),
//                    Text('Insira um valor ou escolha uma das opções abaixo.', style: TextStyle(color: Colors.black54, fontSize: bodyFontSize)), 
//                    SizedBox(height: verticalPadding),
//                    Row( 
//                      children: [ 
//                        Expanded(child: _buildAmountButton(10, buttonFontSize, verticalPadding)),
//                        SizedBox(width: horizontalGutter),
//                        Expanded(child: _buildAmountButton(20, buttonFontSize, verticalPadding)),
//                        SizedBox(width: horizontalGutter),
//                        Expanded(child: _buildAmountButton(50, buttonFontSize, verticalPadding)),
//                      ], 
//                    ),
//                    SizedBox(height: screenHeight * 0.48), // Espaçamento corrigido
//                    SizedBox( 
//                      width: double.infinity, 
//                      child: ElevatedButton( 
//                        style: ElevatedButton.styleFrom( 
//                          backgroundColor: Colors.black,
//                          padding: EdgeInsets.symmetric(vertical: verticalPadding), 
//                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), 
//                        ), 
//                        onPressed: provider.isLoading ? null : _handlePayment, 
//                        child: provider.isLoading
//                            ? const SizedBox( height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)) 
//                            : Text('Adicionar saldo', style: TextStyle(fontSize: titleFontSize, fontWeight: FontWeight.bold, color: Colors.white)), 
//                      ), 
//                    ), 
//                  ], 
//                );
//              },
//            ),
//          ),
//        ), 
//      ); 
//   }

//   Widget _buildAmountButton(int amount, double fontSize, double verticalPadding) {
//     return OutlinedButton(
//       onPressed: () => _setAmount(amount),
//       style: OutlinedButton.styleFrom(
//         padding: EdgeInsets.symmetric(vertical: verticalPadding), // Padding responsivo
//         side: const BorderSide(color: Colors.black38),
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
//       ),
//       child: Text('€$amount', style: TextStyle(color: Colors.black, fontSize: fontSize, fontWeight: FontWeight.bold)),
//     );
//   }
// }