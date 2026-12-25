import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/diagnostics/data/api_liveness_probe.dart';
import 'package:mobile/features/diagnostics/presentation/health_diagnostic_page.dart';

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

  testWidgets('does not request until tapped and shows connected status', (
    tester,
  ) async {
    adapter.enqueueResponse(
      statusCode: 200,
      body: '{"status":"ok","timestamp":"2026-12-09T12:00:00.000Z"}',
    );

    await tester.pumpWidget(
      MaterialApp(home: HealthDiagnosticPage(probe: probe)),
    );
    expect(find.text('Not checked'), findsOneWidget);
    expect(adapter.requests, isEmpty);

    await tester.tap(find.text('Check API health'));
    await tester.pumpAndSettle();

    expect(find.text('Connected'), findsOneWidget);
    expect(adapter.requests, hasLength(1));
  });

  testWidgets('throttles repeated health requests', (tester) async {
    adapter.enqueueResponse(
      statusCode: 200,
      body: '{"status":"ok","timestamp":"2026-12-09T12:00:00.000Z"}',
    );

    await tester.pumpWidget(
      MaterialApp(home: HealthDiagnosticPage(probe: probe)),
    );
    await tester.tap(find.text('Check API health'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check API health'));
    await tester.pump();

    expect(adapter.requests, hasLength(1));
    expect(
      find.text('Wait a few seconds before checking again.'),
      findsOneWidget,
    );
  });

  testWidgets('shows a sanitized connection failure', (tester) async {
    adapter.enqueueFailure(
      (options) => DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'authorization=private-value',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: HealthDiagnosticPage(probe: probe)),
    );
    await tester.tap(find.text('Check API health'));
    await tester.pumpAndSettle();

    expect(find.text('Connection failed'), findsOneWidget);
    expect(find.textContaining('private-value'), findsNothing);
  });
}
