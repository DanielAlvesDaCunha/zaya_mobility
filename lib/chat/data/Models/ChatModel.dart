class ChatMessage {
  final String text;
  final bool isDriver;
  final DateTime? timestamp;

  ChatMessage({
    required this.text,
    required this.isDriver,
    this.timestamp,
  });
}
