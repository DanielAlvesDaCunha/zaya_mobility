import 'package:flutter/material.dart';
import 'package:syt/forgetPassword/Ui/ForgetPassword.dart';
import 'package:syt/login/data/service/LoginService.dart';
import 'package:syt/passengerHomeScreen/Ui/PassengerHomeScreen.dart';
import 'package:syt/register/Ui/RegisterPassanger.dart';
import 'package:syt/universalServices/TokenService.dart';

class LoginPassenger extends StatefulWidget {
  const LoginPassenger({super.key});

  @override
  _LoginPassengerState createState() => _LoginPassengerState();
}

class _LoginPassengerState extends State<LoginPassenger> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool isLoading = false;
  String loginErrorMessage = ''; // Variável para armazenar a mensagem de erro
  bool _obscurePassword = true; // controla se a senha está oculta

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkLoginStatus());
  }

  Future<void> _checkLoginStatus() async {
    final token = await TokenService.getToken();
    if (token != null && token.isNotEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PassengerHomeScreen()),
      );
    }
  }

  void _login() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _showDialog("Erro", "Por favor, preencha todos os campos.");
      return;
    }

    if (!_isValidEmail(email)) {
      _showDialog("Erro", "Por favor, insira um e‑mail válido.");
      return;
    }

    setState(() => isLoading = true);

    try {
      final result = await LoginService.loginUser(
        email: email,
        password: password,
      );

      if (result['success'] == true) {
        // ← 1) Salva tokens de forma segura (flutter_secure_storage dentro do TokenService)
        await TokenService.saveTokens(
          result['access'] as String,
          result['refresh'] as String,
        );

        // ← 2) Agenda o primeiro refresh em 5 minutos
        TokenService.scheduleInitialRefresh();
        // Só entra aqui se vier success=true e tokens válidos
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const PassengerHomeScreen()),
        );
      } else {
        // Mensagem de erro vinda do serviço
        _showDialog("Erro", result['message'] ?? "Erro ao fazer login.");
      }
    } catch (e) {
      final msg = e.toString();
      if (msg.contains("401")) {
        _showDialog("Erro",
            "Credenciais inválidas. Verifique seus dados e tente novamente.");
      } else if (msg.contains("Timeout")) {
        _showDialog(
            "Erro", "O servidor não respondeu. Tente novamente mais tarde.");
      } else {
        _showDialog("Erro", "Ocorreu um erro ao tentar fazer login.");
      }
    } finally {
      setState(() => isLoading = false);
    }
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email);
  }

  void _showDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text("Fechar"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Padding(
        padding: EdgeInsets.all(size.width * 0.05),
        child: ListView(
          children: [
            SizedBox(height: size.height * 0.05),
            Center(
              child: Image.asset(
                'assets/logo_si_azul.png',
                height: size.height * 0.2,
                width: size.width * 0.8,
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: size.height * 0.01),
            const Text('E-mail',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Digite seu e-mail',
              ),
            ),
            SizedBox(height: size.height * 0.04),
            const Text('Senha',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            TextField(
              controller: passwordController,
              obscureText:
                  _obscurePassword, // usa o estado para ocultar/mostrar
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: 'Digite sua senha',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword; // alterna o estado
                    });
                  },
                ),
              ),
            ),
            SizedBox(height: size.height * 0.05),
            GestureDetector(
              onTap: isLoading ? null : _login,
              child: Container(
                padding: EdgeInsets.symmetric(vertical: size.height * 0.015),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF00b0f0),
                      Color(0xFF0770B2),
                      Color(0xFF0a488c)
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Center(
                  child: isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Conectar',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),
            SizedBox(height: size.height * 0.012),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Ainda não tem uma conta?'),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const RegisterPassenger()),
                    );
                  },
                  child: const Text('Cadastre-se',
                      style: TextStyle(
                          color: Color(0xFF0052D4),
                          fontWeight: FontWeight.bold,
                          fontSize: 14)),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () {
                    // Navega para a tela de redefinição de senha
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const ForgotPasswordScreen()),
                    );
                  },
                  child: const Text(
                    'Esqueci minha senha',
                    style: TextStyle(
                      color: Color(0xFF0052D4),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
