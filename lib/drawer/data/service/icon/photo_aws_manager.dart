import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:syt/drawer/data/service/account_service.dart';
import 'package:syt/universalServices/auth_interceptor.dart';
import 'package:syt/utils/base_url.dart';

/// Serviço centralizado para obter o avatar do usuário,
/// com cache local e suporte a URLs diretas da AWS ou endpoints de signed URL.
class UserPhotoService {
  // Instância do Dio com o interceptor para chamadas autenticadas.
  static final Dio _dio = _createDioInstance();

  static Dio _createDioInstance() {
    final dio = Dio();
    dio.interceptors.add(AuthInterceptor());
    return dio;
  }

  /// Retorna um ImageProvider (FileImage) ou null se não houver.
  static Future<ImageProvider?> getUserPhotoProvider([d]) async {
    try {
      final info = await AccountService.getUserInfo();
      final photoUrl = info?['driver_photo'] as String?;
      if (photoUrl == null || photoUrl.isEmpty) return null;

      // Substituído SharedPreferences por Hive
      final userBox = Hive.box('user_data');
      final cachedPath = userBox.get('user_photo_local_path') as String?;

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
      // Salva o caminho no Hive
      await userBox.put('user_photo_local_path', file.path);
      return FileImage(file);
    } catch (e) {
      debugPrint('UserPhotoService erro: $e');
      return null;
    }
  }

  static Future<ImageProvider?> getUserPhotoProviderByUrl(
      String? photoUrl) async {
    if (photoUrl == null || photoUrl.isEmpty) return null;
    try {
      return NetworkImage(photoUrl); // signed URL, simples!
    } catch (e) {
      debugPrint('Erro ao carregar foto: $e');
      return null;
    }
  }

  /// Baixa a foto do driver (path ou URL), grava em tempDir e retorna FileImage.
  static Future<ImageProvider?> fetchAndCacheDriverPhoto(String path) async {
    try {
      // 1) obtém a URL de download (já assinada ou AWS pública)
      final downloadUrl =
          (path.startsWith('http') && path.contains('amazonaws.com'))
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

  /// Chama o endpoint do backend para obter signed URL usando Dio.
  static Future<String> _fetchSignedUrl(String path) async {
    // A lógica de obter token e headers foi removida; o interceptor cuida disso.
    final endpoint = Uri.parse(UrlGlobal.baseUrl).resolve(path);
    try {
      final res = await _dio.get(endpoint.toString());
      if (res.statusCode == 200) {
        final data = res.data as Map<String, dynamic>;
        return (data['url'] ?? data['signed_url']) as String;
      } else {
        throw Exception('Falha ao obter signed URL: ${res.statusCode}');
      }
    } on DioException catch (e) {
      debugPrint('Erro Dio ao obter signed URL: ${e.message}');
      rethrow;
    }
  }

  /// Baixa a imagem e salva no cache local (usando http pois é uma URL pública/assinada).
  static Future<File> _downloadAndCache(String url, String keySource) async {
    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) {
      throw Exception('Falha ao baixar imagem: ${res.statusCode}');
    }
    final dir = await getTemporaryDirectory();
    final key = Uri.parse(keySource).queryParameters['file_key'] ??
        keySource.hashCode.toString();
    final file = File('${dir.path}/$key');
    await file.writeAsBytes(res.bodyBytes);
    return file;
  }
}
