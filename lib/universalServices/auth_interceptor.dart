import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:syt/universalServices/token_service.dart'; // Verifique o caminho do seu import

/// Interceptor do Dio que gerencia a autenticação de forma automática.
/// 1. Adiciona o token de acesso a todas as requisições.
/// 2. Em caso de erro 401 (token expirado), tenta renovar o token.
/// 3. Se a renovação for bem-sucedida, retenta a requisição original.
/// 4. Se a renovação falhar, o `TokenService` irá deslogar o usuário.
class AuthInterceptor extends QueuedInterceptor {
  // "Lock" para evitar múltiplas chamadas de refresh concorrentes.
  // Usamos um Future<String?>? que, quando não nulo, indica que uma renovação está em andamento.
  static Future<String?>? _refreshFuture;

  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    final accessToken = await TokenService.getStoredAccessToken();
    if (accessToken != null) {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }
    return handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    // Verifica se o erro é 401 e não é da própria rota de refresh token
    if (err.response?.statusCode == 401 &&
        !err.requestOptions.path.contains('/token/refresh')) {
      debugPrint('[AuthInterceptor] Erro 401. Token possivelmente expirado.');

      // Inicia a renovação APENAS SE nenhuma outra já estiver em andamento.
      // O operador `??=` garante que a chamada a `refreshAccessToken` só ocorra uma vez.
      _refreshFuture ??= TokenService.refreshAccessToken();

      final newAccessToken = await _refreshFuture;

      // Limpa a future para permitir futuras renovações.
      _refreshFuture = null;

      if (newAccessToken != null) {
        debugPrint('[AuthInterceptor] Token renovado. Retentando a requisição original.');
        
        // Atualiza o header de autorização na requisição original que falhou.
        final originalRequest = err.requestOptions;
        originalRequest.headers['Authorization'] = 'Bearer $newAccessToken';

        try {
          // Cria uma nova instância do Dio (sem o interceptor) para refazer a chamada.
          // O método .fetch() aceita um objeto RequestOptions diretamente,
          // o que torna o código mais limpo e evita a necessidade de casts.
          final response = await Dio().fetch(originalRequest);
          
          // Resolve o handler com a nova resposta bem-sucedida.
          return handler.resolve(response);
        } on DioException catch (e) {
          // Se mesmo a tentativa de refazer a chamada falhar, passa o erro adiante.
          debugPrint('[AuthInterceptor] A requisição retentada também falhou: ${e.message}');
          return handler.next(e);
        }
      } else {
        debugPrint('[AuthInterceptor] Falha ao renovar o token. A requisição original falhará.');
        // Se a renovação falhou, o TokenService já tratou do logout.
        // Apenas deixamos o erro original continuar.
        return handler.next(err);
      }
    }
    
    // Para qualquer outro erro, apenas continue.
    return handler.next(err);
  }
}

