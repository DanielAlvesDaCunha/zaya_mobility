import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syt/feature/chat/data/models/chat_model.dart';
import 'package:syt/feature/chat/data/provider/trip_chat_provider.dart';

class ChatBottomSheet extends StatefulWidget {
  final ScrollController scrollController;
  final int travelId;
  final DraggableScrollableController _drag;

  const ChatBottomSheet(
      {Key? key,
      required this.scrollController,
      required this.travelId,
      required DraggableScrollableController dragController})
      : _drag = dragController;

  @override
  _ChatBottomSheetState createState() => _ChatBottomSheetState();
}

class _ChatBottomSheetState extends State<ChatBottomSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;

  // Sugestões rápidas
  final List<String> _suggestions = [
    'Estou a caminho',
    'Já cheguei',
    'Quanto tempo falta?',
    'Obrigado',
  ];

  @override
void initState() {
  super.initState();
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (!mounted) return;
    final provider = Provider.of<ChatProvider>(context, listen: false);
    
    // A função _onMessagesUpdated agora só cuida de novas mensagens
    provider.addListener(_scrollToBottom); 

    await provider.init(widget.travelId);

    if (mounted) {
      _jumpToBottom(); // Usa a rolagem instantânea aqui
    }
  });
}

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendText(String text) async {
    if (text.isEmpty) return;
    setState(() => _sending = true);
    Provider.of<ChatProvider>(context, listen: false).send(text);
    _controller.clear();
    // já será disparado pelo listener, mas não custa reforçar
    _scrollToBottom();
    setState(() => _sending = false);
  }

  void _jumpToBottom() {
  // O addPostFrameCallback garante que o ListView já foi renderizado
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (widget.scrollController.hasClients) {
      widget.scrollController.jumpTo(
        widget.scrollController.position.maxScrollExtent,
      );
    }
  });
}

// 2. Mantenha a função de SCROLL para novas mensagens (com animação)
void _scrollToBottom() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (widget.scrollController.hasClients) {
      widget.scrollController.animateTo(
        widget.scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  });
}

  @override
  Widget build(BuildContext context) {
    final messages = context.watch<ChatProvider>().messages;

    final media = MediaQuery.of(context);
    final screenHeight = media.size.height;
    final keyboardH = media.viewInsets.bottom;
    final bool hasKeyboard = keyboardH > 0;

    // 75% normalmente, 92% quando o teclado está visível (limite 95%)
    final targetHeight = hasKeyboard
        ? (screenHeight * 0.99).clamp(0.0, screenHeight * 0.95)
        : screenHeight * 0.75;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200), // Reduzido de 250ms para 200ms
      curve: Curves.easeOut,
      height: targetHeight,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      clipBehavior: Clip.hardEdge,
      // Empurra o campo de texto acima do teclado
      padding: EdgeInsets.only(bottom: keyboardH),
      child: Column(
        children: [
          SizedBox(height: targetHeight * 0.01),
          Container(
            width: targetHeight * 0.2,
            height: targetHeight * 0.008,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(height: targetHeight * 0.01),

          // Lista de mensagens
          Expanded(
            child: ListView.builder(
              controller: widget.scrollController,
              padding: EdgeInsets.symmetric(
                horizontal: targetHeight * 0.015,
                vertical: targetHeight * 0.01,
              ),
              itemCount: messages.length,
              addAutomaticKeepAlives: false, // Otimização: não manter mensagens fora da tela
              addRepaintBoundaries: true,
              itemBuilder: (_, i) {
                final msg = messages[i];
                return Align(
                  alignment: msg.isDriver
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    margin: EdgeInsets.symmetric(
                      vertical: targetHeight * 0.005,
                    ),
                    padding: EdgeInsets.all(targetHeight * 0.015),
                    decoration: BoxDecoration(
                      color: msg.isDriver
                          ? Colors.blue.shade100
                          : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      msg.text,
                      style: TextStyle(fontSize: targetHeight * 0.018),
                    ),
                  ),
                );
              },
            ),
          ),

          // Sugestões rápidas
          SizedBox(height: targetHeight * 0.01),
          SizedBox(
            height: targetHeight * 0.08,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: targetHeight * 0.015),
              scrollDirection: Axis.horizontal,
              itemCount: _suggestions.length,
              separatorBuilder: (_, __) => SizedBox(width: targetHeight * 0.01),
              itemBuilder: (_, i) {
                return ActionChip(
                  label: Text(
                    _suggestions[i],
                    style: TextStyle(fontSize: targetHeight * 0.016),
                  ),
                  onPressed: () => _sendText(_suggestions[i]),
                  backgroundColor: Colors.grey.shade200,
                );
              },
            ),
          ),

          const Divider(height: 1),

          // Campo de digitação
          SizedBox(
            height: targetHeight * 0.10,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: targetHeight * 0.015,
                vertical: targetHeight * 0.008,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        hintText: 'Digite sua mensagem...',
                        border: InputBorder.none,
                      ),
                      onSubmitted: (_) => _sendText(_controller.text.trim()),
                    ),
                  ),
                  _sending
                      ? SizedBox(
                          width: targetHeight * 0.03,
                          height: targetHeight * 0.03,
                          child:
                              const CircularProgressIndicator(strokeWidth: 2),
                        )
                      : IconButton(
                          icon: Icon(Icons.send, size: targetHeight * 0.035),
                          onPressed: () => _sendText(_controller.text.trim()),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
