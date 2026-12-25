import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/design_tokens.dart';
import 'features/rooms/data/livekit_client_initializer.dart';
import 'features/rooms/data/room_voice_client.dart';
import 'features/rooms/data/room_voice_livekit_transport.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  RoomVoiceTransportRegistry.register(LiveKitRoomVoiceTransport.new);
  runApp(const AmirChatBootstrap());
}

class AmirChatBootstrap extends StatefulWidget {
  const AmirChatBootstrap({
    super.key,
    Future<void> Function()? initializeLiveKit,
  }) : initializeLiveKit = initializeLiveKit ?? initializeLiveKitClient;

  final Future<void> Function() initializeLiveKit;

  @override
  State<AmirChatBootstrap> createState() => _AmirChatBootstrapState();
}

class _AmirChatBootstrapState extends State<AmirChatBootstrap> {
  bool _ready = false;
  bool _initializing = false;
  Object? _startupError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initialize());
    });
  }

  Future<void> _initialize() async {
    if (_initializing) return;
    _initializing = true;
    try {
      await AppConfig.initialize().timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() {
        _startupError = null;
        _ready = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_initializeLiveKit());
      });
    } catch (error, stackTrace) {
      debugPrint('AMIR CHAT startup configuration failed: $error');
      debugPrintStack(
        label: 'Startup configuration stack',
        stackTrace: stackTrace,
      );
      if (mounted) setState(() => _startupError = error);
    } finally {
      _initializing = false;
    }
  }

  Future<void> _initializeLiveKit() async {
    try {
      await widget.initializeLiveKit().timeout(const Duration(seconds: 15));
    } catch (error, stackTrace) {
      debugPrint('AMIR CHAT LiveKit initialization failed: $error');
      debugPrintStack(
        label: 'LiveKit initialization stack',
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const ProviderScope(child: AmirChatApp());

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AmirSpace.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'AMIR CHAT',
                    style: TextStyle(
                      color: AmirColors.gold,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  if (_startupError == null)
                    const CircularProgressIndicator(color: AmirColors.gold)
                  else ...[
                    Text(
                      'Could not load saved server settings: $_startupError',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AmirColors.text),
                    ),
                    const SizedBox(height: AmirSpace.md),
                    FilledButton(
                      onPressed: _initializing
                          ? null
                          : () => unawaited(_initialize()),
                      child: const Text('Retry'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> initializeLiveKitClient() =>
    liveKitClientInitializer.initialize();
