import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class AccountService {
  static const _secureStorage = FlutterSecureStorage();
  
  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  // Método para obter as informações do usuário
  static Future<Map<String, dynamic>?> getUserInfo() async {
    try {
      // A lógica de cache local permanece a mesma.
      final userName = await _secureStorage.read(key: 'user_name');
      final userEmail = await _secureStorage.read(key: 'user_email');
      final userGender = await _secureStorage.read(key: 'user_gender');
      final userPhoneNumber = await _secureStorage.read(key: 'user_phone_number');
      final userTaxIdentification = await _secureStorage.read(key: 'user_tax_identification');

      if (userName != null && userEmail != null) {
        return {
          'name': userName,
          'email': userEmail,
          'gender': userGender ?? '',
          'phone_number': userPhoneNumber ?? '',
          'tax_identification': userTaxIdentification ?? '',
        };
      }

      // 2. A chamada agora usa Dio. O interceptor cuidará do token.
      const url = '${UrlGlobal.baseUrl}/accounts/user_info/';
      final response = await _dio.get(url);

      if (response.statusCode == 200) {
        final data = response.data; // Dio já decodifica o JSON.
        final userName = data['name'];
        final userEmail = data['email'];
        final userGender = data['gender'];
        final userPhoneNumber = data['phone_number'];
        final userTaxIdentification = data['tax_identification'];

        await _secureStorage.write(key: 'user_name', value: userName);
        await _secureStorage.write(key: 'user_email', value: userEmail);
        await _secureStorage.write(key: 'user_gender', value: userGender ?? '');
        await _secureStorage.write(key: 'user_phone_number', value: userPhoneNumber ?? '');
        await _secureStorage.write(key: 'user_tax_identification', value: userTaxIdentification ?? '');

        debugPrint("Informações do usuário carregadas e salvas.");
        return data;
      } else {
        debugPrint("Erro ao obter informações do usuário: ${response.data}");
        return null;
      }
    } catch (e) {
      debugPrint("Erro ao fazer a requisição: $e");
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
    // 3. A lógica de obter token e adicionar headers foi removida.
    final userInfo = await getUserInfo();
    if (userInfo == null) {
      throw Exception("Erro ao obter informações do usuário");
    }

    final updatedEmail = email.isEmpty ? userInfo['email'] : email;
    final updatedName = name.isEmpty ? userInfo['name'] : name;
    final updatedGender = gender.isEmpty ? userInfo['gender'] : gender;
    final updatedPhoneNumber = phoneNumber.isEmpty ? userInfo['phone_number'] : phoneNumber;
    final updatedTaxIdentification = taxIdentification.isEmpty ? userInfo['tax_identification'] : taxIdentification;

    if (updatedEmail.isEmpty || updatedName.isEmpty || updatedGender.isEmpty || updatedPhoneNumber.isEmpty || updatedTaxIdentification.isEmpty) {
      throw Exception('Campos obrigatórios não podem estar vazios');
    }

    final body = {
      'email': updatedEmail,
      'name': updatedName,
      'gender': updatedGender,
      'phone_number': updatedPhoneNumber,
      'tax_identification': updatedTaxIdentification,
    };

    try {
      // 4. A chamada agora usa Dio.
      final response = await _dio.post(
        '${UrlGlobal.baseUrl}/accounts/user_update_info/',
        data: body,
      );

      if (response.statusCode == 200) {
        return response.data;
      } else {
        throw Exception('Erro ao atualizar a conta');
      }
    } on DioException catch (e) {
      debugPrint("Erro durante a requisição: ${e.response?.data ?? e.message}");
      rethrow;
    }
  }

  // Método para atualizar a senha do usuário
  static Future<Map<String, dynamic>> updatePassword({
    required String password,
  }) async {
    // 5. A lógica de obter token e adicionar headers foi removida.
    try {
      // 6. A chamada agora usa Dio.
      final response = await _dio.post(
        '${UrlGlobal.baseUrl}/accounts/user_update_info/',
        data: {'password': password},
      );

      if (response.statusCode == 200) {
        return response.data;
      } else {
        throw Exception('Erro ao atualizar a conta');
      }
    } on DioException catch (e) {
      debugPrint("Erro durante a requisição: ${e.response?.data ?? e.message}");
      rethrow;
    }
  }

  // Função para limpar os tokens e dados do usuário (inalterada)
  static Future<void> clearTokens() async {
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'refresh_token');
    await _secureStorage.delete(key: 'user_name');
    await _secureStorage.delete(key: 'user_email');
    await _secureStorage.delete(key: 'user_gender');
    await _secureStorage.delete(key: 'user_phone_number');
    await _secureStorage.delete(key: 'user_tax_identification');
    debugPrint("Tokens e dados do usuário removidos.");
  }
}
