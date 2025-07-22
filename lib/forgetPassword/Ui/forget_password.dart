import 'package:flutter/material.dart';
import 'package:syt/forgetPassword/data/service/forget_password_service.dart';
import 'package:syt/universalWidgets/GradientButton.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({Key? key}) : super(key: key);

  @override
  _ForgotPasswordScreenState createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final emailController = TextEditingController();
  bool _isLoading = false;

  void _resetPassword() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      _showDialog(context, "Atenção", "Por favor, insira seu endereço de e-mail.");
      return;
    }
    setState(() {
      _isLoading = true;
    });
    final result = await PasswordResetService.resetPassword(email: email);
    setState(() {
      _isLoading = false;
    });
    if (result['success'] == true) {
      _showDialog(
        context,
        "Redefinição de senha",
        "Enviaremos instruções para configurar sua senha por e-mail. Se você não receber um e-mail, verifique se inseriu o endereço com o qual se registrou.",
      );
    } else {
      _showDialog(
        context,
        "Erro",
        "Não foi possível enviar o e-mail de redefinição de senha. ${result['message']}",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // AppBar removido conforme solicitado.
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min, // Ocupa apenas o espaço necessário
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Título principal
                Text(
                  "Redefina sua senha",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                // Subtítulo com instruções
                Text(
                  "Digite seu endereço de e-mail abaixo e enviaremos um link com instruções",
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[700],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),

                // Campo de e-mail com ícone
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: "Digite o endereço de e-mail",
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Botão gradient
                GradientButton(
                  text: _isLoading ? 'Carregando...' : 'Enviar',
                  onPressed: _isLoading ? () {} : _resetPassword,
                ),

                // Espaço extra, se desejar
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDialog(BuildContext context, String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Fechar"),
          ),
        ],
      ),
    );
  }
}
