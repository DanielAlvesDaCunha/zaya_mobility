import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/payment/data/provider/PaymentProvider.dart';

class PaymentScreen extends StatelessWidget {
  const PaymentScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final paymentProvider = context.watch<PaymentProviderRevolut>();

    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final horizontalPadding = screenWidth * 0.06;
    final topPadding = screenHeight * 0.08;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(
            top: topPadding,
            left: horizontalPadding,
            right: horizontalPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Título
              Text(
                'Pagamento',
                style: TextStyle(
                  fontSize: screenWidth * 0.06,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: screenHeight * 0.02),

              // Card do saldo com a indicação de "Processando pagamento"
              Container(
                padding: EdgeInsets.all(screenWidth * 0.07),
                decoration: BoxDecoration(
                  color: const Color(0xFF0a488c),
                  borderRadius: BorderRadius.circular(32.0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saldo Syt',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: screenWidth * 0.06,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    Row(
                      children: [
                        // Valor do saldo
                        Text(
                          '${paymentProvider.saldoSyt.toStringAsFixed(2)} €',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        // Se estiver processando pagamento, exibe com espaçamento extra
                        if (paymentProvider.isProcessingPayment) ...[
                          const SizedBox(width: 40),
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            "Processando pagamento",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: screenHeight * 0.03),

              // Aqui você cria os cards de recarga
              Column(
                children: [
                  // 10€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 10,
                    onPressed: () => paymentProvider.topUp(10),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 20€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 20,
                    onPressed: () => paymentProvider.topUp(20),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 50€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 50,
                    onPressed: () => paymentProvider.topUp(50),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 100€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 100,
                    onPressed: () => paymentProvider.topUp(100),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 200€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 200,
                    onPressed: () => paymentProvider.topUp(200),
                  ),
                  SizedBox(height: screenHeight * 0.02),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRevolutTopUpContainer(
    BuildContext context, {
    required double amount,
    required VoidCallback onPressed,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(screenWidth * 0.05),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(16.0),
      ),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_wallet,
            color: Colors.blue[900],
            size: screenWidth * 0.10,
          ),
          SizedBox(width: screenWidth * 0.04),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Recarregar ${amount.toInt()}€",
                  style: TextStyle(
                    fontSize: screenWidth * 0.045,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[900],
                  ),
                ),
                SizedBox(height: screenHeight * 0.01),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[700],
                  ),
                  onPressed: onPressed,
                  child: Text(
                    "Pagar",
                    style: TextStyle(
                      fontSize: screenWidth * 0.045,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
