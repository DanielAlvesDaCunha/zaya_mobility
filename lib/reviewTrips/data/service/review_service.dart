import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:syt/reviewTrips/data/models/review_model.dart';
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class ReviewService {
  static final String _url = '${UrlGlobal.baseUrl}/travels/review_travel/';

  /// Envia a avaliação de uma viagem (rating + comment [+ travel_id opcional])
  /// Retorna `true` se a API responder 200 ou 201. Tenta automaticamente
  /// renovar o token caso receba 401.
  static Future<bool> submitReview({
    required double rating,
    required String comment,
    int? travelId,
  }) async {
    try {
      var token = await TokenService.getToken();
      if (token == null) return false;

      final response = await http.post(
        Uri.parse(_url),
        headers: {
          'Content-Type':
              'application/json; charset=utf-8', // charset p/ acentos
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'rating': rating,
          'comment': comment,
          if (travelId != null) 'travel_id': travelId,
        }),
      );

      // ✅ sucesso se 200 ou 201
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }

      // 🔄 tente refresh se 401
      if (response.statusCode == 401) {
        token = await TokenService.getToken();
        if (token == null) return false;

        final retry = await http.post(
          Uri.parse(_url),
          headers: {
            'Content-Type': 'application/json; charset=utf-8',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'rating': rating,
            'comment': comment,
            if (travelId != null) 'travel_id': travelId,
          }),
        );
        return retry.statusCode == 200 || retry.statusCode == 201;
      }
    } catch (e, s) {
      debugPrint('submitReview ✖ $e\n$s');
    }
    return false;
  }

  static Future<ReviewTravel?> fetchLastReview() async {
    try {
      var token = await TokenService.getToken();
      if (token == null) {
        debugPrint('fetchLastReview: token nulo');
        return null;
      }

      // tentativa inicial
      final response = await _getWithAuth(token);
      if (response.statusCode == 200) {
        final Map<String, dynamic> json = jsonDecode(response.body);
        // se não veio rating, ainda não avaliou: retorna null e evita o cast
        if (json['rating'] == null) return null;
        return ReviewTravel.fromJson(json);
      }

      if (response.statusCode == 404) {
        return null;
      }

      if (response.statusCode == 401) {
        debugPrint('fetchLastReview: 401, tentando refresh');
        token = await TokenService.getToken();
        if (token != null) {
          final retry = await _getWithAuth(token);
          if (retry.statusCode == 200) {
            final Map<String, dynamic> json = jsonDecode(retry.body);
            if (json['rating'] == null) return null;
            return ReviewTravel.fromJson(json);
          }
          if (retry.statusCode == 404) return null;
        }
      }

      debugPrint('fetchLastReview: status não tratado ${response.statusCode}');
    } catch (e) {
      debugPrint('Erro em fetchLastReview: $e');
    }
    return null;
  }

  static Future<int?> fetchPendingTravelId() async {
    debugPrint('fetchPendingTravelId ▶ iniciando');
    try {
      final token = await TokenService.getToken();
      debugPrint('fetchPendingTravelId ▶ token: $token');
      if (token == null) {
        debugPrint('fetchPendingTravelId ✖ token nulo');
        return null;
      }

      final response = await http.get(
        Uri.parse(_url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      debugPrint('fetchPendingTravelId ◀ status: ${response.statusCode}');
      // usa bodyBytes pra acertar a codificação
      final bodyString = utf8.decode(response.bodyBytes);
      debugPrint('fetchPendingTravelId ◀ raw body: $bodyString');

      if (response.statusCode == 200) {
        final Map<String, dynamic> json = jsonDecode(bodyString);
        debugPrint('fetchPendingTravelId ▶ json: $json');

        // só verifica o travel_id, ignora message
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
    } catch (e) {
      debugPrint('fetchPendingTravelId ✖ erro: $e');
    }
    return null;
  }

  static Future<http.Response> _getWithAuth(String token) {
    return http.get(
      Uri.parse(_url),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
  }
}
