import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/chat_message.dart';

class TypingEvent {
  final String groupId;
  final String userId;
  final String? name;
  final bool typing;
  TypingEvent(this.groupId, this.userId, this.name, this.typing);
}

class ReadEvent {
  final String groupId;
  final String userId;
  final DateTime lastReadAt;
  ReadEvent(this.groupId, this.userId, this.lastReadAt);
}

class PresenceEvent {
  final String userId;
  final bool online;
  final DateTime? lastSeenAt;
  PresenceEvent(this.userId, this.online, this.lastSeenAt);
}

/// Single shared Socket.io connection for real-time chat: new messages,
/// typing indicators, read receipts and presence. REST stays the source of
/// truth for history; the socket only carries live updates.
class ChatSocket {
  final TokenStorage tokens;
  io.Socket? _socket;
  final _messages = StreamController<ChatMessage>.broadcast();
  final _typing = StreamController<TypingEvent>.broadcast();
  final _reads = StreamController<ReadEvent>.broadcast();
  final _presence = StreamController<PresenceEvent>.broadcast();
  final Set<String> _joined = {};

  ChatSocket(this.tokens);

  Stream<ChatMessage> get messages => _messages.stream;
  Stream<TypingEvent> get typingEvents => _typing.stream;
  Stream<ReadEvent> get readEvents => _reads.stream;
  Stream<PresenceEvent> get presenceEvents => _presence.stream;
  bool get connected => _socket?.connected ?? false;

  Future<void> connect() async {
    if (_socket != null) return;
    final socket = io.io(
      ApiConstants.baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .disableAutoConnect()
          .enableReconnection()
          // Auth as a FUNCTION so every (re)connect reads the CURRENT access
          // token. A static token expires (15m) and then every reconnect —
          // e.g. after a server restart — is rejected forever, silently
          // killing realtime until the app restarts.
          .setAuthFn((callback) {
            tokens.getAccess().then((t) => callback({'token': t ?? ''}));
          })
          .build(),
    );

    socket.onConnect((_) {
      // ignore: avoid_print
      print('[chat-socket] connected ✓  joining: $_joined');
      for (final g in _joined) {
        socket.emit('group:join', g);
      }
    });
    socket.onConnectError((e) {
      // ignore: avoid_print
      print('[chat-socket] connect_error: $e');
    });
    socket.onError((e) {
      // ignore: avoid_print
      print('[chat-socket] error: $e');
    });
    socket.onDisconnect((_) {
      // ignore: avoid_print
      print('[chat-socket] disconnected');
    });

    socket.on('message:new', (data) {
      // ignore: avoid_print
      print('[chat-socket] message:new received');
      try {
        _messages.add(
          ChatMessage.fromJson(Map<String, dynamic>.from(data as Map)),
        );
      } catch (e) {
        // ignore: avoid_print
        print('[chat-socket] message parse error: $e');
      }
    });

    socket.on('typing', (data) {
      try {
        final m = Map<String, dynamic>.from(data as Map);
        _typing.add(TypingEvent(
          m['groupId'] as String,
          m['userId'] as String,
          m['name'] as String?,
          m['typing'] as bool? ?? false,
        ));
      } catch (_) {/* ignore */}
    });

    socket.on('group:read', (data) {
      try {
        final m = Map<String, dynamic>.from(data as Map);
        _reads.add(ReadEvent(
          m['groupId'] as String,
          m['userId'] as String,
          DateTime.parse(m['lastReadAt'] as String).toLocal(),
        ));
      } catch (_) {/* ignore */}
    });

    socket.on('presence', (data) {
      try {
        final m = Map<String, dynamic>.from(data as Map);
        _presence.add(PresenceEvent(
          m['userId'] as String,
          m['online'] as bool? ?? false,
          m['lastSeenAt'] != null
              ? DateTime.parse(m['lastSeenAt'] as String).toLocal()
              : null,
        ));
      } catch (_) {/* ignore */}
    });

    socket.connect();
    _socket = socket;
  }

  void joinGroup(String groupId) {
    _joined.add(groupId);
    _socket?.emit('group:join', groupId);
  }

  void leaveGroup(String groupId) {
    _joined.remove(groupId);
    _socket?.emit('group:leave', groupId);
  }

  void sendTyping(String groupId, bool typing) {
    _socket?.emit(typing ? 'typing:start' : 'typing:stop', groupId);
  }

  void sendRead(String groupId) {
    _socket?.emit('group:read', groupId);
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
    _messages.close();
    _typing.close();
    _reads.close();
    _presence.close();
  }
}
