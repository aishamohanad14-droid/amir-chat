import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/rooms/data/livekit_client_initializer.dart';

void main() {
  test(
    'concurrent and repeated calls initialize the client only once',
    () async {
      final initialized = Completer<void>();
      var calls = 0;
      final initializer = LiveKitClientInitializer(() {
        calls++;
        return initialized.future;
      });

      final first = initializer.initialize();
      final concurrent = initializer.initialize();
      initialized.complete();
      await Future.wait([first, concurrent]);
      await initializer.initialize();

      expect(calls, 1);
    },
  );

  test('a failed initialization can be retried', () async {
    var calls = 0;
    final initializer = LiveKitClientInitializer(() async {
      calls++;
      if (calls == 1) throw StateError('initialization failed');
    });

    await expectLater(initializer.initialize(), throwsStateError);
    await initializer.initialize();

    expect(calls, 2);
  });
}
