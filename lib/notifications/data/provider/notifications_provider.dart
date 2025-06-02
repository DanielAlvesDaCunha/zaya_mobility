import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

class PassengerUnreadMessagesProvider with ChangeNotifier {
  // Propriedades existentes para contagem de mensagens não lidas
  Map<int, int> _unreadCounts = {};

  // NOVAS PROPRIEDADES para rastrear o contexto da UI
  int? _focusedTripPageId; // ID da TripPage atualmente em foco (se houver)
  int?
      _openedChatSheetId; // ID do ChatBottomSheet atualmente aberto (se houver)
  
  // Getters existentes
  Map<int, int> get unreadCounts => _unreadCounts;

  // NOVOS GETTERS para o contexto da UI
  int? get focusedTripPageId => _focusedTripPageId;
  int? get openedChatSheetId => _openedChatSheetId;

  int getUnreadCountForTravel(int travelId) {
    return _unreadCounts[travelId] ?? 0;
  }

  int get totalUnreadMessages {
    if (_unreadCounts.isEmpty) return 0;
    return _unreadCounts.values.fold(0, (sum, count) => sum + count);
  }

  // Métodos existentes para contagem
  void incrementUnreadCount(int travelId) {
    _unreadCounts[travelId] = (_unreadCounts[travelId] ?? 0) + 1;
    debugPrint(
        '[UnreadMessagesProvider] Contagem incrementada para #$travelId para ${_unreadCounts[travelId]}. focusedTripPageId: $_focusedTripPageId, openedChatSheetId: $_openedChatSheetId'); // LOG IMPORTANTE
    notifyListeners();
  }

  void clearUnreadCount(int travelId) {
    // Só notifica se realmente houve uma mudança na contagem
    if (_unreadCounts.containsKey(travelId) && _unreadCounts[travelId]! > 0) {
      _unreadCounts[travelId] = 0;
      debugPrint('[UnreadMessagesProvider] Contagem zerada para #$travelId');
      notifyListeners();
    } else if (!_unreadCounts.containsKey(travelId) &&
        0 != (_unreadCounts[travelId] ?? 0)) {
      // Caso a chave não exista mas queremos garantir que seja 0 e notificar se mudou de um valor não nulo padrão.
      // No entanto, com o ?? 0, isso raramente seria um "estado alterado" a menos que estivesse null e fosse para 0.
      // Para consistência, só notificamos se a chave existia e foi alterada de >0 para 0.
    }
  }

  void clearAllUnreadCounts() {
    if (_unreadCounts.isNotEmpty) {
      // Só notifica se houver mudança
      _unreadCounts = {};
      notifyListeners();
    }
  }

  void setAllUnreadCounts(Map<int, int> counts) {
    _unreadCounts = Map.from(counts); // Cria uma cópia
    notifyListeners();
  }

  // NOVOS MÉTODOS para gerenciar o contexto de foco da UI

  /// Chamado quando o usuário entra em uma TripPage (a tela de corrida).
  void userEnteredTripPage(int travelId) {
    if (_focusedTripPageId != travelId) {
      _focusedTripPageId = travelId;
      // Ao focar em uma nova TripPage, assume-se que nenhum chat específico dela está aberto inicialmente.
      // O chat sheet, ao abrir, chamará chatSheetOpenedForTrip.
      if (_openedChatSheetId != null && _openedChatSheetId != travelId) {
        // Se um chat de OUTRA viagem estava marcado como aberto, limpa isso, pois o foco mudou de viagem.
        _openedChatSheetId = null;
      }
      debugPrint(
          '[UnreadMessagesProvider] Usuário FOCOU na TripPage #$_focusedTripPageId');
      notifyListeners();
    }
  }

  /// Chamado quando o usuário sai de uma TripPage (ex: volta para DriverHomeScreen).
  void userLeftTripPage() {
    if (_focusedTripPageId != null) {
      debugPrint(
          '[UnreadMessagesProvider] Usuário SAIU da TripPage (era #$_focusedTripPageId)');
      _focusedTripPageId = null;
      // Se saiu da TripPage, nenhum chat específico daquela viagem pode estar aberto.
      _openedChatSheetId = null;
      notifyListeners();
    }
  }

  /// Chamado quando um ChatBottomSheet para um `travelId` específico é aberto.
  void chatSheetOpenedForTrip(int travelId) {
    bool needsNotify = false;
    if (_openedChatSheetId != travelId) {
      _openedChatSheetId = travelId;
      debugPrint(
          '[UnreadMessagesProvider] ChatSheet aberto para #$_openedChatSheetId');
      needsNotify = true;
    }
    // Garante que o focusedTripPageId também esteja correto, pois um chat só abre dentro de uma TripPage.
    if (_focusedTripPageId != travelId) {
      _focusedTripPageId = travelId;
      debugPrint(
          '[UnreadMessagesProvider] Ao abrir ChatSheet, focusedTripPageId também foi definido para #$_focusedTripPageId');
      needsNotify = true;
    }

    // Zera a contagem de não lidas para este chat, pois está sendo visualizado.
    // Verifica se realmente precisa zerar para evitar notifyListeners desnecessário se já for 0.
    if (_unreadCounts[travelId] != null && _unreadCounts[travelId]! > 0) {
      _unreadCounts[travelId] = 0;
      debugPrint(
          '[UnreadMessagesProvider] Contagem zerada para #$travelId AO ABRIR CHAT SHEET. focusedTripPageId: $_focusedTripPageId, openedChatSheetId(novo): $_openedChatSheetId'); // LOG IMPORTANTE
      needsNotify = true;
    }

    if (needsNotify) {
      notifyListeners();
    }
  }

  /// Chamado quando um ChatBottomSheet é fechado.
  void chatSheetClosed() {
    // Não precisa do travelId aqui, pois só pode haver um aberto.
    if (_openedChatSheetId != null) {
      debugPrint(
          '[UnreadMessagesProvider] ChatSheet fechado (era para #$_openedChatSheetId)');
      _openedChatSheetId = null;
      // Não alteramos _focusedTripPageId aqui, pois o usuário ainda está na TripPage.
      // userLeftTripPage() cuidará de limpar _focusedTripPageId.
      notifyListeners();
    }
  }
}
