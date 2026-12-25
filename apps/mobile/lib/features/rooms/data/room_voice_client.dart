import 'package:dio/dio.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../../../core/config/app_config.dart';
import '../../../core/data/dio_client.dart';
import '../../../core/auth/session_storage.dart';

String roomVoiceErrorMessage(Object error, {required bool isArabic}) {
  final statusCode = error is DioException ? error.response?.statusCode : null;
  final (english, arabic) = switch (statusCode) {
    401 => (
      'Your session expired. Sign in again to take a seat.',
      'انتهت جلستك. سجّل الدخول مجدداً للجلوس.',
    ),
    403 => (
      'You are not allowed to take a seat in this room.',
      'ليس لديك صلاحية للجلوس في هذه الغرفة.',
    ),
    404 => (
      'This room or seat could not be found. Reopen the room and try again.',
      'تعذر العثور على الغرفة أو المقعد. أعد فتح الغرفة وحاول مجدداً.',
    ),
    409 => (
      'That seat was just taken. Choose another seat.',
      'تم شغل هذا المقعد للتو. اختر مقعداً آخر.',
    ),
    _ => (
      'Could not join the seat. Check your connection and try again.',
      'تعذر الانضمام إلى المقعد. تحقق من الاتصال وحاول مجدداً.',
    ),
  };
  return isArabic ? arabic : english;
}

String roomVoiceConnectionErrorMessage(Object error, {required bool isArabic}) {
  final statusCode = error is DioException ? error.response?.statusCode : null;
  final (english, arabic) = switch (statusCode) {
    401 => (
      'Seat joined, but your session expired. Sign in again to connect audio.',
      'تم الانضمام إلى المقعد، لكن انتهت الجلسة. سجّل الدخول للاتصال بالصوت.',
    ),
    503 => (
      'Seat joined, but the voice service is unavailable. Try again shortly.',
      'تم الانضمام إلى المقعد، لكن خدمة الصوت غير متاحة. حاول بعد قليل.',
    ),
    _ => (
      'Seat joined, but audio could not connect. Retry the voice connection.',
      'تم الانضمام إلى المقعد، لكن تعذر الاتصال بالصوت. أعد محاولة الاتصال.',
    ),
  };
  return isArabic ? arabic : english;
}

enum RoomVoiceConnectionStatus {
  disconnected,
  connecting,
  reconnecting,
  connected,
  error,
}

class RoomVoiceDiagnostics {
  const RoomVoiceDiagnostics({
    this.connectionStatus = RoomVoiceConnectionStatus.disconnected,
    this.outgoingAudioTracks = 0,
    this.incomingAudioTracks = 0,
    this.error,
  });

  final RoomVoiceConnectionStatus connectionStatus;
  final int outgoingAudioTracks;
  final int incomingAudioTracks;
  final String? error;
}

String roomVoiceDiagnosticsSummary(
  RoomVoiceDiagnostics diagnostics, {
  required bool isArabic,
}) {
  final status = switch (diagnostics.connectionStatus) {
    RoomVoiceConnectionStatus.disconnected =>
      isArabic ? 'غير متصل' : 'Disconnected',
    RoomVoiceConnectionStatus.connecting =>
      isArabic ? 'جارٍ الاتصال' : 'Connecting',
    RoomVoiceConnectionStatus.reconnecting =>
      isArabic ? 'جارٍ إعادة الاتصال' : 'Reconnecting',
    RoomVoiceConnectionStatus.connected => isArabic ? 'متصل' : 'Connected',
    RoomVoiceConnectionStatus.error =>
      isArabic ? 'فشل الاتصال' : 'Connection failed',
  };
  final tracks = isArabic
      ? 'مسارات الصوت — صادر: ${diagnostics.outgoingAudioTracks}، وارد: ${diagnostics.incomingAudioTracks}'
      : 'Audio tracks — out: ${diagnostics.outgoingAudioTracks}, in: ${diagnostics.incomingAudioTracks}';
  return '$status · $tracks';
}

class RoomVoiceSeat {
  const RoomVoiceSeat({
    required this.roomId,
    required this.seatIndex,
    required this.userId,
    required this.isMuted,
    required this.handle,
    required this.displayName,
    required this.avatarUrl,
  });

