// services/AccountService.dart

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/utils/base_url.dart';

class AccountService {

  // Método para obter as informações do usuário
  static Future<Map<String, dynamic>?> getUserInfo() async {
    try {
      final token = await getAccessToken();
      if (token == null) {
        print("Token de acesso não encontrado.");
        return null;
      }

      final url = Uri.parse('${UrlGlobal.baseUrl}/accounts/user_info/');
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final userName = data['name'];
        final userEmail = data['email'];
        final userGender = data['gender'];
        final userPhoneNumber = data['phone_number'];
        final userTaxIdentification = data['tax_identification'];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_name', userName);
        await prefs.setString('user_email', userEmail);
        await prefs.setString('user_gender', userGender ?? '');
        await prefs.setString('user_phone_number', userPhoneNumber ?? '');
        await prefs.setString(
            'user_tax_identification', userTaxIdentification ?? '');

        print(
            "Informações do usuário carregadas: $userName, $userEmail, $userGender, $userPhoneNumber, $userTaxIdentification");
        return {
          'name': userName,
          'email': userEmail,
          'gender': userGender,
          'phone_number': userPhoneNumber,
          'tax_identification': userTaxIdentification
        };
      } else {
        print("Erro ao obter informações do usuário: ${response.body}");
        return null;
      }
    } catch (e) {
      print("Erro ao fazer a requisição: $e");
      return null;
    }
  }

// Método para atualizar os dados do usuário
  static Future<Map<String, dynamic>> updateAccount({
    required String email,
    required String name,
    required String gender,
    required String phoneNumber,
    required String taxIdentification,
  }) async {
    // Obtendo o token do SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token') ?? "";
    debugPrint("Token de acesso obtido: $token");

    if (token.isEmpty) {
      debugPrint("Erro: Token de acesso não encontrado.");
      throw Exception('Token de acesso não encontrado');
    }

    // Buscando as informações atuais do usuário
    final userInfo = await getUserInfo();
    if (userInfo == null) {
      throw Exception("Erro ao obter informações do usuário");
    }

    // Preenchendo os campos obrigatórios com os valores atuais do usuário
    final updatedEmail = email.isEmpty ? userInfo['email'] : email;
    final updatedName = name.isEmpty ? userInfo['name'] : name;
    final updatedGender = gender.isEmpty ? userInfo['gender'] : gender;
    final updatedPhoneNumber =
        phoneNumber.isEmpty ? userInfo['phone_number'] : phoneNumber;
    final updatedTaxIdentification = taxIdentification.isEmpty
        ? userInfo['tax_identification']
        : taxIdentification;

    // Verificando se os campos obrigatórios não estão vazios
    if (updatedEmail.isEmpty ||
        updatedName.isEmpty ||
        updatedGender.isEmpty ||
        updatedPhoneNumber.isEmpty ||
        updatedTaxIdentification.isEmpty) {
      debugPrint("Erro: Um ou mais campos obrigatórios estão vazios.");
      throw Exception('Campos obrigatórios não podem estar vazios');
    }

    debugPrint("Enviando dados para atualização:");
    debugPrint("Email: $updatedEmail");
    debugPrint("Nome: $updatedName");
    debugPrint("Gênero: $updatedGender");
    debugPrint("Telefone: $updatedPhoneNumber");
    debugPrint("CPF: $updatedTaxIdentification");

    try {
      final response = await http.post(
        Uri.parse('${UrlGlobal.baseUrl}/accounts/user_update_info/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'email': updatedEmail,
          'name': updatedName,
          'gender': updatedGender,
          'phone_number': updatedPhoneNumber,
          'tax_identification': updatedTaxIdentification,
        }),
      );

      debugPrint("Status da requisição: ${response.statusCode}");
      debugPrint("Resposta da API: ${response.body}");

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        debugPrint("Erro ao atualizar a conta, status: ${response.statusCode}");
        debugPrint("Resposta do erro: ${response.body}");
        throw Exception('Erro ao atualizar a conta');
      }
    } catch (e) {
      debugPrint("Erro durante a requisição: $e");
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> updatePassword({
    required String password,
  }) async {
    // Obtendo o token do SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token') ?? "";
    debugPrint("Token de acesso obtido: $token");

    if (token.isEmpty) {
      debugPrint("Erro: Token de acesso não encontrado.");
      throw Exception('Token de acesso não encontrado');
    }

    // Buscando as informações atuais do usuário
    final userInfo = await getUserInfo();
    if (userInfo == null) {
      throw Exception("Erro ao obter informações do usuário");
    }

    // Preenchendo os campos obrigatórios com os valores atuais do usuário

    try {
      final response = await http.post(
        Uri.parse('${UrlGlobal.baseUrl}/accounts/user_update_info/'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'password': password, // Incluindo a senha na requisição
        }),
      );

      debugPrint("Status da requisição: ${response.statusCode}");
      debugPrint("Resposta da API: ${response.body}");

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        debugPrint("Erro ao atualizar a conta, status: ${response.statusCode}");
        debugPrint("Resposta do erro: ${response.body}");
        throw Exception('Erro ao atualizar a conta');
      }
    } catch (e) {
      debugPrint("Erro durante a requisição: $e");
      rethrow;
    }
  }

  Future<void> _saveUserInfo(String name, String email, String phone,
      String cpf, String gender) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name);
    await prefs.setString('user_email', email);
    await prefs.setString('user_phone', phone);
    await prefs.setString('user_cpf', cpf);
    await prefs.setString('user_gender', gender);
  }

  static Future<String?> getAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  static Future<String?> getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('refresh_token');
  }

  static Future<String?> refreshAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');

    if (refreshToken == null) {
      print("Erro: Refresh token não encontrado.");
      await clearTokens();
      return null;
    }

    try {
      final url = Uri.parse('${UrlGlobal.baseUrl}/accounts/token/refresh/');
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh': refreshToken}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final newAccessToken = data['access'];
        await prefs.setString('access_token', newAccessToken);
        print("Token de acesso atualizado com sucesso: $newAccessToken");
        return newAccessToken;
      } else {
        print("Erro ao atualizar token: ${response.body}");
        await clearTokens();
        return null;
      }
    } catch (e) {
      print("Erro ao fazer refresh do token: $e");
      return null;
    }
  }

  static Future<void> clearTokens() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    await prefs.remove('user_name');
    print("Tokens e nome do usuário removidos.");
  }

  /// Saves access and refresh tokens
  static Future<void> saveTokens(
      String accessToken, String refreshToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', accessToken);
    await prefs.setString('refresh_token', refreshToken);
    print("Tokens salvos com sucesso.");
  }
}
