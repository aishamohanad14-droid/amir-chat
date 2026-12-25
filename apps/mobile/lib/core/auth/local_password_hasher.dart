import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

class LocalPasswordHasher {
  static Future<Map<String, String>> create(String password) async {
    final random = Random.secure();
    final salt = base64Url.encode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final hash = await compute(_derivePasswordHash, {
      'password': password,
      'salt': salt,
    });
    return {'passwordSalt': salt, 'passwordHash': hash};
  }

  static Future<bool> verify(
    String password,
    String salt,
    String expectedHash,
  ) async {
    try {
      final actualHash = await compute(_derivePasswordHash, {
        'password': password,
        'salt': salt,
      });
      return _constantTimeEquals(actualHash, expectedHash);
    } on FormatException {
      return false;
    }
  }
}

String _derivePasswordHash(Map<String, String> input) {
  const iterations = 100000;
  final password = utf8.encode(input['password']!);
  final salt = base64Url.decode(input['salt']!);
  final hmac = Hmac(sha256, password);
  var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final result = Uint8List.fromList(u);
  for (var iteration = 1; iteration < iterations; iteration++) {
    u = hmac.convert(u).bytes;
    for (var index = 0; index < result.length; index++) {
      result[index] ^= u[index];
    }
  }
  return base64Url.encode(result);
}

bool _constantTimeEquals(String left, String right) {
  if (left.length != right.length) return false;
  var difference = 0;
  for (var index = 0; index < left.length; index++) {
    difference |= left.codeUnitAt(index) ^ right.codeUnitAt(index);
  }
  return difference == 0;
}