  final String roomId;
  final int seatIndex;
  final String userId;
  final bool isMuted;
  final String? handle;
  final String displayName;
  final String? avatarUrl;

  factory RoomVoiceSeat.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : <String, dynamic>{};
    return RoomVoiceSeat(
      roomId: json['roomId']?.toString() ?? '',
      seatIndex: (json['seatIndex'] as num?)?.toInt() ?? -1,
      userId: json['userId']?.toString() ?? '',
      isMuted: json['isMuted'] == true,
      handle: user['handle']?.toString(),
      displayName: user['displayName']?.toString() ?? '',
      avatarUrl: user['avatarUrl']?.toString(),
    );
  }
}

abstract interface class RoomVoiceTransport {
  bool get isConnected;

  RoomVoiceDiagnostics get diagnostics;

  Future<void> connect(
    String url,
    String token, {
    required bool canPublish,
    void Function(RoomVoiceDiagnostics diagnostics)? onDiagnosticsChanged,
  });

  Future<void> disconnect();

  Future<void> dispose();
}

class RoomVoiceTransportRegistry {
  RoomVoiceTransportRegistry._();

  static RoomVoiceTransport Function()? _createTransport;

  static void register(RoomVoiceTransport Function() createTransport) {
    _createTransport = createTransport;
  }

  static RoomVoiceTransport create() =>
      _createTransport?.call() ?? _UnavailableRoomVoiceTransport();
}

class _UnavailableRoomVoiceTransport implements RoomVoiceTransport {
  @override
  bool get isConnected => false;

  @override
  RoomVoiceDiagnostics get diagnostics => const RoomVoiceDiagnostics();

  @override
  Future<void> connect(
    String url,
    String token, {
    required bool canPublish,
    void Function(RoomVoiceDiagnostics diagnostics)? onDiagnosticsChanged,
  }) {
    throw StateError('The LiveKit voice transport is not configured');
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> dispose() async {}
}

class RoomVoiceClient {
  RoomVoiceClient({Dio? dio, RoomVoiceTransport? transport})
    : _dio = dio ?? createApiClient(),
      _transport = transport ?? RoomVoiceTransportRegistry.create();

  final Dio _dio;
  final RoomVoiceTransport _transport;
  final List<RoomVoiceSeat> _seats = [];
  String? _token;
  String? _roomId;
  Map<String, dynamic>? room;
  socket_io.Socket? _socket;
  void Function(List<RoomVoiceSeat> seats)? onSeatsChanged;
  void Function(RoomVoiceDiagnostics diagnostics)? onDiagnosticsChanged;
  RoomVoiceDiagnostics _diagnostics = const RoomVoiceDiagnostics();

  List<RoomVoiceSeat> get seats => List.unmodifiable(_seats);
  bool get isConnected => _transport.isConnected;
  RoomVoiceDiagnostics get diagnostics => _diagnostics;

  Future<Map<String, dynamic>> initialize({
    required String token,
    required String roomId,
    required void Function(List<RoomVoiceSeat> seats) onSeatsChanged,
  }) async {
    _token = token;
    _roomId = roomId;
    this.onSeatsChanged = onSeatsChanged;
    final roomResponse = await _dio.get<Map<String, dynamic>>(
      '/api/rooms/${Uri.encodeComponent(roomId)}',
    );
    final seatResponse = await _dio.get<List<dynamic>>(
      '/api/rooms/${Uri.encodeComponent(roomId)}/seats',
    );
    room = roomResponse.data;
    _setSeats(seatResponse.data ?? const []);
    _token = await SessionStorage().readToken() ?? token;
    _connectSeatUpdates();
    return Map<String, dynamic>.from(room ?? const {});
  }

  Future<void> connectVoice() async {
    final roomId = _requireRoomId();
    await _disconnectLiveKit();
    _updateDiagnostics(
      const RoomVoiceDiagnostics(
        connectionStatus: RoomVoiceConnectionStatus.connecting,
      ),
    );
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/rooms/${Uri.encodeComponent(roomId)}/voice-token',
      );
      final data = response.data;
      final url = data?['url']?.toString();
      final token = data?['token']?.toString();
      if (url == null || token == null) {
        throw const FormatException('The API did not return a LiveKit token');
      }

