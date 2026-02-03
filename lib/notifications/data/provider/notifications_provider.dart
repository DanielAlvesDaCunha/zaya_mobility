import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_ce/hive.dart';
import 'package:syt/notifications/data/models/notifications_persistent.dart';

class PassengerUnreadMessagesProvider with ChangeNotifier {
  Map<int, int> _unreadCounts = {};
  int? _focusedTripPageId;
  int? _openedChatSheetId;

  Map<int, int> get unreadCounts => Map.unmodifiable(_unreadCounts);
  int? get focusedTripPageId => _focusedTripPageId;
  int? get openedChatSheetId => _openedChatSheetId;
    static final _plugin = FlutterLocalNotificationsPlugin();

  int getUnreadCountForTravel(int travelId) {
    return _unreadCounts[travelId] ?? 0;
  }

  void setAllUnreadCounts(Map<int, int> counts) {
    if (!mapEquals(_unreadCounts, counts)) {
      _unreadCounts = Map.from(counts);
      debugPrint(
          '[PassengerUnreadMessagesProvider] Todas as contagens definidas: $_unreadCounts');
      notifyListeners();
    }
  }

  int get totalUnreadMessages {
    if (_unreadCounts.isEmpty) return 0;
    return _unreadCounts.values.fold(0, (sum, count) => sum + count);
  }

  /// Marca TODAS notificações de uma viagem como lidas, atualizando o Hive e a contagem local.
  Future<void> markNotificationsAsReadForTravel(int travelId) async {
    if (_unreadCounts.containsKey(travelId) && _unreadCounts[travelId]! > 0) {
      _unreadCounts[travelId] = 0;
    }

    try {
      if (!Hive.isBoxOpen('notifications')) {
        await Hive.openBox<AppNotification>('notifications');
      }
      final notificationsBox = Hive.box<AppNotification>('notifications');
      Map<dynamic, AppNotification> notificationsToUpdateInHive = {};

      for (var key in notificationsBox.keys) {
        final notification = notificationsBox.get(key);
        if (notification != null &&
            notification.payload != null &&
            notification.payload!['travel_id'] == travelId &&
            !notification.isRead) {
          final updatedNotification = AppNotification(
            id: notification.id,
            title: notification.title,
            body: notification.body,
            timestamp: notification.timestamp,
            type: notification.type,
            payload: notification.payload,
            isRead: true,
          );
          notificationsToUpdateInHive[key] = updatedNotification;

          debugPrint(
              'Marcar notificação $key (id: ${notification.id}) como lida.');
        }
      }

      if (notificationsToUpdateInHive.isNotEmpty) {
        await notificationsBox.putAll(notificationsToUpdateInHive);
        debugPrint(
            "Notificações para travelId #$travelId atualizadas com sucesso no Hive.");
        // Validar leitura
        for (var key in notificationsToUpdateInHive.keys) {
          final afterUpdate = notificationsBox.get(key);
          debugPrint(
              'Após update, isRead da notificação $key: ${afterUpdate?.isRead}');
        }
      } else {
        debugPrint(
            "Nenhuma notificação para travelId #$travelId precisava ser atualizada.");
      }
    } catch (e, s) {
      debugPrint(
          "Erro ao marcar notificações como lidas para travelId #$travelId: $e\n$s");
    } finally {
      notifyListeners();
      debugPrint(
          "Listeners notificados após tentativa de marcar como lidas para travelId #$travelId.");
    }
  }

