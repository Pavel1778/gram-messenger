import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:hive_flutter/hive_flutter.dart';
import '../api/api_client.dart';

typedef SockCb = void Function(dynamic data);

class SocketService {
  static SocketService? _instance;
  static SocketService get instance => _instance ??= SocketService._();
  SocketService._();

  IO.Socket? _socket;
  bool get isConnected => _socket?.connected ?? false;

  final Map<String, List<SockCb>> _listeners = {};

  void connect() {
    final token = Hive.box('auth').get('access_token');
    if (token == null) return;
    _socket?.disconnect();

    _socket = IO.io(kBaseUrl, IO.OptionBuilder()
      .setTransports(['polling', 'websocket'])
      .setAuth({'token': token})
      .enableAutoConnect()
      .enableReconnection()
      .setReconnectionAttempts(999999)
      .setReconnectionDelay(2000)
      .setReconnectionDelayMax(10000)
      .setTimeout(30000)
      .setPath('/socket.io/')
      .build());

    _socket!.onConnect((_) { print('🟢 Socket connected'); _fire('connected', null); });
    _socket!.onDisconnect((_) { print('🔴 Socket disconnected'); _fire('disconnected', null); });

    for (final ev in [
      'message:new','message:edited','message:deleted','message:read',
      'chat:updated','typing:update','user:status','reaction:updated',
      'call:incoming','call:answered','call:declined','call:ended',
      'webrtc:offer','webrtc:answer','webrtc:ice-candidate',
    ]) { _socket!.on(ev, (d) => _fire(ev, d)); }
  }

  void disconnect() { _socket?.disconnect(); _socket = null; }

  void emit(String event, dynamic data, {Function(dynamic)? ack}) {
    if (!isConnected) { Future.delayed(const Duration(seconds: 2), () { if (isConnected) emit(event, data, ack: ack); }); return; }
    ack != null ? _socket!.emitWithAck(event, data, ack: ack) : _socket!.emit(event, data);
  }

  void on(String event, SockCb cb) => _listeners.putIfAbsent(event, () => []).add(cb);
  void off(String event, SockCb cb) => _listeners[event]?.remove(cb);
  void _fire(String event, dynamic data) {
    for (final cb in List.from(_listeners[event] ?? [])) { try { cb(data); } catch (e) { print('Socket cb error: $e'); } }
  }

  void sendMessage({required String chatId, String? text, String type = 'text',
      String? replyToId, String? mediaUrl, String? fileName, int? mediaSize, Function(dynamic)? onAck}) {
    emit('message:send', {'chatId': chatId, 'text': text, 'type': type,
        'replyToId': replyToId, 'mediaUrl': mediaUrl, 'fileName': fileName, 'mediaSize': mediaSize}, ack: onAck);
  }
  void editMessage(String id, String text) => emit('message:edit', {'messageId': id, 'text': text});
  void deleteMessage(String id, {bool forAll = false}) => emit('message:delete', {'messageId': id, 'forAll': forAll});
  void markRead(String chatId, String msgId) => emit('message:read', {'chatId': chatId, 'messageId': msgId});
  void startTyping(String chatId) => emit('typing:start', {'chatId': chatId});
  void stopTyping(String chatId) => emit('typing:stop', {'chatId': chatId});
  void addReaction(String msgId, String emoji) => emit('reaction:add', {'messageId': msgId, 'emoji': emoji});
  void removeReaction(String msgId, String emoji) => emit('reaction:remove', {'messageId': msgId, 'emoji': emoji});
  void initiateCall({required String targetUserId, required String type, String? chatId, Function(dynamic)? onAck}) =>
      emit('call:initiate', {'targetUserId': targetUserId, 'type': type, 'chatId': chatId}, ack: onAck);
  void answerCall(String id) => emit('call:answer', {'callId': id});
  void declineCall(String id) => emit('call:decline', {'callId': id});
  void endCall(String id) => emit('call:end', {'callId': id});
  void sendOffer(String callId, String uid, dynamic offer) =>
      emit('webrtc:offer', {'callId': callId, 'targetUserId': uid, 'offer': offer});
  void sendAnswer(String callId, String uid, dynamic answer) =>
      emit('webrtc:answer', {'callId': callId, 'targetUserId': uid, 'answer': answer});
  void sendIce(String callId, String uid, dynamic c) =>
      emit('webrtc:ice-candidate', {'callId': callId, 'targetUserId': uid, 'candidate': c});
}
