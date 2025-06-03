import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syt/main.dart'; // Para navigatorKey
import 'package:syt/utils/base_url.dart'; // Para UrlGlobal

class TokenService {
  static final Dio dio = Dio();

  /// Obtém o access token salvo no SharedPreferences e verifica sua validade.
  /// Se expirado ou perto de expirar, tenta renová-lo.
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    String? accessToken = prefs.getString('access_token');
    
    debugPrint('[TokenService] getToken: access token (armazenado inicialmente): $accessToken');

    if (accessToken == null || await isTokenExpired(accessToken)) {
      debugPrint('[TokenService] getToken: Token nulo ou expirado/perto de expirar. Tentando renovar...');
      accessToken = await refreshAccessToken();
      if (accessToken == null) {
        debugPrint('[TokenService] getToken: Falha ao renovar o token. Nenhum token válido disponível.');
        // Considerar redirecionar para login aqui se a renovação falhar criticamente
        // redirectToLogin(); // Descomente se apropriado
      } else {
        debugPrint('[TokenService] getToken: Token renovado com sucesso.');
      }
    } else {
        debugPrint('[TokenService] getToken: Token armazenado é válido e não está perto de expirar.');
    }
    return accessToken;
  }

  /// Redireciona para a tela de login.
  static void redirectToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('[TokenService] Redirecionando para a tela de login...');
      navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (Route<dynamic> route) => false);
    });
  }

  /// Decodifica o payload de um token JWT.
  /// Retorna null se o token for inválido ou não puder ser decodificado.
  static Map<String, dynamic>? _decodePayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) {
        debugPrint('[TokenService] _decodePayload: Token JWT inválido (não tem 3 partes).');
        return null;
      }

      final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      return payload as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[TokenService] _decodePayload: Erro ao decodificar payload do token: $e');
      return null;
    }
  }

  /// Verifica se o token está expirado ou perto de expirar (critério de 2 minutos).
  static Future<bool> isTokenExpired(String token) async {
    final payload = _decodePayload(token);
    if (payload == null || payload['exp'] == null) {
      debugPrint('[TokenService] isTokenExpired: Payload do token inválido ou sem "exp" claim.');
      return true; // Considera expirado se não puder verificar
    }

    try {
      final expiry = DateTime.fromMillisecondsSinceEpoch((payload['exp'] as int) * 1000);
      // Atualiza se faltar menos de 2 min para expirar
      final bool isNearExpiry = DateTime.now().isAfter(expiry.subtract(const Duration(minutes: 2)));
      
      if (isNearExpiry) {
        if (DateTime.now().isAfter(expiry)) {
            debugPrint('[TokenService] isTokenExpired: Token JÁ EXPIRADO em $expiry.');
        } else {
            debugPrint('[TokenService] isTokenExpired: Token PERTO DE EXPIRAR (expira em $expiry, dentro de 2 min).');
        }
      } else {
         debugPrint('[TokenService] isTokenExpired: Token ainda válido (expira em $expiry).');
      }
      return isNearExpiry;
    } catch (e) {
      debugPrint('[TokenService] isTokenExpired: Erro ao processar "exp" claim: $e');
      return true; // Falha no processamento → considera expirado
    }
  }

  /// Atualiza o access token usando o refresh token.
  static Future<String?> refreshAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');

    if (refreshToken == null) {
      debugPrint('[TokenService] refreshAccessToken: Refresh token inexistente. Não é possível renovar.');
      // Se não há refresh token, o usuário precisa logar novamente.
      // Não chame redirectToLogin() diretamente aqui para evitar loops se refreshAccessToken
      // for chamado em um contexto onde o redirecionamento não é desejado.
      // O chamador de getToken() ou authorizedRequest() deve lidar com o token nulo.
      return null;
    }

    debugPrint('[TokenService] refreshAccessToken: Tentando renovar token com refresh token: $refreshToken');
    try {
      final response = await dio.post(
        '${UrlGlobal.baseUrl}/accounts/token/refresh/', // Certifique-se que UrlGlobal.baseUrl está correto
        data: {'refresh': refreshToken},
        options: Options(headers: {"Content-Type": "application/json"}),
      );

      if (response.statusCode == 200) {
        final data = response.data;
        final newAccessToken = data['access'] as String?;
        final newRefreshToken = data['refresh'] as String?; // Alguns backends retornam um novo refresh token

        if (newAccessToken == null) {
            debugPrint('[TokenService] refreshAccessToken: Resposta 200 OK mas "access" token não encontrado no payload.');
            return null;
        }

        await saveTokens(newAccessToken, newRefreshToken ?? refreshToken); // Salva o novo access e o novo ou antigo refresh
        debugPrint('[TokenService] refreshAccessToken: Access token renovado e salvo: $newAccessToken');
        return newAccessToken;
      } else {
        debugPrint('[TokenService] refreshAccessToken: Falha ao renovar token. Status: ${response.statusCode}, Resposta: ${response.data}');
        if (response.statusCode == 401) { // Unauthorized - refresh token pode ter expirado ou sido invalidado
            debugPrint('[TokenService] refreshAccessToken: Refresh token inválido ou expirado (401). Limpando tokens e redirecionando para login.');
            await clearTokens(); // Limpa tokens inválidos
            redirectToLogin(); // Redireciona para login pois o refresh token falhou
        }
        return null;
      }
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 401) {
        debugPrint('[TokenService] refreshAccessToken: DioException 401 - Refresh token inválido ou expirado. Limpando tokens e redirecionando para login. Erro: $e');
        await clearTokens();
        redirectToLogin();
      } else {
        debugPrint('[TokenService] refreshAccessToken: Exceção ao renovar token: $e');
      }
      return null;
    }
  }

  /// Salva os tokens (access e refresh) no SharedPreferences.
  static Future<void> saveTokens(String accessToken, String refreshToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', accessToken);
    await prefs.setString('refresh_token', refreshToken);
    debugPrint('[TokenService] saveTokens: Tokens salvos com sucesso.');
  }

  /// Limpa os tokens do SharedPreferences (útil no logout ou quando o refresh token falha).
  static Future<void> clearTokens() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    await prefs.remove('user_email'); // Limpa também o email cacheado, se houver
    debugPrint('[TokenService] clearTokens: Tokens e email cacheado removidos.');
  }

  /// **NOVO MÉTODO ADICIONADO**
  /// Obtém o email do usuário logado.
  /// Tenta primeiro do SharedPreferences, depois (como fallback) do token JWT.
  static Future<String?> getLoggedInUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    // Tenta ler o email do SharedPreferences (chave usada por ContaConfig)
    String? email = prefs.getString('user_email');

    debugPrint('[TokenService] getLoggedInUserEmail: Email do SharedPreferences (user_email): $email');

    if (email == null || email.isEmpty) {
      debugPrint('[TokenService] getLoggedInUserEmail: Email não encontrado/vazio em SharedPreferences. Tentando obter do access_token...');
      
      // Se não estiver no cache, tenta obter do payload do access token.
      // getToken() já lida com a atualização do token se necessário.
      String? accessToken = await getToken(); 

      if (accessToken != null) {
        final payload = _decodePayload(accessToken);
        if (payload != null) {
          // **AJUSTE A CLAIM ABAIXO CONFORME O SEU BACKEND JWT**
          // Claims comuns para email: 'email', 'user_email', 'preferred_username' (se for email), ou 'sub' (se o 'subject' for o email).
          // Verifique qual claim seu backend usa no JWT para o email do usuário.
          String? emailFromToken = payload['email'] as String? ??  // Tenta a claim 'email'
                                 payload['user_email'] as String?; // Tenta a claim 'user_email'
                                 // Adicione mais fallbacks de claims se necessário:
                                 // ?? payload['preferred_username'] as String?
                                 // ?? payload['sub'] as String; // Se 'sub' é o email

          if (emailFromToken != null && emailFromToken.isNotEmpty) {
            debugPrint('[TokenService] getLoggedInUserEmail: Email obtido do token JWT: $emailFromToken');
            email = emailFromToken;
            // Opcional: Salva no SharedPreferences para acesso mais rápido na próxima vez
            await prefs.setString('user_email', email!);
            debugPrint('[TokenService] getLoggedInUserEmail: Email do token salvo em SharedPreferences.');
          } else {
            debugPrint('[TokenService] getLoggedInUserEmail: Claim de email não encontrada ou vazia no token JWT.');
          }
        } else {
          debugPrint('[TokenService] getLoggedInUserEmail: Não foi possível decodificar o payload do access token.');
        }
      } else {
        debugPrint('[TokenService] getLoggedInUserEmail: Access token não disponível para extrair email.');
      }
    }
    
    if (email == null || email.isEmpty) {
        debugPrint('[TokenService] getLoggedInUserEmail: Não foi possível obter o email do usuário logado.');
        return null;
    }

    return email;
  }

  /// Faz uma requisição HTTP autenticada (com Bearer token).
  /// Tenta obter/renovar o token antes de fazer a requisição.
  static Future<Response?> authorizedRequest(
    String url, {
    String method = 'GET',
    Map<String, dynamic>? data,
    Options? options, // Permite passar options customizadas (ex: para FormData)
  }) async {
    final token = await getToken(); // Garante que temos um token válido ou tenta renovar
    if (token == null) {
      debugPrint('[TokenService] authorizedRequest: Token nulo após tentativa de obtenção/renovação. Redirecionando para login.');
      redirectToLogin(); // Se nenhum token puder ser obtido, redireciona
      return null;
    }

    Options requestOptions = options ?? Options();
    requestOptions.method = method;
    requestOptions.headers = {
      ...?requestOptions.headers, // Mantém headers existentes se passados em options
      'Authorization': 'Bearer $token',
      // Content-Type é geralmente application/json, mas pode ser sobrescrito por `options` se for FormData, etc.
      if (requestOptions.contentType == null && data is Map) 'Content-Type': 'application/json',
    };
    
    debugPrint('[TokenService] authorizedRequest: Fazendo requisição $method para $url com token.');
    try {
      return await dio.request(
        url,
        data: data,
        options: requestOptions,
      );
    } on DioException catch (e) {
      debugPrint('[TokenService] authorizedRequest: DioException na requisição para $url. Erro: $e');
      if (e.response?.statusCode == 401) {
        // Token pode ter sido invalidado no backend entre getToken() e a requisição.
        // Ou o token obtido por getToken() já estava prestes a expirar e não foi pego por isTokenExpired a tempo,
        // ou refreshAccessToken() falhou mas retornou um token antigo que agora é rejeitado.
        debugPrint('[TokenService] authorizedRequest: Recebido 401 (Unauthorized). Tentando forçar refresh e retry uma vez.');
        
        // Força a renovação do token, limpando o access token atual para garantir que refreshAccessToken seja chamado.
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('access_token'); 
        final newRefreshedToken = await refreshAccessToken();

        if (newRefreshedToken != null) {
          debugPrint('[TokenService] authorizedRequest: Token renovado após 401. Tentando requisição novamente.');
          requestOptions.headers!['Authorization'] = 'Bearer $newRefreshedToken';
          try {
            return await dio.request(
              url,
              data: data,
              options: requestOptions,
            );
          } on DioException catch (e2) {
            debugPrint('[TokenService] authorizedRequest: DioException na SEGUNDA tentativa para $url após refresh. Erro: $e2');
            if (e2.response?.statusCode == 401) {
                 debugPrint('[TokenService] authorizedRequest: 401 também na segunda tentativa. Redirecionando para login.');
                 redirectToLogin();
            }
            return e2.response; // Retorna a resposta do erro para o chamador analisar
          }
        } else {
          debugPrint('[TokenService] authorizedRequest: Falha ao renovar token após 401. Redirecionando para login.');
          redirectToLogin();
          return e.response; // Retorna a resposta original do erro 401
        }
      }
      return e.response; // Retorna a resposta do erro para outras DioExceptions
    } catch (e) {
      debugPrint('[TokenService] authorizedRequest: Exceção genérica na requisição para $url: $e');
      return null;
    }
  }
}