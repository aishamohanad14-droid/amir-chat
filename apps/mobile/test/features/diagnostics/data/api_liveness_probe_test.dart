import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/diagnostics/data/api_liveness_probe.dart';

import '../../../support/fake_dio_adapter.dart';

void main() {
  late FakeDioAdapter adapter;
  late Dio dio;
  late ApiLivenessProbe probe;

  setUp(() {
    adapter = FakeDioAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'))
      ..httpClientAdapter = adapter;
    probe = ApiLivenessProbe(dio: dio);
  });

  tearDown(() {
    probe.dispose();
    dio.close(force: true);
  });

  test('accepts a valid API liveness response', () {
    expect(
      parseLivenessResponse(
        '{"status":"ok","timestamp":"2026-12-09T12:00:00.000Z"}',
      ),
      ApiLivenessStatus.connected,
    );
  });

  test('rejects malformed or unexpected liveness responses', () {
    expect(
      parseLivenessResponse('{invalid'),
      ApiLivenessStatus.invalidResponse,
    );
    expect(
      parseLivenessResponse('{"status":"degraded","timestamp":"not-a-date"}'),
      ApiLivenessStatus.invalidResponse,
    );
    expect(parseLivenessResponse('[]'), ApiLivenessStatus.invalidResponse);
  });

  test(
    'requests only the liveness endpoint and reports valid response',
    () async {
      adapter.enqueueResponse(
        statusCode: 200,
        body: '{"status":"ok","timestamp":"2026-12-09T12:00:00.000Z"}',
      );

      expect(await probe.check(), ApiLivenessStatus.connected);
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.path, '/api/liveness');
    },
  );

  test(
    'classifies connection failures without exposing error details',
    () async {
      adapter.enqueueFailure(
        (options) => DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: 'authorization=do-not-display',
        ),
      );

      expect(await probe.check(), ApiLivenessStatus.connectionFailed);
    },
  );

  test('classifies timeouts and HTTP errors', () async {
    adapter
      ..enqueueFailure(
        (options) => DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
          message: 'private timeout details',
        ),
      )
      ..enqueueResponse(statusCode: 503, body: '{"status":"degraded"}');

    expect(await probe.check(), ApiLivenessStatus.timeout);
    expect(await probe.check(), ApiLivenessStatus.invalidResponse);
  });
}
