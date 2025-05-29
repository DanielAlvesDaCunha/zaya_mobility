import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/enterScreen/data/service/TokenService.dart';
import 'package:syt/utils/base_url.dart';

class HistoryService {
  static const String baseUrl =
      '${UrlGlobal.baseUrl}/travels/passenger_travel_history/';
  static final Dio dio = Dio();

  /// Retorna o histórico de viagens do passageiro.
  /// Caso não seja possível obter o token ou haja algum erro,
  /// é retornado null ou disparada uma exceção, conforme sua necessidade.
  static Future<List<dynamic>?> getTravelHistory() async {
    try {
      // Obter ou renovar o token
      final token = await TokenService.getToken();
      if (token == null) {
        return null;
      }

      final response = await dio.get(
        baseUrl,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ),
      );
      debugPrint(
          '[HistoryService] StatusCode: ${response.statusCode} | Data: ${response.data}');
      if (response.statusCode == 200) {
        // Verifica se response.data é um Map com a chave "travels"
        final data = response.data; // dynamic
        // Retorna a lista de viagens
        return data["travels"] as List<dynamic>;
      } else {
        return null;
      }
    } catch (e) {
      print('Erro ao obter histórico de viagens: $e');
      return null;
    }
  }
}
