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
            // Se a URL for de sucesso, retorna true
            if (request.url.startsWith('https://seusite.com/sucesso')) {
              Navigator.pop(context, true); 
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

  // A caixa de diálogo agora retorna `true` ao sair, para iniciar a verificação.
  void _showCancelConfirmationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false, 
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Sair do Pagamento?'),
          content: const Text(
              'O seu saldo será atualizado assim que o pagamento for processado.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop(); 
              },
              child: const Text('Aguardar'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop(); 
                // ✅ MUDANÇA CRÍTICA: Retorna `true` para indicar que o fluxo foi concluído.
                Navigator.of(context)
                    .pop(true); 
              },
              child: const Text('Sair', style: TextStyle(color: Colors.red)),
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
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _showCancelConfirmationDialog,
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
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
