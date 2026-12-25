import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/features/messages/data/messaging_client.dart';
import '../../support/fake_dio_adapter.dart';

void main() {
  late FakeDioAdapter adapter;
  late Dio dio;

  setUp(() {
    adapter = FakeDioAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
  });

  tearDown(() {
    dio.close(force: true);
  });

  test(
    'uses local messaging after a transient history request failure',
    () async {
      adapter.enqueueFailure(
        (options) => DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        ),
      );
      final client = MessagingClient(
        token: 'remote-session-token',
        conversation: ChatConversation.support,
        dio: dio,
      );
      final connectionStates = <bool>[];

      final history = await client.connect(
        onMessage: (_) {},
        onConnectionChanged: connectionStates.add,
      );
      final message = await client.send(
        body: 'Saved locally',
        senderName: 'Test User',
      );

      expect(history.isLocalFallback, isTrue);
      expect(history.messages, isEmpty);
      expect(connectionStates, [false]);
      expect(message.isLocal, isTrue);
      expect(message.body, 'Saved locally');
      expect(adapter.requests, hasLength(1));
      client.dispose();
    },
  );

  test(
    'keeps local-only sessions offline and allows local message send',
    () async {
      final client = MessagingClient(
        token: 'local-session-token',
        conversation: ChatConversation.room,
        roomId: 'room-1',
        dio: dio,
      );

      final history = await client.connect(
        onMessage: (_) {},
        onConnectionChanged: (_) {},
      );
      final message = await client.send(
        body: 'Local only',
        senderName: 'Test User',
      );

      expect(history.isLocalFallback, isTrue);
      expect(message.isLocal, isTrue);
      expect(adapter.requests, isEmpty);
      client.dispose();
    },
  );

  test(
    'does not store a rejected server conversation as a local message',
    () async {
      adapter.enqueueFailure(
        (options) => DioException(
          requestOptions: options,
          response: Response(requestOptions: options, statusCode: 403),
          type: DioExceptionType.badResponse,
        ),
      );
      final client = MessagingClient(
        token: 'remote-session-token',
        conversation: ChatConversation.direct,
        peerId: 'not-a-friend',
        dio: dio,
      );

      await expectLater(
        client.connect(onMessage: (_) {}, onConnectionChanged: (_) {}),
        throwsA(isA<DioException>()),
      );
      await expectLater(
        client.send(body: 'Rejected', senderName: 'Test User'),
        throwsA(isA<StateError>()),
      );
      expect(adapter.requests, hasLength(1));
      client.dispose();
    },
  );
}
