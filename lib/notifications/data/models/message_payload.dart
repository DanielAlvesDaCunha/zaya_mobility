// Em notifications/data/Models/message_payload.dart (ou onde estiver)
class ChatMessagePayload {
  final String text;
  final String? senderId;
  final DateTime? timestamp; // NOVO CAMPO (pode ser não opcional se sempre vier)

  ChatMessagePayload({
    required this.text,
    this.senderId,
    this.timestamp, // NOVO PARÂMETRO
  });

  // Factory para criar a partir do JSON da mensagem, mais o senderId extraído
  factory ChatMessagePayload.fromWebSocketJson(Map<String, dynamic> json, String? actualSenderId) {
    DateTime? parsedTimestamp;
    if (json.containsKey('timestamp') && json['timestamp'] != null) {
      // Tente parsear. Adapte se o formato do timestamp do backend for diferente.
      // Poderia ser uma string ISO8601, um int (milissegundos desde epoch), etc.
      if (json['timestamp'] is String) {
        parsedTimestamp = DateTime.tryParse(json['timestamp'] as String);
      } else if (json['timestamp'] is int) {
        parsedTimestamp = DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int);
      }
      // Adicione mais lógicas de parse se necessário
    }

    return ChatMessagePayload(
      text: json['message'] as String, // Assumindo que o texto da mensagem está na chave 'message'
      senderId: actualSenderId,
      timestamp: parsedTimestamp ?? DateTime.now(), // Fallback para DateTime.now() se não vier ou falhar o parse
    );
  }
}