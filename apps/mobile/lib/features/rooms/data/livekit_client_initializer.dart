import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart' as livekit;

class LiveKitClientInitializer {
  LiveKitClientInitializer(this._initializeClient);

  final Future<void> Function() _initializeClient;
  Future<void>? _initialization;

  Future<void> initialize() {
    final initialization = _initialization;
    if (initialization != null) return initialization;

    late final Future<void> attempt;
    attempt = _initializeClient().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      if (identical(_initialization, attempt)) _initialization = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
    _initialization = attempt;
    return attempt;
  }
}

final liveKitClientInitializer = LiveKitClientInitializer(() async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  await livekit.LiveKitClient.initialize();
});
