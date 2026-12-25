import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/auth/session_storage.dart';
import '../../support/memory_secure_key_value_store.dart';

void main() {
  test('restores session and debug credentials from secure storage', () async {
    final backend = MemorySecureKeyValueStore();
    final firstStorage = SessionStorage(backend: backend);
    await firstStorage.writeSession(
      'access-token',
      refreshToken: 'refresh-token',
    );
    const credentials = DebugAccountCredentials(
      handle: '@amir_dev_123456789abc',
      password: 'a-secure-test-password',
    );
    await firstStorage.writeDebugAccountCredentials(credentials);

    final restartedStorage = SessionStorage(backend: backend);
    expect(await restartedStorage.readToken(), 'access-token');
    expect(await restartedStorage.readRefreshToken(), 'refresh-token');
    final restoredCredentials = await restartedStorage
        .readDebugAccountCredentials();
    expect(restoredCredentials?.handle, credentials.handle);
    expect(restoredCredentials?.password, credentials.password);

    await restartedStorage.clear();
    expect(await restartedStorage.readToken(), isNull);
    expect(
      (await restartedStorage.readDebugAccountCredentials())?.handle,
      credentials.handle,
    );
  });

  test('debug account credentials satisfy the API input constraints', () {
    final first = DebugAccountCredentials.generate();
    final second = DebugAccountCredentials.generate();

    expect(RegExp(r'^@[a-zA-Z0-9_.-]{2,30}$').hasMatch(first.handle), isTrue);
    expect(first.password.length, inInclusiveRange(8, 256));
    expect(first.handle, isNot(second.handle));
    expect(first.password, isNot(second.password));
  });

  test('blocked user IDs persist and can be removed', () async {
    final backend = MemorySecureKeyValueStore();
    final firstStorage = SessionStorage(backend: backend);
    await firstStorage.addBlockedUserId('user-123');
    await firstStorage.addBlockedUserId(' user-123 ');

    final restartedStorage = SessionStorage(backend: backend);
    expect(await restartedStorage.readBlockedUserIds(), ['user-123']);
    await restartedStorage.removeBlockedUserId('user-123');
    expect(await restartedStorage.readBlockedUserIds(), isEmpty);
  });
}
