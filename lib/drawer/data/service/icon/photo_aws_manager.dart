import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:syt/drawer/data/service/account_service.dart';
import 'package:syt/universalServices/token_service.dart';
import 'package:syt/utils/base_url.dart';

/// Serviço centralizado para obter o avatar do usuário,
/// com cache local e suporte a URLs diretas da AWS ou endpoints de signed URL.
class UserPhotoService {
  /// Retorna um ImageProvider (FileImage) ou null se não houver.
  static Future<ImageProvider?> getUserPhotoProvider([d]) async {
    try {
      final info = await AccountService.getUserInfo();
      final photoUrl = info?['driver_photo'] as String?;
      if (photoUrl == null || photoUrl.isEmpty) return null;

      final prefs = await SharedPreferences.getInstance();
      final cachedPath = prefs.getString('user_photo_local_path');
      if (cachedPath != null && await File(cachedPath).exists()) {
        return FileImage(File(cachedPath));
      }

      // Se já for URL direta da AWS, baixa diretamente
      String downloadUrl;
      if (photoUrl.startsWith('http') && photoUrl.contains('amazonaws.com')) {
        downloadUrl = photoUrl;
      } else {
        // Caso contrário, busca signed URL no backend
        downloadUrl = await _fetchSignedUrl(photoUrl);
      }

      final file = await _downloadAndCache(downloadUrl, photoUrl);
      await prefs.setString('user_photo_local_path', file.path);
      return FileImage(file);
    } catch (e) {
      print('UserPhotoService erro: $e');
      return null;
    }
  }

  static Future<ImageProvider?> getUserPhotoProviderByUrl(
      String? photoUrl) async {
    if (photoUrl == null || photoUrl.isEmpty) return null;
    try {
      return NetworkImage(photoUrl); // signed URL, simples!
    } catch (e) {
      print('Erro ao carregar foto: $e');
      return null;
    }
  }



  /// Baixa a foto do driver (path ou URL), grava em tempDir e retorna FileImage.
  static Future<ImageProvider?> fetchAndCacheDriverPhoto(String path) async {
    try {
      // 1) obtém a URL de download (já assinada ou AWS pública)
      final downloadUrl = (path.startsWith('http') && path.contains('amazonaws.com'))
          ? path
          : await _fetchSignedUrl(path);

      // 2) baixa e salva no cache local
      final file = await _downloadAndCache(downloadUrl, path);
      return FileImage(file);
    } catch (e) {
      debugPrint('Erro ao baixar/cachear driver photo: $e');
      return null;
    }
  }

  /// Chama o endpoint do backend para obter signed URL (quando não for AWS pública)
  static Future<String> _fetchSignedUrl(String path) async {
    final token = TokenService.getToken();
    if (token == null) {
      throw Exception('Token de acesso não encontrado');
    }
    final endpoint = Uri.parse(UrlGlobal.baseUrl).resolve(path);
    final res = await http.get(
      endpoint,
      headers: {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );
    if (res.statusCode != 200) {
      throw Exception('Falha ao obter signed URL: \${res.statusCode}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['url'] ?? data['signed_url']) as String;
  }

  /// Baixa a imagem e salva no cache local
  /// [keySource] é usado para gerar o nome do arquivo em cache
  static Future<File> _downloadAndCache(String url, String keySource) async {
    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) {
      throw Exception('Falha ao baixar imagem: \${res.statusCode}');
    }
    final dir = await getTemporaryDirectory();
    final key = Uri.parse(keySource).queryParameters['file_key']
          ?? keySource.hashCode.toString();
    final file = File('\${dir.path}/\$key');
    await file.writeAsBytes(res.bodyBytes);
    return file;
  }
}
