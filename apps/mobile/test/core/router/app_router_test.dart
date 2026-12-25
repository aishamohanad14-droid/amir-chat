import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';

void main() {
  test('debug health route is omitted when diagnostics are disabled', () {
    expect(debugHealthRoutes(enabled: false), isEmpty);
    expect(debugHealthRoutes(enabled: true), hasLength(1));
  });
}
