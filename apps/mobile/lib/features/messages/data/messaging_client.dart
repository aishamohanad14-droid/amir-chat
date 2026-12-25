import 'package:dio/dio.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../../../core/config/app_config.dart';
import '../../../core/data/dio_client.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.body,
    required this.createdAt,
    this.isLocal = false,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String body;
  final DateTime createdAt;
  final bool isLocal;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id']?.toString() ?? '',
    conversationId: json['conversationId']?.toString() ?? '',
    senderId: json['senderId']?.toString() ?? '',
    senderName:
        json['senderName']?.toString() ??
        json['senderHandle']?.toString() ??
        '',
    body: json['body']?.toString() ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
        DateTime.now(),
  );

  factory ChatMessage.local({
    required String body,
    required String senderName,
    required String conversationKey,
  }) => ChatMessage(
    id: 'local-${DateTime.now().microsecondsSinceEpoch}',
    conversationId: conversationKey,
    senderId: 'local',
    senderName: senderName,
    body: body,
    createdAt: DateTime.now(),
    isLocal: true,
  );
}

class ChatHistory {
  const ChatHistory({required this.messages, required this.isLocalFallback});

  final List<ChatMessage> messages;
  final bool isLocalFallback;
}

class MessagingClient {
  MessagingClient({
    required this.token,
    required this.conversation,
    this.roomId,
    this.peerId,
    Dio? dio,
  }) : _dio = dio ?? createApiClient();

  final String token;
  final ChatConversation conversation;
  final String? roomId;
  final String? peerId;
  final Dio _dio;

  socket_io.Socket? _socket;
  void Function(ChatMessage message)? _onMessage;
  void Function(bool connected)? _onConnectionChanged;
  void Function(String event, Map<String, dynamic> payload)? onRoomEvent;
  void Function(Map<String, dynamic> payload)? onPresenceChanged;
  bool _remoteAvailable = false;
  bool _allowsLocalFallback = true;
  final List<ChatMessage> _localMessages = [];

  bool get isLocalSession => token.startsWith('local-');
  bool get isSocketConnected => _socket?.connected == true;

  Future<ChatHistory> connect({
    required void Function(ChatMessage message) onMessage,
    required void Function(bool connected) onConnectionChanged,
  }) async {
    _onMessage = onMessage;
    _onConnectionChanged = onConnectionChanged;
    if (isLocalSession) {
      return ChatHistory(
        messages: List.unmodifiable(_localMessages),
        isLocalFallback: true,
      );
    }

    try {
      if (conversation == ChatConversation.direct) {
        final userId = peerId;
        if (userId == null || userId.isEmpty) {
          throw ArgumentError.value(userId, 'peerId');
        }
        await _dio.post<void>(
          '/api/messaging/direct/${Uri.encodeComponent(userId)}',
          options: _authorized,
        );
      }
      final response = await _dio.get<List<dynamic>>(
        _historyPath,
        options: _authorized,
      );
      final messages = (response.data ?? const [])
          .whereType<Map>()
          .map(
            (entry) => ChatMessage.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList();
      _remoteAvailable = true;
      _connectSocket();
      return ChatHistory(messages: messages, isLocalFallback: false);
    } on DioException catch (error) {
      if (!_isTransient(error)) {
        _allowsLocalFallback = false;
        rethrow;
      }
      _remoteAvailable = false;
      _onConnectionChanged?.call(false);
      return ChatHistory(
        messages: List.unmodifiable(_localMessages),
        isLocalFallback: true,
      );
    }
  }

  Future<ChatMessage> send({
    required String body,
    required String senderName,
  }) async {
    final trimmedBody = body.trim();
    if (trimmedBody.isEmpty || trimmedBody.length > 4000) {
      throw ArgumentError.value(body, 'body', 'Message must be 1–4000 chars');
    }
    if (!_remoteAvailable || isLocalSession) {
      if (!isLocalSession && !_allowsLocalFallback) {
        throw StateError('The server rejected this conversation');
      }
      return _saveLocally(trimmedBody, senderName);
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _historyPath,
        data: {'body': trimmedBody},
        options: _authorized,
      );
      final data = response.data;
      if (data == null) {
        throw const FormatException('The chat server returned no message');
      }
      return ChatMessage.fromJson(data);
    } on DioException catch (error) {
      if (!_isTransient(error)) rethrow;
      _remoteAvailable = false;
      _onConnectionChanged?.call(false);
      return _saveLocally(trimmedBody, senderName);
    }
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
    _onMessage = null;
    _onConnectionChanged = null;
  }

  bool rollDice() => _emitRoomTool('rollDice');

  bool rollLuckyNumber() => _emitRoomTool('rollLuckyNumber');

  bool _emitRoomTool(String event) {
    final socket = _socket;
    final currentRoomId = roomId;
    if (conversation != ChatConversation.room ||
        socket?.connected != true ||
        currentRoomId == null) {
      return false;
    }
    socket!.emit(event, {'roomId': currentRoomId});
    return true;
  }

  String get _historyPath => switch (conversation) {
    ChatConversation.support => '/api/messaging/support/messages',
    ChatConversation.room =>
      '/api/messaging/rooms/${Uri.encodeComponent(roomId ?? '')}/messages',
    ChatConversation.direct =>
      '/api/messaging/direct/${Uri.encodeComponent(peerId ?? '')}/messages',
  };

  Options get _authorized =>
      Options(headers: {'Authorization': 'Bearer $token'});

  void _connectSocket() {
    final socket = socket_io.io(
      AppConfig.socketIoNamespaceUrl('/chat'),
      socket_io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );
    _socket = socket
      ..onConnect((_) {
        if (conversation == ChatConversation.support) {
          socket.emit('joinSupport');
        } else if (conversation == ChatConversation.room) {
          socket.emit('joinRoom', {'roomId': roomId});
        } else {
          socket.emit('joinDirectConversation', {'userId': peerId});
        }
        _onConnectionChanged?.call(true);
      })
      ..onConnectError((_) => _onConnectionChanged?.call(false))
      ..onDisconnect((_) => _onConnectionChanged?.call(false))
      ..on('message', (dynamic payload) {
        if (payload is Map) {
          _onMessage?.call(
            ChatMessage.fromJson(Map<String, dynamic>.from(payload)),
          );
        }
      });
    if (conversation == ChatConversation.room) {
      for (final event in ['giftSent', 'diceRolled', 'luckyNumberRolled']) {
        socket.on(event, (dynamic payload) {
          if (payload is Map) {
            onRoomEvent?.call(event, Map<String, dynamic>.from(payload));
          }
        });
      }
    }
    socket.on('presenceUpdated', (dynamic payload) {
      if (payload is Map) {
        onPresenceChanged?.call(Map<String, dynamic>.from(payload));
      }
    });
    socket.connect();
  }

  ChatMessage _saveLocally(String body, String senderName) {
    final message = ChatMessage.local(
      body: body,
      senderName: senderName,
      conversationKey: conversation == ChatConversation.support
          ? 'support:local'
          : conversation == ChatConversation.room
          ? 'room:${roomId ?? ''}:local'
          : 'direct:${peerId ?? ''}:local',
    );
    _localMessages.add(message);
    return message;
  }

  bool _isTransient(DioException error) {
    final statusCode = error.response?.statusCode;
    return statusCode == null ||
        statusCode == 408 ||
        statusCode == 503 ||
        statusCode >= 500;
  }
}

enum ChatConversation { support, room, direct }
