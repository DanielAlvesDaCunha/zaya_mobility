// Em notifications/data/Models/message_payload.dart (ou onde estiver)
// VERSÃO CORRIGIDA E COMPLETA

class ChatMessagePayload {
  final String text;
  final String? senderId;
  final DateTime? timestamp;
  final int travelId; // <<< ADIÇÃO 1: O novo campo para guardar o ID da viagem.

  ChatMessagePayload({
    required this.text,
    this.senderId,
    this.timestamp,
    required this.travelId, // <<< ADIÇÃO 2: Adicionado ao construtor.
  });

  // <<< MUDANÇA 3: O método factory agora aceita 'travelId' como terceiro argumento. >>>
  factory ChatMessagePayload.fromWebSocketJson(Map<String, dynamic> json, String? actualSenderId, int travelId) {
    DateTime? parsedTimestamp;
    if (json.containsKey('timestamp') && json['timestamp'] != null) {
      if (json['timestamp'] is String) {
        parsedTimestamp = DateTime.tryParse(json['timestamp'] as String);
      } else if (json['timestamp'] is int) {
        parsedTimestamp = DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int);
      }
    }

    return ChatMessagePayload(
      text: json['message'] as String,
      senderId: actualSenderId,
      timestamp: parsedTimestamp ?? DateTime.now(),
      travelId: travelId, // <<< ADIÇÃO 4: O travelId recebido é atribuído ao objeto.
    );
  }
}