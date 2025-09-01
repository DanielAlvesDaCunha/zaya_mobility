import 'package:flutter/material.dart';
import 'package:syt/destinationList/data/service/favorite_service.dart';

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
      await fetchFavoriteAddresses(); // Atualiza a lista após adicionar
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
    if (ok) await fetchFavoriteAddresses(); // Atualiza a lista após editar
    return ok;
  }

  Future<bool> deleteAddress(int id) async {
    final ok = await FavoriteAddressService.deleteFavoriteAddress(id: id);
    if (ok) {
      // Remove localmente para uma UI mais rápida antes de refazer o fetch
      _addresses.removeWhere((a) => a['id'] == id);
      notifyListeners();
    }
    return ok;
  }

  /* ─────────── helpers locais (opcional) ─────────── */
  void clearAddresses() {
    _addresses.clear();
    notifyListeners();
  }
}
