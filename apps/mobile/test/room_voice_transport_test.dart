import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:mobile/features/rooms/data/room_voice_client.dart';

void main() {
  test('seat 404 errors are presented in Arabic without Dio details', () {
    final error = DioException(
      requestOptions: RequestOptions(path: '/api/rooms/missing/seats/0/join'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/rooms/missing/seats/0/join'),
        statusCode: 404,
      ),
    );

    final message = roomVoiceErrorMessage(error, isArabic: true);

    expect(message, contains('تعذر العثور'));
    expect(message, isNot(contains('DioException')));
  });

  test('seat conflicts prompt the user to choose another seat', () {
    final error = DioException(
      requestOptions: RequestOptions(path: '/api/rooms/room-1/seats/0/join'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/rooms/room-1/seats/0/join'),
        statusCode: 409,
      ),
    );

    expect(
      roomVoiceErrorMessage(error, isArabic: true),
      contains('اختر مقعداً آخر'),
    );
  });

  test('voice-token failures explain that the seat was already joined', () {
    final error = DioException(
      requestOptions: RequestOptions(path: '/api/rooms/room-1/voice-token'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/rooms/room-1/voice-token'),
        statusCode: 503,
      ),
    );

    final message = roomVoiceConnectionErrorMessage(error, isArabic: true);

    expect(message, contains('تم الانضمام إلى المقعد'));
    expect(message, contains('خدمة الصوت غير متاحة'));
    expect(message, isNot(contains('DioException')));
  });

  test(
    'voice diagnostics report connection and both audio-track directions',
    () {
      final summary = roomVoiceDiagnosticsSummary(
        const RoomVoiceDiagnostics(
          connectionStatus: RoomVoiceConnectionStatus.connected,
          outgoingAudioTracks: 1,
          incomingAudioTracks: 2,
        ),
        isArabic: true,
      );

      expect(summary, contains('متصل'));
      expect(summary, contains('صادر: 1'));
      expect(summary, contains('وارد: 2'));
    },
  );

  test('RoomVoiceClient accepts an isolated fake transport', () async {
    final transport = _FakeRoomVoiceTransport();
    final client = RoomVoiceClient(transport: transport);

    expect(client.isConnected, isFalse);
    transport.connected = true;
    expect(client.isConnected, isTrue);

    await client.dispose();
    expect(transport.disposed, isTrue);
    expect(transport.disconnected, isTrue);
  });
}

class _FakeRoomVoiceTransport implements RoomVoiceTransport {
  bool connected = false;
  bool disconnected = false;
  bool disposed = false;
  RoomVoiceDiagnostics _diagnostics = const RoomVoiceDiagnostics();

  @override
  bool get isConnected => connected;

  @override
  RoomVoiceDiagnostics get diagnostics => _diagnostics;

  @override
  Future<void> connect(
    String url,
    String token, {
    required bool canPublish,
    void Function(RoomVoiceDiagnostics diagnostics)? onDiagnosticsChanged,
  }) async {
    connected = true;
    _diagnostics = const RoomVoiceDiagnostics(
      connectionStatus: RoomVoiceConnectionStatus.connected,
    );
    onDiagnosticsChanged?.call(_diagnostics);
  }

  @override
  Future<void> disconnect() async {
    disconnected = true;
    connected = false;
    _diagnostics = const RoomVoiceDiagnostics();
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}
