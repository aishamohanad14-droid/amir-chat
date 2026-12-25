import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/auth/session_storage.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('draws a startup screen before secure settings load', (
    tester,
  ) async {
    final storage = _DelayedApiSettingsStorage();
    SessionStorage.setTestBackend(storage);
    addTearDown(() => SessionStorage.setTestBackend(null));

    await tester.pumpWidget(AmirChatBootstrap(initializeLiveKit: () async {}));
    await tester.pump();

    expect(find.text('AMIR CHAT'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    storage.apiBaseUrl.complete(null);
    await tester.pumpAndSettle();

    expect(find.byType(AmirChatBootstrap), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}

class _DelayedApiSettingsStorage implements SecureKeyValueStore {
  final Completer<String?> apiBaseUrl = Completer<String?>();

  @override
  Future<String?> read(String key) {
    if (key == 'api_base_url') return apiBaseUrl.future;
    return Future<String?>.value(null);
  }

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}
