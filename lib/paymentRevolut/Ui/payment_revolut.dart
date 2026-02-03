import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/paymentRevolut/data/provider/payment_provider_revolut.dart';

class PaymentScreenRevolut extends StatelessWidget {
  const PaymentScreenRevolut({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // O provider é pego aqui e já tem acesso ao 'context'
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

              // Card do saldo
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
                        Text(
                          '${paymentProvider.saldoSyt.toStringAsFixed(2)} €',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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

              // Cards de recarga
              Column(
                children: [
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 1,
                    // <-- MUDANÇA: Passamos o 'context' para a função topUp.
                    onPressed: () => paymentProvider.topUp(context, 1),
                  ),
                  SizedBox(height: screenHeight * 0.02),
                  // 10€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 10,
                    // <-- MUDANÇA: Passamos o 'context' para a função topUp.
                    onPressed: () => paymentProvider.topUp(context, 10),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 20€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 20,
                    // <-- MUDANÇA: Passamos o 'context' para a função topUp.
                    onPressed: () => paymentProvider.topUp(context, 20),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 50€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 50,
                    // <-- MUDANÇA: Passamos o 'context' para a função topUp.
                    onPressed: () => paymentProvider.topUp(context, 50),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 100€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 100,
                    // <-- MUDANÇA: Passamos o 'context' para a função topUp.
                    onPressed: () => paymentProvider.topUp(context, 100),
                  ),
                  SizedBox(height: screenHeight * 0.02),

                  // 200€
                  _buildRevolutTopUpContainer(
                    context,
                    amount: 200,
                    // <-- MUDANÇA: Passamos o 'context' para a função topUp.
                    onPressed: () => paymentProvider.topUp(context, 200),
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

  // O widget que constrói o card de recarga.
  Widget _buildRevolutTopUpContainer(
    BuildContext context, {
    required double amount,
    required VoidCallback onPressed, // Este é um `void Function()`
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
                  // <-- MUDANÇA: Agora o botão usa a função 'onPressed' que foi
                  // passada como parâmetro, que já contém a lógica correta.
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