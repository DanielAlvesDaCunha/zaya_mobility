import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:syt/utils/base_url.dart';

class PasswordResetService {
  /// Envia uma requisição para solicitar a redefinição de senha.
  /// 
  /// A função envia um POST para a URL de redefinição de senha, passando o email
  /// em formato JSON. Se a requisição for bem-sucedida (código 200 ou 201),
  /// retorna um Map com success=true e uma mensagem de sucesso.
  /// Caso contrário, retorna success=false com a mensagem de erro.
  static Future<Map<String, dynamic>> resetPassword({
    required String email,
  }) async {
    try {
      final url = Uri.parse('${UrlGlobal.baseUrl}/accounts/password_reset/');
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {
          'success': true,
          'message': 'E-mail de redefinição enviado com sucesso.'
        };
      } else {
        // Exibe o corpo da resposta para facilitar o debug
        print('Erro ao enviar e-mail: ${response.statusCode} - ${response.body}');
        return {
          'success': false,
          'message': 'Falha ao enviar o e-mail: ${response.body}'
        };
      }
    } catch (e) {
      print('Exceção ao enviar e-mail de redefinição: $e');
      return {
        'success': false,
        'message': 'Erro de conexão: $e'
      };
    }
  }
}
