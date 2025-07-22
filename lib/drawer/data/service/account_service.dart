import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // Usando Flutter Secure Storage
import 'package:http/http.dart' as http;
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class AccountService {
  static const _secureStorage =
      FlutterSecureStorage(); // Instância do Flutter Secure Storage

  // Método para obter as informações do usuário
  static Future<Map<String, dynamic>?> getUserInfo() async {
    try {
      // Primeiro, tenta carregar os dados do Secure Storage
      final userName = await _secureStorage.read(key: 'user_name');
      final userEmail = await _secureStorage.read(key: 'user_email');
      final userGender = await _secureStorage.read(key: 'user_gender');
      final userPhoneNumber =
          await _secureStorage.read(key: 'user_phone_number');
      final userTaxIdentification =
          await _secureStorage.read(key: 'user_tax_identification');

      if (userName != null && userEmail != null) {
        // Se já estiver salvo no storage, retorna os dados diretamente
        return {
          'name': userName,
          'email': userEmail,
          'gender': userGender ?? '',
          'phone_number': userPhoneNumber ?? '',
          'tax_identification': userTaxIdentification ?? '',
        };
      }

      // Caso não encontre os dados no storage, faz uma requisição HTTP
      final token =
          await TokenService.getToken(); // Obtendo o token do TokenService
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

        // Salva os dados no Secure Storage para futuras requisições
        await _secureStorage.write(key: 'user_name', value: userName);
        await _secureStorage.write(key: 'user_email', value: userEmail);
        await _secureStorage.write(key: 'user_gender', value: userGender ?? '');
        await _secureStorage.write(
            key: 'user_phone_number', value: userPhoneNumber ?? '');
        await _secureStorage.write(
            key: 'user_tax_identification', value: userTaxIdentification ?? '');

        print("Informações do usuário carregadas e salvas.");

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
    final token =
        await TokenService.getToken(); // Obtendo o token do TokenService
    if (token == null || token.isEmpty) {
      debugPrint("Erro: Token de acesso não encontrado.");
      throw Exception('Token de acesso não encontrado');
    }

    // Buscando as informações atuais do usuário
    final userInfo = await getUserInfo();
    if (userInfo == null) {
      throw Exception("Erro ao obter informações do usuário");
    }

    final updatedEmail = email.isEmpty ? userInfo['email'] : email;
    final updatedName = name.isEmpty ? userInfo['name'] : name;
    final updatedGender = gender.isEmpty ? userInfo['gender'] : gender;
    final updatedPhoneNumber =
        phoneNumber.isEmpty ? userInfo['phone_number'] : phoneNumber;
    final updatedTaxIdentification = taxIdentification.isEmpty
        ? userInfo['tax_identification']
        : taxIdentification;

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

  // Método para atualizar a senha do usuário
  static Future<Map<String, dynamic>> updatePassword({
    required String password,
  }) async {
    final token =
        await TokenService.getToken(); // Obtendo o token do TokenService
    if (token == null || token.isEmpty) {
      debugPrint("Erro: Token de acesso não encontrado.");
      throw Exception('Token de acesso não encontrado');
    }

    // Buscando as informações atuais do usuário
    final userInfo = await getUserInfo();
    if (userInfo == null) {
      throw Exception("Erro ao obter informações do usuário");
    }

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

  // Função para limpar os tokens e dados do usuário
  static Future<void> clearTokens() async {
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'refresh_token');
    await _secureStorage.delete(key: 'user_name');
    await _secureStorage.delete(key: 'user_email');
    await _secureStorage.delete(key: 'user_gender');
    await _secureStorage.delete(key: 'user_phone_number');
    await _secureStorage.delete(key: 'user_tax_identification');
    print("Tokens e dados do usuário removidos.");
  }
}
