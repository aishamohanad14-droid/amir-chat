import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

class SessionStorage {
  SessionStorage({SecureKeyValueStore? backend})
    : _backend = backend ?? _testBackend ?? _secureKeyValueStore;

  static const _sessionKey = 'auth_session';
  static const _debugAccountKey = 'debug_account_credentials';
  static const _apiBaseUrlKey = 'api_base_url';
  static const _blockedUsersKey = 'blocked_user_ids';
  static const _secureKeyValueStore = _FlutterSecureKeyValueStore();
  static int _version = 0;
  static SecureKeyValueStore? _testBackend;

  final SecureKeyValueStore _backend;

  int get version => _version;

  static void setTestBackend(SecureKeyValueStore? backend) {
    _testBackend = backend;
  }

  Future<String?> readToken() async => (await _readSession())?['accessToken'];

  Future<String?> readRefreshToken() async =>
      (await _readSession())?['refreshToken'];

  Future<void> writeToken(String token) => writeSession(token);

  Future<void> writeSession(String token, {String? refreshToken}) async {
    if (token.isEmpty) throw ArgumentError.value(token, 'token');
    final session = <String, String>{'accessToken': token};
    if (refreshToken != null) session['refreshToken'] = refreshToken;
    await _backend.write(_sessionKey, jsonEncode(session));
    _version++;
  }

  Future<void> clear() async {
    await _backend.delete(_sessionKey);
    _version++;
  }

  Future<DebugAccountCredentials?> readDebugAccountCredentials() async {
    final value = await _backend.read(_debugAccountKey);
    if (value == null) return null;
    final decoded = jsonDecode(value);
    if (decoded is! Map ||
        decoded['handle'] is! String ||
        decoded['password'] is! String) {
      throw const FormatException('Stored debug account is invalid');
    }
    return DebugAccountCredentials(
      handle: decoded['handle'] as String,
      password: decoded['password'] as String,
    );
  }

  Future<void> writeDebugAccountCredentials(
    DebugAccountCredentials credentials,
  ) async {
    await _backend.write(
      _debugAccountKey,
      jsonEncode({
        'handle': credentials.handle,
        'password': credentials.password,
      }),
    );
  }

  Future<String?> readApiBaseUrl() => _backend.read(_apiBaseUrlKey);

  Future<void> writeApiBaseUrl(String apiBaseUrl) =>
      _backend.write(_apiBaseUrlKey, apiBaseUrl);

  Future<void> clearApiBaseUrl() => _backend.delete(_apiBaseUrlKey);

  Future<List<String>> readBlockedUserIds() async {
    final value = await _backend.read(_blockedUsersKey);
    if (value == null) return const [];
    final decoded = jsonDecode(value);
    if (decoded is! List || decoded.any((item) => item is! String)) {
      throw const FormatException('Stored blocked user list is invalid');
    }
    return decoded.cast<String>();
  }

  Future<void> addBlockedUserId(String userId) async {
    final normalized = userId.trim();
    if (normalized.isEmpty) throw ArgumentError.value(userId, 'userId');
    final ids = await readBlockedUserIds();
    if (ids.contains(normalized)) return;
    await _backend.write(_blockedUsersKey, jsonEncode([...ids, normalized]));
  }

  Future<void> removeBlockedUserId(String userId) async {
    final ids = await readBlockedUserIds();
    ids.remove(userId);
    await _backend.write(_blockedUsersKey, jsonEncode(ids));
  }

  Future<Map<String, String>?> _readSession() async {
    final value = await _backend.read(_sessionKey);
    if (value == null) return null;
    final decoded = jsonDecode(value);
    if (decoded is! Map || decoded['accessToken'] is! String) {
      throw const FormatException('Stored authentication session is invalid');
    }
    final session = <String, String>{
      'accessToken': decoded['accessToken'] as String,
    };
    final refreshToken = decoded['refreshToken'];
    if (refreshToken is String) session['refreshToken'] = refreshToken;
    return session;
  }
}

class DebugAccountCredentials {
  const DebugAccountCredentials({required this.handle, required this.password});

  factory DebugAccountCredentials.generate() {
    final random = Random.secure();
    final suffix = List.generate(
      12,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    final password = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return DebugAccountCredentials(
      handle: '@amir_dev_$suffix',
      password: password,
    );
  }

  final String handle;
  final String password;
}

class _FlutterSecureKeyValueStore implements SecureKeyValueStore {
  const _FlutterSecureKeyValueStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
