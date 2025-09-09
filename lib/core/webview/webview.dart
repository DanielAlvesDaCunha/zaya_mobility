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
              javaScriptEnabled: true, // JavaScript já vem habilitado por padrão
              useShouldOverrideUrlLoading: true, // Permite interceptar a navegação
              mediaPlaybackRequiresUserGesture: false,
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
              setState(() {
                _isLoading = false;
                // Opcional: mostrar uma mensagem de erro
              });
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
