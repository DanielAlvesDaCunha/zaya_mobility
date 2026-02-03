import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:syt/reviewTrips/data/models/review_model.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class ReviewService {
  static final String _url = '${UrlGlobal.baseUrl}/travels/review_travel/';

  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  /// Envia a avaliação de uma viagem.
  /// Retorna `true` se a API responder 200 ou 201.
  static Future<bool> submitReview({
    required double rating,
    required String comment,
    int? travelId,
  }) async {
    try {
      // 2. A lógica de obter token e retentativa foi removida.
      final payload = {
        'rating': rating,
        'comment': comment,
        if (travelId != null) 'travel_id': travelId,
      };

      // 3. A chamada agora usa Dio.
      final response = await _dio.post(_url, data: payload);

      // Sucesso se 200 ou 201. O interceptor já tratou do 401.
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e, s) {
      // 4. Tratamento de erro específico para Dio.
      debugPrint('submitReview ✖️ ${e.response?.data}\n$s');
      return false;
    }
  }

  /// Busca a última viagem pendente de avaliação.
  static Future<ReviewTravel?> fetchLastReview() async {
    try {
      // A chamada agora é uma única linha, sem token ou retry manual.
      final response = await _dio.get(_url);

      if (response.statusCode == 200) {
        final Map<String, dynamic> json = response.data;
        // Se não veio rating, ainda não avaliou: retorna null.
        if (json['rating'] == null) return null;
        return ReviewTravel.fromJson(json);
      }
    } on DioException catch (e) {
      // Se a API retornar 404 (nenhuma viagem pendente), Dio trata como erro.
      if (e.response?.statusCode == 404) {
        return null;
      }
      debugPrint('Erro em fetchLastReview: ${e.response?.data}');
    }
    return null;
  }

  /// Busca o ID da viagem pendente de avaliação.
  static Future<int?> fetchPendingTravelId() async {
    debugPrint('fetchPendingTravelId ▶ iniciando');
    try {
      // Lógica simplificada para usar Dio.
      final response = await _dio.get(_url);

      debugPrint('fetchPendingTravelId ◀ status: ${response.statusCode}');
      debugPrint('fetchPendingTravelId ◀ raw body: ${response.data}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> json = response.data;
        debugPrint('fetchPendingTravelId ▶ json: $json');

        if (json['travel_id'] != null) {
          final id = (json['travel_id'] as num).toInt();
          debugPrint('fetchPendingTravelId ✔ pending travel_id: $id');
          return id;
        } else {
          debugPrint('fetchPendingTravelId ✔ sem travel_id');
        }
      } else {
        debugPrint('fetchPendingTravelId ✖ status inesperado');
      }
    } on DioException catch (e) {
      debugPrint('fetchPendingTravelId ✖ erro: ${e.response?.data}');
    }
    return null;
  }
}
