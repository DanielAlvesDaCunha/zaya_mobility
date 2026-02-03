import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class FavoriteAddressService {
  // Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  static String _endpoint() =>
      '${UrlGlobal.baseUrl}/travels/passenger_favorite_address/';

  /* GET — obter todos */
  static Future<List<dynamic>?> getFavoriteAddresses() async {
    try {
      final response = await _dio.get(_endpoint());
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is Map && data['favorite_addresses'] is List) {
          return data['favorite_addresses'] as List;
        }
        if (data is List) return data;
      }
      return null;
    } on DioException catch (e) {
      debugPrint(
          'getFavoriteAddresses ERRO: ${e.response?.statusCode} → ${e.response?.data}');
      return null;
    }
  }

  /* POST — criar novo */
  static Future<Map<String, dynamic>?> createFavoriteAddress({
    required String address,
    required String name,
  }) async {
    try {
      final body = {"address": address, "name": name};
      final response = await _dio.post(_endpoint(), data: body);

      if (response.statusCode == 201 || response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      }
      return null;
    } on DioException catch (e) {
      debugPrint(
          'createFavoriteAddress ERRO: ${e.response?.statusCode} → ${e.response?.data}');
      return null;
    }
  }

  /* PUT — atualizar por id */
  static Future<bool> updateFavoriteAddress({
    required int id,
    required String address,
    required String name,
  }) async {
    try {
      final body = {"id": id, "address": address, "name": name};
      final response = await _dio.put(_endpoint(), data: body);
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint(
          'updateFavoriteAddress ERRO: ${e.response?.statusCode} → ${e.response?.data}');
      return false;
    }
  }

  /* DELETE — remover por id */
  static Future<bool> deleteFavoriteAddress({required int id}) async {
    try {
      final body = {"id": id};
      final response = await _dio.delete(_endpoint(), data: body);
      return response.statusCode == 204 || response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint(
          'deleteFavoriteAddress ERRO: ${e.response?.statusCode} → ${e.response?.data}');
      return false;
    }
  }
}
