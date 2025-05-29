import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:syt/utils/base_url.dart';

class RegisterService {
  /// Faz o registro do usuário
  static Future<Map<String, dynamic>> registerUser({
    required String name,
    required String email,
    required String password,
    required String gender,
    required String user_type,
    required String phoneNumber,
    required String tax_identification,
  }) async {
    try {
      final data = {
        'email': email,
        'name': name,
        'password': password,
        'gender': gender,
        'user_type': user_type,
        'tax_identification': tax_identification,
        'phone_number': phoneNumber,
      };

      final response = await http.post(
        Uri.parse('${UrlGlobal.baseUrl}/accounts/register/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(data),
      );

      print("Resposta da API: ${response.statusCode} - ${response.body}");

      if (response.statusCode == 201) {
        await saveUserInfo(name: name);
        return {'success': true, 'message': 'Usuário registrado com sucesso.'};
      } else if (response.statusCode == 400) {
        final errorBody = jsonDecode(response.body);
        final errors = errorBody as Map<String, dynamic>;

        // Tratamento personalizado para tax_identification
        if (errors.containsKey('tax_identification')) {
          String errorMessage;

          if (tax_identification.length == 11) {
            errorMessage =
                "O CPF informado é inválido. Verifique e tente novamente.";
          } else if (tax_identification.length == 9) {
            errorMessage =
                "O NIF informado é inválido. Verifique e tente novamente.";
          } else {
            errorMessage = "Coloque um CPF ou NIF válido.";
          }

          return {
            'success': false,
            'tax_identification': [errorMessage],
          };
        }

        // Tratamento para nome
        if (errors.containsKey('name')) {
          String errorMessage = errors['name'][0];
          if (errorMessage.contains("This field may not be blank")) {
            errorMessage = "O campo Nome Completo não pode estar vazio.";
          }
          return {
            'success': false,
            'name': [errorMessage],
          };
        }

        // Tratamento para senha
        if (errors.containsKey('password')) {
          String errorMessage = errors['password'][0];
          if (errorMessage.contains("This field may not be blank")) {
            errorMessage = "O campo de senha não pode estar vazio.";
          } else if (errorMessage.contains("Ensure this field has at least")) {
            errorMessage = "A senha deve ter pelo menos 8 caracteres.";
          }
          return {
            'success': false,
            'password': [errorMessage],
          };
        }

        // Tratamento para email
        if (errors.containsKey('email')) {
          String errorMessage = errors['email'][0];
          if (errorMessage.contains("This field may not be blank")) {
            errorMessage = "O campo de e-mail não pode estar vazio.";
          } else if (errorMessage.contains("Enter a valid email address")) {
            errorMessage = "Digite um endereço de e-mail válido.";
          } else if (errorMessage
              .contains("user with this email already exists")) {
            errorMessage = "Já existe um usuário registrado com este e-mail.";
          }
          return {
            'success': false,
            'email': [errorMessage],
          };
        }

        // Tratamento para telefone (incluindo erro de telefone já registrado)
        if (errors.containsKey('phone_number')) {
          String errorMessage = errors['phone_number'][0];

          if (errorMessage.contains("Ensure this field has")) {
            errorMessage = "O número de telefone deve ter o tamanho correto.";
          } else if (errorMessage.toLowerCase().contains("already exists")) {
            errorMessage =
                "Já existe um usuário registrado com este número de telefone.";
          } else {
            errorMessage = "Número de telefone inválido.";
          }

          return {
            'success': false,
            'phone_number': [errorMessage],
          };
        }

        // Erro genérico
        return {
          'success': false,
          'message': errors['detail'] ?? 'Erro desconhecido no registro.',
        };
      } else {
        return {'success': false, 'message': 'Erro desconhecido no registro.'};
      }
    } catch (e) {
      return {'success': false, 'message': 'Erro de conexão: $e'};
    }
  }

  /// Função para salvar as informações do usuário
  static Future<void> saveUserInfo({required String name}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name);
  }
}
