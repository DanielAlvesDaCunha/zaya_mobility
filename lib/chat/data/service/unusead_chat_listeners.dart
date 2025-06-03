// import 'dart:async';
// import 'dart:convert';

// import 'package:flutter/foundation.dart';
// import 'package:hive_ce/hive.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'package:syt/chat/data/provider/chat_manager.dart';
// import 'package:syt/chat/data/service/HistoryChatService.dart';
// import 'package:syt/historyTrips/data/service/HistoryService.dart';
// import 'package:syt/notifications/Ui/notifications.dart';
// import 'package:syt/notifications/data/models/notifications_persistent.dart';
// import 'package:syt/notifications/data/provider/notifications_provider.dart';

// class PassengerChatListenerService {
//   List<StreamSubscription> _chatSubscriptions = [];
//   bool _isInitialized = false;
//   String? _currentUserEmail;

//   Future<void> setup({
//     required PassengerUnreadMessagesProvider unreadProvider,
//     required Box<AppNotification> notificationsBox,
//     required Box<String> timestampsBox,
//     String? loggedInUserEmailParam,
//   }) async {
//     if (_isInitialized) return;

//     // Obtem email do usuário logado
//     if (loggedInUserEmailParam != null && loggedInUserEmailParam.isNotEmpty) {
//       _currentUserEmail = loggedInUserEmailParam.toLowerCase().trim();
//       debugPrint("[PassengerChatListenerService] Email passado por parâmetro: $_currentUserEmail");
//     } else {
//       final prefs = await SharedPreferences.getInstance();
//       _currentUserEmail = prefs.getString('user_email')?.toLowerCase().trim();
//       if (_currentUserEmail == null) {
//         debugPrint("[PassengerChatListenerService] Email não encontrado. Abortando setup.");
//         return;
//       }
//       debugPrint("[PassengerChatListenerService] Email obtido de SharedPreferences: $_currentUserEmail");
//     }

//     // Sincronizar contagem de mensagens não lidas do Hive para o Provider
//     {
//       debugPrint("[PassengerChatListenerService] Sincronizando contagem inicial do Hive...");
//       Map<int, int> counts = {};
//       for (var n in notificationsBox.values) {
//         if (!n.isRead && n.payload?['travel_id'] != null) {
//           final travelId = n.payload!['travel_id'] as int;
//           counts[travelId] = (counts[travelId] ?? 0) + 1;
//         }
//       }
//       unreadProvider.setAllUnreadCounts(counts);
//       debugPrint("[PassengerChatListenerService] Contagens sincronizadas do Hive: $counts");
//     }

//     await PassengerChatManager.openAllActive();

//     final history = await HistoryService.getTravelHistory();
//     if (history == null || history.isEmpty) {
//       _isInitialized = true;
//       debugPrint("[PassengerChatListenerService] Histórico vazio ou nulo. Setup finalizado.");
//       return;
//     }

//     history.sort((a, b) {
//       DateTime? dateA = DateTime.tryParse(a['start_date'] ?? '');
//       DateTime? dateB = DateTime.tryParse(b['start_date'] ?? '');
//       if (dateA == null && dateB == null) return 0;
//       if (dateA == null) return 1;
//       if (dateB == null) return -1;
//       return dateB.compareTo(dateA);
//     });

//     final DateTime cutoff = DateTime.now().subtract(const Duration(hours: 48));

//     for (var trip in history) {
//       final int? travelId = trip['travel_id'] as int?;
//       if (travelId == null) continue;

//       final String driverName = trip['driver_name'] ?? 'Chat da Viagem #$travelId';
//       final String? startDateStr = trip['start_date'];
//       DateTime? tripStart = startDateStr != null ? DateTime.tryParse(startDateStr) : null;

//       if (tripStart == null || tripStart.isBefore(cutoff)) {
//         debugPrint("[PassengerChatListenerService] Viagem #$travelId é anterior a 48h. Pulando sincronização de histórico.");
//         continue;
//       }

