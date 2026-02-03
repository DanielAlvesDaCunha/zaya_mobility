class ChatMessage {
  final String text;
  final bool isDriver;
  final String? senderId;
  final DateTime timestamp; // É OBRIGATÓRIO

  ChatMessage({
    required this.text,
    required this.isDriver,
    this.senderId,
    required this.timestamp, // Parâmetro obrigatório
  });
}