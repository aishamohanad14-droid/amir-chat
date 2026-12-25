import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/auth/auth_token_interceptor.dart';
import 'package:mobile/core/auth/session_storage.dart';
import '../../support/fake_dio_adapter.dart';
import '../../support/memory_secure_key_value_store.dart';

void main() {
  late Dio dio;
  late FakeDioAdapter adapter;

  setUp(() async {
    final storage = SessionStorage(backend: MemorySecureKeyValueStore());
    await storage.writeSession('saved-access-token');
    adapter = FakeDioAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(AuthTokenInterceptor(dio, storage));
  });

  tearDown(() {
    dio.close(force: true);
  });

  test('adds the saved bearer token to API requests automatically', () async {
    adapter.enqueueResponse(statusCode: 200, body: '[]');

    await dio.get<List<dynamic>>('/api/rooms');

    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer saved-access-token',
    );
  });

  test(
    'does not attach the token to skipped or cross-origin requests',
    () async {
      adapter
        ..enqueueResponse(statusCode: 200, body: '{}')
        ..enqueueResponse(statusCode: 200, body: '{}');

      await dio.get<Map<String, dynamic>>(
        '/api/auth/login',
        options: Options(extra: {'skipAuth': true}),
      );
      await dio.get<Map<String, dynamic>>(
        'https://outside.example.test/api/data',
      );

      expect(adapter.requests, hasLength(2));
      expect(
        adapter.requests.every(
          (request) => !request.headers.containsKey('Authorization'),
        ),
        isTrue,
      );
    },
  );
}
