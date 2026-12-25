import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/auth/local_password_hasher.dart';

void main() {
  test(
    'uses salted password hashes and verifies the correct password only',
    () async {
      const password = 'correct-horse-battery';
      final first = await LocalPasswordHasher.create(password);
      final second = await LocalPasswordHasher.create(password);

      expect(first['passwordHash'], isNot(password));
      expect(first['passwordSalt'], isNot(second['passwordSalt']));
      expect(
        await LocalPasswordHasher.verify(
          password,
          first['passwordSalt']!,
          first['passwordHash']!,
        ),
        isTrue,
      );
      expect(
        await LocalPasswordHasher.verify(
          'wrong-password',
          first['passwordSalt']!,
          first['passwordHash']!,
        ),
        isFalse,
      );
    },
  );
}
