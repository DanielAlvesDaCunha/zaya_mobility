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
            // ⭐ IMPORTANTE: Substitua pelas suas URLs de redirecionamento reais.
            if (request.url.contains('payment-success')) { // Exemplo
              debugPrint('Pagamento concluído com sucesso, fechando WebView.');
              Navigator.pop(context, true); // Retorna 'true' para sucesso
              return NavigationDecision.prevent;
            }
            if (request.url.contains('payment-cancelled')) { // Exemplo
              debugPrint('Pagamento cancelado, fechando WebView.');
              Navigator.pop(context, false); // Retorna 'false' para falha/cancelamento
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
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

  // ⭐ MÉTODO ADICIONADO PARA MOSTRAR O DIÁLOGO DE CONFIRMAÇÃO
  void _showCancelConfirmationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false, // Impede que o usuário feche clicando fora
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Sair do Pagamento?'),
          content: const Text(
              'Se você já efetuou o pagamento, por favor, aguarde alguns segundos pela confirmação automática.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop(); // Apenas fecha o diálogo
              },
              child: const Text('Aguardar'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop(); // Fecha o diálogo
                Navigator.of(context).pop(false); // Fecha a WebView (sinaliza cancelamento)
              },
              child: const Text('Sair Mesmo Assim', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finalizar Pagamento'),
        // ⭐ MODIFICADO: O botão 'X' agora chama o diálogo de confirmação
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _showCancelConfirmationDialog,
        ),
        // ⭐ ADICIONADO: Um botão "Voltar" explícito que também chama o diálogo
        actions: [
           TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white, // Cor do texto e ícone
            ),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Voltar'),
            onPressed: _showCancelConfirmationDialog,
          ),
          const SizedBox(width: 8),
        ],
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
