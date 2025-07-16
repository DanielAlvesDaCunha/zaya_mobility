// payment_webview_screen.dart
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PaymentWebViewScreen extends StatefulWidget {
  final String url;

  const PaymentWebViewScreen({super.key, required this.url});

  @override
  State<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends State<PaymentWebViewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            setState(() {
              _isLoading = true;
            });
            debugPrint('WebView: Carregando a página: $url');
          },
          onPageFinished: (String url) {
            setState(() {
              _isLoading = false;
            });
            debugPrint('WebView: Página carregada: $url');
          },
          onNavigationRequest: (NavigationRequest request) {
            // ⭐ IMPORTANTE: Você precisa descobrir as URLs de redirecionamento
            // da Revolut para sucesso e falha e substituí-las abaixo.
            // Estes são apenas exemplos.
            if (request.url.contains('payment-success')) { // Exemplo
              debugPrint('Pagamento concluído com sucesso, fechando WebView.');
              Navigator.pop(context, true); // Retorna 'true' para sucesso
              return NavigationDecision.prevent; // Impede o redirecionamento
            }
            if (request.url.contains('payment-cancelled')) { // Exemplo
              debugPrint('Pagamento cancelado, fechando WebView.');
              Navigator.pop(context, false); // Retorna 'false' para falha/cancelamento
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate; // Permite que a navegação continue
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint(
              'Erro no recurso da página: {código: ${error.errorCode}, descrição: ${error.description}}',
            );
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finalizar Pagamento'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false), // Retorna 'false' ao fechar
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }
}