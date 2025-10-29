import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class WebViewScreen extends StatefulWidget {
  final String url;
  final String title;

  const WebViewScreen({
    super.key,
    required this.url,
    required this.title,
  });

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  InAppWebViewController? _webViewController;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Desabilita aceleração de hardware para evitar crash em GPUs Mali
    // Isso resolve o erro: "Renderer process crash detected"
    InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        // Adicionando controles básicos para uma melhor experiência
        actions: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              _webViewController?.goBack();
            },
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward),
            onPressed: () {
              _webViewController?.goForward();
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _webViewController?.reload();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          InAppWebView(
            // URL inicial a ser carregada
            initialUrlRequest: URLRequest(url: WebUri(widget.url)),
            // Opções iniciais do WebView
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true, // JavaScript habilitado
              javaScriptCanOpenWindowsAutomatically: true, // Permite popups
              useShouldOverrideUrlLoading: true, // Permite interceptar a navegação
              mediaPlaybackRequiresUserGesture: false,
              // ⚠️ CRÍTICO: Desabilita aceleração de hardware para evitar crash em GPUs Mali
              hardwareAcceleration: false, // FIX: Renderer process crash
              // Configurações essenciais para interatividade
              domStorageEnabled: true, // Habilita localStorage/sessionStorage
              databaseEnabled: true, // Habilita Web SQL Database
              useWideViewPort: true, // Suporte a viewport responsivo
              supportZoom: true, // Permite zoom
              builtInZoomControls: true, // Controles de zoom nativos
              displayZoomControls: false, // Esconde controles de zoom na tela
              // Configurações de cache e cookies
              cacheEnabled: true, // Habilita cache
              clearCache: false, // Mantém cache entre sessões
              thirdPartyCookiesEnabled: true, // Cookies de terceiros
              // Melhorias de compatibilidade
              mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW, // Permite conteúdo misto
              allowFileAccess: true, // Permite acesso a arquivos
              allowContentAccess: true, // Permite acesso a conteúdo
              // Configurações adicionais de estabilidade
              disableVerticalScroll: false, // Permite scroll vertical
              disableHorizontalScroll: false, // Permite scroll horizontal
              transparentBackground: false, // Background sólido para melhor performance
              // User agent (comentado, mas pode ser útil se necessário)
              // userAgent: "Mozilla/5.0 (Linux; Android 10) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.120 Mobile Safari/537.36",
            ),
            // Callback chamado quando o WebView é criado
            onWebViewCreated: (controller) {
              _webViewController = controller;
            },
            // Chamado quando a página começa a carregar
            onLoadStart: (controller, url) {
              setState(() {
                _isLoading = true;
              });
            },
            // Chamado quando a página termina de carregar
            onLoadStop: (controller, url) {
              setState(() {
                _isLoading = false;
              });
            },
            // Chamado em caso de erro no carregamento
            onReceivedError: (controller, request, error) {
              debugPrint('❌ [WebView] Erro ao carregar: ${error.description}');
              setState(() {
                _isLoading = false;
              });
            },
            // Captura mensagens do console JavaScript
            onConsoleMessage: (controller, consoleMessage) {
              debugPrint('🔵 [WebView Console] ${consoleMessage.message}');
            },
            // Captura erros de recursos HTTP
            onReceivedHttpError: (controller, request, response) {
              debugPrint('⚠️ [WebView HTTP] Erro ${response.statusCode} ao carregar: ${request.url}');
            },
          ),
          // Mostra o indicador de progresso enquanto a página carrega
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }
}
