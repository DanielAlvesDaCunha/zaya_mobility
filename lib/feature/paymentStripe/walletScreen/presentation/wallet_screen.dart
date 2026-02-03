// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import 'package:syt/feature/paymentStripe/addMethod/models/payment_method.dart' as app_models;
// import 'package:syt/feature/paymentStripe/addAmount/ui/add_amount_screen.dart';
// import 'package:syt/feature/paymentStripe/addMethod/ui/add_payment_method_screen.dart';
// import 'package:syt/feature/paymentStripe/payment/provider/payment_provider.dart';

// class WalletScreen extends StatefulWidget {
//   const WalletScreen({super.key});

//   @override
//   _WalletScreenState createState() => _WalletScreenState();
// }

// class _WalletScreenState extends State<WalletScreen> {
//   String? _selectedPaymentMethodId;

//   final List<app_models.PaymentMethod> _mockPaymentMethods = [
//     app_models.PaymentMethod(id: 'pm_1', brand: 'Visa', last4: '4242'),
//     app_models.PaymentMethod(id: 'pm_2', brand: 'Mastercard', last4: '5555'),
//   ];

//   @override
//   void initState() {
//     super.initState();
//     if (_mockPaymentMethods.isNotEmpty) {
//       _selectedPaymentMethodId = _mockPaymentMethods.first.id;
//     }
//   }

//   @override
//   Widget build(BuildContext context) {
//     final mediaQuery = MediaQuery.of(context);
//     final screenWidth = mediaQuery.size.width;
//     final screenHeight = mediaQuery.size.height;

//     // Valores responsivos
//     final double balanceFontSize = screenWidth < 360 ? 32.0 : 36.0;
//     final double titleFontSize = screenWidth < 360 ? 16.0 : 18.0;
//     final double buttonFontSize = screenWidth < 360 ? 14.0 : 16.0;
//     final double cardPadding = screenWidth * 0.06;
    
//     // Espaçamentos responsivos
//     final double verticalSpacing = screenHeight * 0.04; // Espaço maior
//     final double spaceSmall = screenHeight * 0.01;      // Espaço pequeno (substitui o de 8)
//     final double spaceMedium = screenHeight * 0.03;     // Espaço médio (substitui o de 24)


//     return Scaffold(
//       backgroundColor: Colors.white,
//       appBar: AppBar(
//         backgroundColor: Colors.transparent,
//         elevation: 0,
//         iconTheme: const IconThemeData(color: Colors.black),
//         automaticallyImplyLeading: false,
//       ),
//       body: SingleChildScrollView(
//         physics: const AlwaysScrollableScrollPhysics(),
//         padding: const EdgeInsets.symmetric(horizontal: 16.0),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.stretch,
//           children: [
//             _buildBalanceCard(
//               context,
//               "192,92",
//               balanceFontSize: balanceFontSize,
//               titleFontSize: titleFontSize,
//               buttonFontSize: buttonFontSize,
//               padding: cardPadding,
//               spaceSmall: spaceSmall,
//               spaceMedium: spaceMedium,
//             ),
//             SizedBox(height: verticalSpacing),
//             Text(
//               'Formas de Pagamento',
//               style: TextStyle(
//                   color: Colors.black54,
//                   fontSize: titleFontSize,
//                   fontWeight: FontWeight.bold),
//             ),
//             _buildAddCardTile(context, titleFontSize),
//             ..._mockPaymentMethods.map((method) => _buildPaymentMethodTile(method, titleFontSize)),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildBalanceCard(BuildContext context, String balance, {
//     required double balanceFontSize,
//     required double titleFontSize,
//     required double buttonFontSize,
//     required double padding,
//     required double spaceSmall,
//     required double spaceMedium,
//   }) {
//     return Container(
//       padding: EdgeInsets.all(padding),
//       decoration: BoxDecoration(
//         color: const Color(0xFF0770B2),
//         borderRadius: BorderRadius.circular(16.0),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text('Syt Credits', style: TextStyle(color: Colors.white70, fontSize: titleFontSize)),
//           SizedBox(height: spaceSmall), // <-- Valor responsivo
//           Text('€ $balance',
//               style: TextStyle(
//                   color: Colors.white,
//                   fontSize: balanceFontSize,
//                   fontWeight: FontWeight.bold)),
//           SizedBox(height: spaceMedium), // <-- Valor responsivo
//           ElevatedButton.icon(
//             onPressed: () => Navigator.push(context,
//                 MaterialPageRoute(builder: (_) => const AddAmountScreen())),
//             style: ElevatedButton.styleFrom(
//               backgroundColor: Colors.white,
//               foregroundColor: Colors.black,
//               shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(24.0)),
//               padding:
//                   const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
//             ),
//             icon: const Icon(Icons.add_circle),
//             label: Text('Adicionar saldo',
//                 style: TextStyle(fontSize: buttonFontSize, fontWeight: FontWeight.bold)),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _buildPaymentMethodTile(app_models.PaymentMethod method, double fontSize) {
//     return ListTile(
//       onTap: () => setState(() => _selectedPaymentMethodId = method.id),
//       leading: Icon(_getCardIcon(method.brand), color: Colors.black87),
//       title: Text(
//         '${method.brand.capitalize()} terminando em ${method.last4}',
//         style: TextStyle(color: Colors.black, fontWeight: FontWeight.w500, fontSize: fontSize - 2),
//       ),
//       trailing: _selectedPaymentMethodId == method.id
//           ? const Icon(Icons.check_circle, color: Colors.green)
//           : null,
//       contentPadding: EdgeInsets.zero,
//     );
//   }

//   Widget _buildAddCardTile(BuildContext context, double fontSize) {
//     return ListTile(
//       onTap: () => Navigator.push(context,
//           MaterialPageRoute(builder: (_) => const AddPaymentMethodScreen())),
//       leading: const Icon(Icons.add, color: Colors.black),
//       title: Text('Adicionar forma de pagamento',
//           style: TextStyle(color: Colors.black, fontSize: fontSize - 2)),
//       contentPadding: EdgeInsets.zero,
//     );
//   }

//   IconData _getCardIcon(String brand) {
//     if (brand.toLowerCase() == 'visa') return Icons.credit_card;
//     if (brand.toLowerCase() == 'mastercard') return Icons.credit_card;
//     return Icons.credit_card;
//   }
// }

// extension StringExtension on String {
//   String capitalize() {
//     if (isEmpty) return "";
//     return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
//   }
// }