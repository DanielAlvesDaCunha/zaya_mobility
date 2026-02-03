// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import 'package:syt/feature/paymentStripe/payment/provider/payment_provider.dart';
// import 'package:syt/paymentRevolut/data/provider/payment_provider_revolut.dart';

// class AddPaymentMethodScreen extends StatefulWidget {
//   const AddPaymentMethodScreen({super.key});

//   @override
//   _AddPaymentMethodScreenState createState() => _AddPaymentMethodScreenState();
// }

// class _AddPaymentMethodScreenState extends State<AddPaymentMethodScreen> {
  
//   // A TELA AGORA APENAS CHAMA O PROVIDER
//   Future<void> _handleAddCreditCard() async {
//     final paymentProvider = context.read<PaymentProvider>();
//     final success = await paymentProvider.addCreditCard();

//     if (success && mounted) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(
//           content: Text('Cartão adicionado com sucesso!'),
//           backgroundColor: Colors.green,
//         ),
//       );
//       Navigator.of(context).pop(true);
//     } else if (!success && mounted) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Ocorreu um erro ao adicionar o cartão.')),
//       );
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: const Color.fromARGB(255, 255, 255, 255),
//       appBar: AppBar(
//                 title: const Center(
//           child: Text('Adicionar saldo', style: TextStyle(color: Color.fromARGB(255, 0, 0, 0), fontSize: 25)),
//         ),

//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         automaticallyImplyLeading: false, // Removes the back button
//         iconTheme: const IconThemeData(color: Colors.black),
//       ),
//       body: Consumer<PaymentProvider>(
//         builder: (context, provider, child) {
//           return Stack(
//             children: [
//               ListView(
//                 children: [
//                   _buildPaymentOptionTile(
//                     icon: Icons.credit_card,
//                     text: 'Cartão de crédito ou de débito',
//                     onTap: provider.isLoading ? null : _handleAddCreditCard,
//                   ),
                  
//                 ],
//               ),
//               if (provider.isLoading)
//                 Container(
//                   color: Colors.black.withOpacity(0.5),
//                   child: const Center(
//                     child: CircularProgressIndicator(color: Color.fromARGB(255, 0, 0, 0)),
//                   ),
//                 ),
//             ],
//           );
//         },
//       ),
//     );
//   }

//   Widget _buildPaymentOptionTile({required IconData icon, required String text, VoidCallback? onTap}) {
//     return ListTile(
//       leading: Icon(icon, color: const Color.fromARGB(255, 0, 0, 0)),
//       title: Text(text, style: const TextStyle(color: Color.fromARGB(255, 0, 0, 0))),
//       onTap: onTap,
//       trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 16),
//     );
//   }
// }