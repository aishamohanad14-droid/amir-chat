import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fake_dio_adapter.dart';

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
    'returns successful and empty JSON responses without networking',
    () async {
      adapter
        ..enqueueResponse(statusCode: 200, body: '{"id":"test-room"}')
        ..enqueueResponse(statusCode: 200, body: '[]');

      final success = await dio.get<Map<String, dynamic>>('/rooms');
      final empty = await dio.get<List<dynamic>>('/rooms/empty');

      expect(success.data, {'id': 'test-room'});
      expect(empty.data, isEmpty);
      expect(adapter.requests, hasLength(2));
    },
  );

  test('simulates unauthorized and server-error statuses', () async {
    adapter
      ..enqueueResponse(statusCode: 401, body: '{"statusCode":401}')
      ..enqueueResponse(statusCode: 500, body: '{"statusCode":500}');

    await expectLater(
      dio.get<Map<String, dynamic>>('/private'),
      throwsA(
        isA<DioException>().having(
          (error) => error.response?.statusCode,
          'status code',
          401,
        ),
      ),
    );
    await expectLater(
      dio.get<Map<String, dynamic>>('/failure'),
      throwsA(
        isA<DioException>().having(
          (error) => error.response?.statusCode,
          'status code',
          500,
        ),
      ),
    );
  });

  test('simulates timeout and malformed JSON failures', () async {
    adapter
      ..enqueueFailure(
        (options) => DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
        ),
      )
      ..enqueueResponse(statusCode: 200, body: '{malformed');

    await expectLater(
      dio.get('/timeout'),
      throwsA(
        isA<DioException>().having(
          (error) => error.type,
          'type',
          DioExceptionType.connectionTimeout,
        ),
      ),
    );
    await expectLater(
      dio.get<Map<String, dynamic>>('/malformed'),
      throwsA(isA<DioException>()),
    );
  });

  test('supports retrying after a transport failure', () async {
    adapter
      ..enqueueFailure(
        (options) => DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        ),
      )
      ..enqueueResponse(statusCode: 200, body: '{"id":"retried"}');

    await expectLater(dio.get('/retry'), throwsA(isA<DioException>()));
    final retried = await dio.get<Map<String, dynamic>>('/retry');

    expect(retried.data, {'id': 'retried'});
    expect(adapter.requests, hasLength(2));
  });
}