//       // Sincronizar histórico de mensagens
//       final chatHistory = await ChatHistoryService.fetchHistory(travelId) ?? [];
//       final lastProcessedStr = timestampsBox.get(travelId.toString());
//       DateTime lastProcessed = lastProcessedStr != null ? DateTime.parse(lastProcessedStr) : DateTime.fromMillisecondsSinceEpoch(0);
//       DateTime latestTimestampBatch = lastProcessed;

//       for (var msg in chatHistory) {
//         if (msg.timestamp.isAfter(lastProcessed)) {
//           final isSelf = msg.senderId != null && msg.senderId!.toLowerCase() == _currentUserEmail;
//           if (!isSelf) {
//             final notification = AppNotification(
//               id: "${msg.timestamp.millisecondsSinceEpoch}_hist_sync_$travelId",
//               title: "$driverName (Viagem #$travelId)",
//               body: msg.text,
//               timestamp: msg.timestamp,
//               type: 'chat_history_sync',
//               payload: {'travel_id': travelId, 'sender_raw_id': msg.senderId, 'driver_name': driverName},
//               isRead: false,
//             );
//             await notificationsBox.put(notification.id, notification);
//             unreadProvider.incrementUnreadCount(travelId);
//             if (msg.timestamp.isAfter(latestTimestampBatch)) {
//               latestTimestampBatch = msg.timestamp;
//             }
//           }
//         }
//       }

//       if (latestTimestampBatch.isAfter(lastProcessed)) {
//         await timestampsBox.put(travelId.toString(), latestTimestampBatch.toIso8601String());
//         debugPrint("[PassengerChatListenerService] Timestamp atualizado para #$travelId: ${latestTimestampBatch.toIso8601String()}");
//       }

//       // Abrir stream websocket para mensagens novas
//       try {
//         var sub = PassengerChatManager.streamFor(travelId).listen(
//           (String chatMessageString) {
//             Map<String, dynamic>? data;
//             try {
//               data = chatMessageString.trim().startsWith('{') ? jsonDecode(chatMessageString) : null;
//             } catch (_) {
//               data = null;
//             }

//             final senderEmail = (data?['user'] ?? '').toString().toLowerCase().trim();
//             final messageText = data?['message'] ?? chatMessageString;
//             if (senderEmail == _currentUserEmail) {
//               return; // Ignorar mensagens próprias
//             }

//             unreadProvider.incrementUnreadCount(travelId);

//             bool showNotification = true;
//             if (unreadProvider.openedChatSheetId == travelId) showNotification = false;
//             if (unreadProvider.focusedTripPageId != null && unreadProvider.focusedTripPageId != travelId) showNotification = false;

//             if (showNotification) {
//               NotificationService.showNotification(
//                 id: travelId,
//                 title: "$driverName (Viagem #$travelId)",
//                 body: messageText,
//                 payload: '{"type": "chat_passenger", "travel_id": $travelId}',
//                 channelId: 'passenger_chat_messages',
//                 channelName: 'Mensagens de Viagem (Passageiro)',
//                 channelDescription: 'Notificações de mensagens de motoristas durante viagens.',
//                 threadIdentifier: "chat_passenger_$travelId",
//               );
//               debugPrint("[PassengerChatListenerService] Notificação PUSH enviada para #$travelId.");
//             }
//           },
//         );
//         _chatSubscriptions.add(sub);
//       } catch (e) {
//         debugPrint("[PassengerChatListenerService] Erro ao abrir stream para #$travelId: $e");
//       }
//     }
//     _isInitialized = true;
//     debugPrint("[PassengerChatListenerService] Setup concluído.");
//   }

//   void dispose() {
//     for (var sub in _chatSubscriptions) {
//       sub.cancel();
//     }
//     _chatSubscriptions.clear();
//     _isInitialized = false;
//     _currentUserEmail = null;
//   }
// }
