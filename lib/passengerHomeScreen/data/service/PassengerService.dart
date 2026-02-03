import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

class PassengerService {
  // 1. Instância do Dio com o interceptor de autenticação.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }
  
  // O método _getAccessToken() foi removido.

  /// Solicita uma viagem. A lógica de refresh de token é gerida pelo AuthInterceptor.
  static Future<Map<String, dynamic>> requestTravel({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
    String? vehicleCategory,
  }) async {
    const url = '${UrlGlobal.baseUrl}/travels/distance/';
    final Map<String, dynamic> payload = {
      'initial_latitude': initialLatitude,
      'initial_longitude': initialLongitude,
      'final_latitude': finalLatitude,
      'final_longitude': finalLongitude,
      'max_distance': maxDistance,
    };
    if (vehicleCategory != null && vehicleCategory.isNotEmpty) {
      payload['vehicle_category'] = vehicleCategory;
    }

    debugPrint('requestTravel - Payload: $payload');
    try {
      // 2. A lógica de obter token e adicionar headers foi removida.
      // 3. A chamada agora usa Dio.
      final response = await _dio.post(url, data: payload);

      debugPrint('requestTravel - Status Code: ${response.statusCode}');
      debugPrint('requestTravel - Body: ${response.data}');

      // Dio já retorna um mapa decodificado se o content-type for json
      return response.data;
      
    } on DioException catch (e) {
      // 4. Tratamento de erro específico para Dio.
      debugPrint('requestTravel ERRO: ${e.response?.statusCode} -> ${e.response?.data}');
      // Retorna o corpo do erro da API se disponível, para a UI poder tratar
      if (e.response?.data is Map<String, dynamic>) {
        return e.response!.data;
      }
      return {'error': e.message ?? 'Erro desconhecido'};
    }
  }

  static Future<Map<String, dynamic>> requestTravelComfort({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
  }) async {
    return await requestTravel(
      initialLatitude: initialLatitude,
      initialLongitude: initialLongitude,
      finalLatitude: finalLatitude,
      finalLongitude: finalLongitude,
      maxDistance: maxDistance,
      vehicleCategory: 'SytComf',
    );
  }

  /// Verifica se o passageiro já está em uma corrida ativa
  static Future<Map<String, dynamic>> getCurrentTrip() async {
    const url = '${UrlGlobal.baseUrl}/travels/distance/';
    try {
      final response = await _dio.get(url);
      return response.data;
    } on DioException catch (e) {
      debugPrint('getCurrentTrip ERRO: ${e.response?.statusCode} -> ${e.response?.data}');
      return {'error': e.message ?? 'Erro desconhecido'};
    }
  }

  /// Confirmar corrida com motorista selecionado
  static Future<Map<String, dynamic>> acceptTrip({
    required int chosenDriverId,
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
    required String vehicleCategory,
  }) async {
    const url = '${UrlGlobal.baseUrl}/travels/distance/';

    final payload = {
      "chosen_driver_id": chosenDriverId,
      "max_distance": maxDistance,
      "initial_longitude": initialLongitude,
      "initial_latitude": initialLatitude,
      "final_longitude": finalLongitude,
      "final_latitude": finalLatitude,
      'vehicle_category': vehicleCategory,
    };

    try {
      final response = await _dio.post(url, data: payload);
      return response.data;
    } on DioException catch (e) {
      debugPrint('acceptTrip ERRO: ${e.response?.statusCode} -> ${e.response?.data}');
      if (e.response?.data is Map<String, dynamic>) {
        return e.response!.data;
      }
      return {"error": e.message ?? 'Erro desconhecido'};
    }
  }

  static Future<Map<String, dynamic>> updatePassengerLocation({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
  }) async {
    const url = '${UrlGlobal.baseUrl}/travels/distance/';

    final payload = {
      "max_distance": maxDistance,
      "initial_latitude": initialLatitude,
      "initial_longitude": initialLongitude,
      "final_latitude": finalLatitude,
      "final_longitude": finalLongitude,
    };

    try {
      final response = await _dio.post(url, data: payload);
      return response.data;
    } on DioException catch (e) {
      debugPrint('updatePassengerLocation ERRO: ${e.response?.statusCode} -> ${e.response?.data}');
      return {"error": e.message ?? 'Erro desconhecido'};
    }
  }

  static Future<Map<String, dynamic>> cancelSolicitation({
    required double initialLatitude,
    required double initialLongitude,
    required double finalLatitude,
    required double finalLongitude,
    required int maxDistance,
    required bool travelIsCancelled,
    String? vehicleCategory,
  }) async {
    const url = '${UrlGlobal.baseUrl}/travels/distance/';

    final payload = <String, dynamic>{
      "max_distance": maxDistance,
      "initial_latitude": initialLatitude,
      "initial_longitude": initialLongitude,
      "final_latitude": finalLatitude,
      "final_longitude": finalLongitude,
      "travel_is_cancelled": travelIsCancelled,
      if (vehicleCategory != null) "vehicle_category": vehicleCategory,
    };

    try {
      final response = await _dio.post(url, data: payload);
      return response.data;
    } on DioException catch (e) {
      debugPrint('cancelSolicitation ERRO: ${e.response?.statusCode} -> ${e.response?.data}');
      return {"error": e.message ?? 'Erro desconhecido'};
    }
  }

  /// Busca os endereços favoritos do passageiro
  static Future<List<Map<String, dynamic>>>
      getPassengerFavoriteAddresses() async {
    const url = '${UrlGlobal.baseUrl}/travels/passenger_favorite_address/';

    try {
      // Corrigido para usar GET, que é o padrão para buscar listas.
      final response = await _dio.get(url);

      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return List<Map<String, dynamic>>.from(data);
        } else if (data is Map<String, dynamic> &&
            data.containsKey('addresses')) {
          return List<Map<String, dynamic>>.from(data['addresses']);
        } else {
          return [];
        }
      } else {
        return [];
      }
    } on DioException catch (e) {
       debugPrint('getPassengerFavoriteAddresses ERRO: ${e.response?.statusCode} -> ${e.response?.data}');
      return [];
    }
  }

  /// Verifica se o passageiro está atualmente em uma viagem ativa
  static Future<Map<String, dynamic>> checkIfPassengerIsOnTravel() async {
    const url = '${UrlGlobal.baseUrl}/travels/passenger_is_on_travel/';
    try {
      debugPrint('checkIfPassengerIsOnTravel - Requesting: $url');
      final response = await _dio.get(url);

      debugPrint('checkIfPassengerIsOnTravel - Status Code: ${response.statusCode}');
      debugPrint('checkIfPassengerIsOnTravel - Body: ${response.data}');
      
      return response.data;
    } on DioException catch (e) {
      debugPrint('checkIfPassengerIsOnTravel - Error: ${e.response?.statusCode} -> ${e.response?.data}');
      if (e.response?.data is Map<String, dynamic>) {
        return e.response!.data;
      }
      return {'error': e.message ?? 'Erro desconhecido'};
    }
  }
}

