import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:syt/destinationList/data/service/favorite_location.dart';
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

class FavoriteAddressProvider extends ChangeNotifier {
  /* ─────────── estado ─────────── */
  List<Map<String, dynamic>> _addresses = [];
  List<Map<String, dynamic>> get addresses => List.unmodifiable(_addresses);

  /* ─────────── sync ─────────── */
  Future<void> fetchFavoriteAddresses() async {
    final raw = await FavoriteAddressService.getFavoriteAddresses();
    _addresses = (raw ?? [])
        .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    notifyListeners();
  }

  /* ─────────── CRUD ─────────── */
  Future<bool> addAddress({
    required String address,
    required String name,
  }) async {
    final resp = await FavoriteAddressService.createFavoriteAddress(
      address: address,
      name: name,
    );
    if (resp != null) {
      await fetchFavoriteAddresses();
      return true;
    }
    return false;
  }

  Future<bool> updateAddress({
    required int id,
    required String address,
    required String name,
  }) async {
    final ok = await FavoriteAddressService.updateFavoriteAddress(
      id: id,
      address: address,
      name: name,
    );
    if (ok) await fetchFavoriteAddresses();
    return ok;
  }

  Future<bool> deleteAddress(int id) async {
    final ok = await FavoriteAddressService.deleteFavoriteAddress(id: id);
    if (ok) {
      _addresses.removeWhere((a) => a['id'] == id);
      notifyListeners();
    }
    return ok;
  }
  static Future<bool> updateFavoriteAddress({
  required int id,
  required String address,
  required String name,
}) async {
  final token = await TokenService.getToken();
  if (token == null) return false;

  final url = Uri.parse('${UrlGlobal.baseUrl}/travels/passenger_favorite_address/');
  final body = jsonEncode({"id": id, "address": address, "name": name});

  final resp = await http.put(
    url,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    },
    body: body,
  );

  return resp.statusCode == 200;
}

/* DELETE — remover por id */
static Future<bool> deleteFavoriteAddress({required int id}) async {
  final token = await TokenService.getToken();
  if (token == null) return false;

  final url = Uri.parse('${UrlGlobal.baseUrl}/travels/passenger_favorite_address/');
  final body = jsonEncode({"id": id});

  final resp = await http.delete(
    url,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    },
    body: body,          // backend espera o id no payload
  );

  return resp.statusCode == 204 || resp.statusCode == 200;
}

  /* ─────────── helpers locais (opcional) ─────────── */
  void clearAddresses() {
    _addresses.clear();
    notifyListeners();
  }
}
