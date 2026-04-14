import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../services/socket_service.dart';

// ── CHATS ─────────────────────────────────────────────────
class ChatsNotifier extends StateNotifier<AsyncValue<List<Map<String, dynamic>>>> {
  ChatsNotifier() : super(const AsyncValue.loading()) {
    load();
    SocketService.instance.on('chat:updated', _onChatUpdated);
    SocketService.instance.on('connected', (_) => load());
  }

  Future<void> load() async {
    try {
      final chats = await ApiClient.instance.getChats();
      state = AsyncValue.data(List<Map<String, dynamic>>.from(chats.map((c) => Map<String, dynamic>.from(c))));
    } catch (e, st) { state = AsyncValue.error(e, st); }
  }

  void _onChatUpdated(dynamic data) {
    state.whenData((chats) {
      final chatId = data['chatId'];
      final idx = chats.indexWhere((c) => c['id'] == chatId);
      final updated = <Map<String, dynamic>>[];
      if (idx != -1) {
        final c = Map<String, dynamic>.from(chats[idx]);
        c['last_msg_text'] = data['lastMessage']?['text'];
        c['last_msg_time'] = data['lastMessage']?['created_at'];
        c['unread_count'] = (c['unread_count'] ?? 0) + 1;
        updated.addAll([c, ...chats.where((x) => x['id'] != chatId)]);
      } else {
        updated.addAll(chats);
        load();
      }
      state = AsyncValue.data(updated);
    });
  }

  void markRead(String chatId) {
    state.whenData((chats) {
      state = AsyncValue.data(chats.map((c) {
        if (c['id'] == chatId) return {...c, 'unread_count': 0};
        return c;
      }).toList());
    });
  }

  @override
  void dispose() {
    SocketService.instance.off('chat:updated', _onChatUpdated);
    super.dispose();
  }
}

final chatsProvider = StateNotifierProvider<ChatsNotifier, AsyncValue<List<Map<String, dynamic>>>>(
  (ref) => ChatsNotifier(),
);

// ── MESSAGES ──────────────────────────────────────────────
class MessagesNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final String chatId;
  bool hasMore = true;
  bool _loading = false;

  MessagesNotifier(this.chatId) : super([]) {
    _load();
    SocketService.instance.on('message:new', _onNew);
    SocketService.instance.on('message:edited', _onEdited);
    SocketService.instance.on('message:deleted', _onDeleted);
    SocketService.instance.on('reaction:updated', _onReaction);
  }

  Future<void> _load({String? before}) async {
    if (_loading) return;
    _loading = true;
    try {
      final msgs = await ApiClient.instance.getMessages(chatId, before: before);
      final list = List<Map<String, dynamic>>.from(msgs.map((m) => Map<String, dynamic>.from(m)));
      state = before == null ? list : [...list, ...state];
      hasMore = msgs.length == 50;
    } finally { _loading = false; }
  }

  Future<void> loadMore() async {
    if (!hasMore || state.isEmpty) return;
    await _load(before: state.first['id']);
  }

  void _onNew(dynamic data) {
    if (data['chat_id'] != chatId) return;
    final msg = Map<String, dynamic>.from(data);
    if (!state.any((m) => m['id'] == msg['id'])) state = [...state, msg];
  }

  void _onEdited(dynamic data) {
    if (data['chat_id'] != chatId) return;
    state = state.map((m) => m['id'] == data['id'] ? Map<String, dynamic>.from(data) : m).toList();
  }

  void _onDeleted(dynamic data) {
    state = state.map((m) {
      if (m['id'] == data['messageId']) return {...m, 'is_deleted': true, 'text': null};
      return m;
    }).toList();
  }

  void _onReaction(dynamic data) { state = [...state]; } // trigger rebuild

  @override
  void dispose() {
    SocketService.instance.off('message:new', _onNew);
    SocketService.instance.off('message:edited', _onEdited);
    SocketService.instance.off('message:deleted', _onDeleted);
    SocketService.instance.off('reaction:updated', _onReaction);
    super.dispose();
  }
}

final messagesProvider = StateNotifierProvider.family<MessagesNotifier, List<Map<String, dynamic>>, String>(
  (ref, chatId) => MessagesNotifier(chatId),
);

// ── TYPING ────────────────────────────────────────────────
class TypingNotifier extends StateNotifier<Set<String>> {
  final String chatId;
  late final Function(dynamic) _cb;
  TypingNotifier(this.chatId) : super({}) {
    _cb = (data) {
      if (data['chatId'] != chatId) return;
      final uid = data['userId'] as String;
      state = data['typing'] == true ? {...state, uid} : state.where((id) => id != uid).toSet();
    };
    SocketService.instance.on('typing:update', _cb);
  }
  @override
  void dispose() { SocketService.instance.off('typing:update', _cb); super.dispose(); }
}

final typingProvider = StateNotifierProvider.family<TypingNotifier, Set<String>, String>(
  (ref, chatId) => TypingNotifier(chatId),
);