      await _transport.connect(
        url,
        token,
        canPublish: data?['canPublish'] == true,
        onDiagnosticsChanged: _updateDiagnostics,
      );
    } catch (error) {
      await _transport.disconnect();
      _updateDiagnostics(
        RoomVoiceDiagnostics(
          connectionStatus: RoomVoiceConnectionStatus.error,
          error: error.toString(),
        ),
      );
      rethrow;
    }
  }

  Future<void> joinSeat(int seatIndex) async {
    final roomId = _requireRoomId();
    await _dio.post<void>(
      '/api/rooms/${Uri.encodeComponent(roomId)}/seats/$seatIndex/join',
    );
  }

  Future<void> refreshSeats() => _refreshSeats();

  Future<int?> joinFirstAvailableSeat(int seatCount) async {
    if (seatCount < 1) {
      throw const FormatException('Room seat capacity is unavailable');
    }

    for (var attempt = 0; attempt < seatCount; attempt++) {
      final occupiedSeats = _seats.map((seat) => seat.seatIndex).toSet();
      int? firstAvailableSeat;
      for (var seatIndex = 0; seatIndex < seatCount; seatIndex++) {
        if (!occupiedSeats.contains(seatIndex)) {
          firstAvailableSeat = seatIndex;
          break;
        }
      }
      if (firstAvailableSeat == null) return null;

      try {
        await joinSeat(firstAvailableSeat);
        return firstAvailableSeat;
      } on DioException catch (error) {
        if (error.response?.statusCode != 409) rethrow;
        await _refreshSeats();
      }
    }
    return null;
  }

  Future<void> leaveSeat() async {
    final roomId = _requireRoomId();
    await _dio.delete<void>(
      '/api/rooms/${Uri.encodeComponent(roomId)}/seats/leave',
    );
    await _refreshSeats();
    await connectVoice();
  }

  Future<void> setMuted(bool muted) async {
    final roomId = _requireRoomId();
    await _dio.patch<void>(
      '/api/rooms/${Uri.encodeComponent(roomId)}/seats/mute',
      data: {'muted': muted},
    );
    await _refreshSeats();
    await connectVoice();
  }

  Future<void> dispose() async {
    _socket?.dispose();
    _socket = null;
    await _disconnectLiveKit();
    await _transport.dispose();
    onSeatsChanged = null;
    onDiagnosticsChanged = null;
  }

  void _updateDiagnostics(RoomVoiceDiagnostics diagnostics) {
    _diagnostics = diagnostics;
    onDiagnosticsChanged?.call(diagnostics);
  }

  void _connectSeatUpdates() {
    final token = _token;
    final roomId = _roomId;
    if (token == null || roomId == null) return;

    final socket = socket_io.io(
      AppConfig.socketIoNamespaceUrl('/rooms'),
      socket_io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );
    _socket = socket
      ..onConnect((_) => socket.emit('joinRoom', {'roomId': roomId}))
      ..on('seatsUpdated', (dynamic payload) {
        if (payload is List) _setSeats(payload);
      });
    socket.connect();
  }

  Future<void> _refreshSeats() async {
    final roomId = _requireRoomId();
    final response = await _dio.get<List<dynamic>>(
      '/api/rooms/${Uri.encodeComponent(roomId)}/seats',
    );
    _setSeats(response.data ?? const []);
  }

  void _setSeats(List<dynamic> payload) {
    _seats
      ..clear()
      ..addAll(
        payload
            .whereType<Map>()
            .map(
              (seat) => RoomVoiceSeat.fromJson(Map<String, dynamic>.from(seat)),
            )
            .where((seat) => seat.seatIndex >= 0),
      );
    onSeatsChanged?.call(seats);
  }

  Future<void> _disconnectLiveKit() async {
    await _transport.disconnect();
  }

  String _requireRoomId() {
    final roomId = _roomId;
    if (roomId == null) {
      throw StateError('Room voice client is not initialized');
    }
    return roomId;
  }
}
