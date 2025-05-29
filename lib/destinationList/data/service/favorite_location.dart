import 'dart:convert' as convert;                            // ★ use alias
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/enterScreen/data/service/TokenService.dart';
import 'package:syt/utils/base_url.dart';

class FavoriteAddressService {
  /* ───────── helpers ───────── */
  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token') ?? await TokenService.getToken();
  }

  static Future<void> clearTokens() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
  }

  static Uri _endpoint() =>
      Uri.parse('${UrlGlobal.baseUrl}/travels/passenger_favorite_address/');

  /* ───────── POST ───────── */
  static Future<Map<String, dynamic>?> createFavoriteAddress({
    required String address,
    required String name,
  }) async {
    final token = await _getToken();
    if (token == null) return null;

    final body = convert.jsonEncode({"address": address, "name": name});
    final resp = await http.post(
      _endpoint(),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: body,
    );

    if (resp.statusCode == 201 || resp.statusCode == 200) {
      return convert.jsonDecode(
        convert.utf8.decode(resp.bodyBytes),                  // ★ aqui
      ) as Map<String, dynamic>;
    }
    debugPrint('createFavoriteAddress ERRO: ${resp.statusCode} → ${resp.body}');
    return null;
  }

  /* ───────── PUT ───────── */
  static Future<bool> updateFavoriteAddress({
    required int id,
    required String address,
    required String name,
  }) async {
    final token = await _getToken();
    if (token == null) return false;

    final body = convert.jsonEncode({"id": id, "address": address, "name": name});
    final resp = await http.put(
      _endpoint(),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: body,
    );

    return resp.statusCode == 200;
  }

  /* ───────── DELETE ───────── */
  static Future<bool> deleteFavoriteAddress({required int id}) async {
    final token = await _getToken();
    if (token == null) return false;

    final resp = await http.delete(
      _endpoint(),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: convert.jsonEncode({"id": id}),
    );

    return resp.statusCode == 204 || resp.statusCode == 200;
  }

  /* ───────── GET ───────── */
  static Future<List<dynamic>?> getFavoriteAddresses() async {
    final token = await _getToken();
    if (token == null) return null;

    final resp = await http.get(
      _endpoint(),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (resp.statusCode == 200) {
      final data = convert.jsonDecode(
        convert.utf8.decode(resp.bodyBytes),                  // ★ aqui
      );

      if (data is Map && data['favorite_addresses'] is List) {
        return data['favorite_addresses'] as List;
      }
      if (data is List) return data;
    }
    debugPrint('getFavoriteAddresses ERRO: ${resp.statusCode} → ${resp.body}');
    return null;
  }
}
