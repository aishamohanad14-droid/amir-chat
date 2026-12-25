import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/auth/session_storage.dart';
import 'package:mobile/core/config/app_config.dart';
import 'support/memory_secure_key_value_store.dart';

void main() {
  late MemorySecureKeyValueStore storage;

  setUp(() async {
    storage = MemorySecureKeyValueStore();
    SessionStorage.setTestBackend(storage);
    await AppConfig.resetApiBaseUrl();
  });

  tearDown(() async {
    await AppConfig.resetApiBaseUrl();
    SessionStorage.setTestBackend(null);
  });

  test(
    'saved server URL is restored when app configuration initializes',
    () async {
      await AppConfig.saveApiBaseUrl('https://chat.example.test/');
      await AppConfig.initialize();

      expect(AppConfig.apiBaseUrl, 'https://chat.example.test');
    },
  );

  test('server URLs must be HTTP(S) origins without credentials or paths', () {
    expect(
      AppConfig.normalizeApiBaseUrl('http://192.168.1.16:3001/'),
      'http://192.168.1.16:3001',
    );
    expect(
      AppConfig.normalizeApiBaseUrl('https://amir-api.trycloudflare.com'),
      'https://amir-api.trycloudflare.com',
    );
    for (final invalidUrl in [
      'ftp://chat.example.test',
      'https://user:password@chat.example.test',
      'https://chat.example.test/api',
      'https://chat.example.test?token=secret',
    ]) {
      expect(
        () => AppConfig.normalizeApiBaseUrl(invalidUrl),
        throwsFormatException,
      );
    }
  });

  test('Socket.IO uses ws or wss for the configured API origin', () async {
    await AppConfig.saveApiBaseUrl('https://amir-api.trycloudflare.com');
    expect(
      AppConfig.socketIoNamespaceUrl('/rooms'),
      'wss://amir-api.trycloudflare.com/rooms',
    );

    await AppConfig.saveApiBaseUrl('http://192.168.1.16:3001');
    expect(
      AppConfig.socketIoNamespaceUrl('/chat'),
      'ws://192.168.1.16:3001/chat',
    );
  });
}