  /// Sincroniza as contagens locais com os dados atuais do Hive.
  Future<void> syncCountsFromHive() async {
    debugPrint("[UnreadMessagesProvider] Sincronizando contagens do Hive...");
    try {
      if (!Hive.isBoxOpen('notifications')) {
        await Hive.openBox<AppNotification>('notifications');
        debugPrint(
            "[UnreadMessagesProvider] Box 'notifications' aberta sob demanda.");
      }
      final Box<AppNotification> notificationsBox =
          Hive.box<AppNotification>('notifications');

      Map<int, int> newUnreadCounts = {};

      for (var notification in notificationsBox.values) {
        if (!notification.isRead &&
            notification.payload != null &&
            notification.payload!['travel_id'] != null) {
          final int travelId = notification.payload!['travel_id'] as int;
          newUnreadCounts[travelId] = (newUnreadCounts[travelId] ?? 0) + 1;
        }
      }

      if (!mapEquals(_unreadCounts, newUnreadCounts)) {
        _unreadCounts = newUnreadCounts;
        notifyListeners();
        debugPrint(
            "[UnreadMessagesProvider] Contagens sincronizadas do Hive: $_unreadCounts");
      } else {
        debugPrint(
            "[UnreadMessagesProvider] Contagens do Hive iguais às atuais, sem atualização.");
      }
    } catch (e, s) {
      debugPrint(
          "[UnreadMessagesProvider] Erro ao sincronizar do Hive: $e\n$s");
    }
  }

  void incrementUnreadCount(int travelId) {
    final oldValue = _unreadCounts[travelId] ?? 0;
    _unreadCounts[travelId] = oldValue + 1;
    if ((_unreadCounts[travelId] ?? 0) != oldValue) {
      debugPrint(
          '[UnreadMessagesProvider] Contagem incrementada para travelId #$travelId: ${_unreadCounts[travelId]}');
      notifyListeners();
    }
  }

  void chatSheetOpenedForTrip(int travelId) {
    // Chama async e não bloqueia UI, mas pode ser await no futuro se preferir
    markNotificationsAsReadForTravel(travelId);

    bool needsNotify = false;
    if (_openedChatSheetId != travelId) {
      _openedChatSheetId = travelId;
      needsNotify = true;
    }
    if (_focusedTripPageId != travelId) {
      _focusedTripPageId = travelId;
      needsNotify = true;
    }
    if (_unreadCounts[travelId] != null && _unreadCounts[travelId]! > 0) {
      _unreadCounts[travelId] = 0; // zera localmente
      needsNotify = true;
    }
    if (needsNotify) notifyListeners();
  }

  void chatSheetClosed() {
    if (_openedChatSheetId != null) {
      debugPrint(
          '[UnreadMessagesProvider] ChatSheet fechado (era para #$_openedChatSheetId)');
      _openedChatSheetId = null;
      notifyListeners();
    }
  }

  static Future<void> cancelAllNotifications() async {
    try {
      await _plugin.cancelAll();
      debugPrint('[NotificationService] Todas as notificações canceladas.');
    } catch (e) {
      debugPrint('[NotificationService] Erro ao cancelar notificações: $e');
    }
  }

  void userEnteredTripPage(int travelId) {
    bool changed = false;
    if (_focusedTripPageId != travelId) {
      _focusedTripPageId = travelId;
      changed = true;
    }
    if (_openedChatSheetId != null && _openedChatSheetId != travelId) {
      _openedChatSheetId = null;
      changed = true;
    }
    if (changed) {
      debugPrint(
          '[UnreadMessagesProvider] Usuário focou na TripPage #$_focusedTripPageId. ChatSheet aberto: $_openedChatSheetId');
      notifyListeners();
    }
  }

  void userLeftTripPage() {
    bool changed = false;
    if (_focusedTripPageId != null) {
      debugPrint(
          '[UnreadMessagesProvider] Usuário saiu da TripPage (era #$_focusedTripPageId)');
      _focusedTripPageId = null;
      changed = true;
    }
    if (_openedChatSheetId != null) {
      _openedChatSheetId = null;
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  Future<void> clearUnreadCount(int travelId) async {
  if (_unreadCounts.containsKey(travelId) && _unreadCounts[travelId]! > 0) {
    _unreadCounts[travelId] = 0; // primeiro zera local
    await markNotificationsAsReadForTravel(travelId); // espera atualizar Hive
    notifyListeners(); // só depois notifica
    debugPrint('[UnreadMessagesProvider] Contagem zerada para #$travelId via clearUnreadCount.');
  }
}

  void clearAllUnreadCounts() {
    if (_unreadCounts.isNotEmpty) {
      _unreadCounts = {};
      debugPrint('[UnreadMessagesProvider] Todas as contagens zeradas.');
      notifyListeners();
    }
  }
}
