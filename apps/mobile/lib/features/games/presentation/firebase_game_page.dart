import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/auth/auth_api.dart';
import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';

class FirebaseGamePage extends StatefulWidget {
  const FirebaseGamePage({
    required this.roomId,
    required this.assetPath,
    required this.title,
    this.fullScreen = false,
    super.key,
  });

  final String roomId;
  final String assetPath;
  final String title;
  final bool fullScreen;

  @override
  State<FirebaseGamePage> createState() => _FirebaseGamePageState();
}

class _FirebaseGamePageState extends State<FirebaseGamePage> {
  static const _gameChannel = MethodChannel('com.amirchat.mobile/liar-game');
  static const _accountsPath =
      '/data/user/0/com.amirchat.mobile/files/amir_chat_accounts.json';
  static const _firebaseConfig = {
    'apiKey': String.fromEnvironment(
      'FIREBASE_API_KEY',
      defaultValue: 'AIzaSyBgPdt1KTP-AockVuTpPcdGB6x5-MXSCfY',
    ),
    'authDomain': String.fromEnvironment(
      'FIREBASE_AUTH_DOMAIN',
      defaultValue: 'amir-chat-games-2026-12-14.firebaseapp.com',
    ),
    'databaseURL': String.fromEnvironment(
      'FIREBASE_DATABASE_URL',
      defaultValue:
          'https://amir-chat-games-2026-12-14-default-rtdb.europe-west1.firebasedatabase.app',
    ),
    'projectId': String.fromEnvironment(
      'FIREBASE_PROJECT_ID',
      defaultValue: 'amir-chat-games-2026-12-14',
    ),
    'appId': String.fromEnvironment(
      'FIREBASE_APP_ID',
      defaultValue: '1:1062986610306:web:84b05b2df227a39d86a69b',
    ),
  };

  bool _loading = true;
  String? _error;
  String? _lastEndKey;
  String? _html;
  String? _baseUrl;

  @override
  void initState() {
    super.initState();
    _gameChannel.setMethodCallHandler((call) async {
      if (call.method == 'gameMessage' && call.arguments is String) {
        _handleBridgePayload(call.arguments as String);
      }
    });
    _prepareGame();
  }

  Future<void> _prepareGame() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      _setError('الألعاب المضمنة متاحة حالياً على Android فقط.');
      return;
    }
    if (widget.roomId.trim().isEmpty) {
      _setError('افتح اللعبة من داخل غرفة صوتية أولاً.');
      return;
    }

    try {
      final identity = await _loadIdentity();
      if (identity == null || !mounted) return;
      final html = await rootBundle.loadString(widget.assetPath);
      final config = Map<String, String>.from(_firebaseConfig)
        ..removeWhere((_, value) => value.isEmpty);
      final pageUri = Uri.https('localhost', '/', {
        'roomId': widget.roomId,
        'userId': identity.id,
        'userName': identity.name,
        'avatar': identity.avatar,
        'firebaseConfig': jsonEncode(config),
      });
      if (!mounted) return;
      setState(() {
        _html = html;
        _baseUrl = pageUri.toString();
        _loading = false;
      });
    } on DioException {
      _setError('تعذر التحقق من الحساب. سجّل الدخول مجدداً ثم حاول مرة أخرى.');
    } on FileSystemException {
      _setError('تعذر قراءة بيانات الحساب من الجهاز.');
    } on FormatException {
      _setError('تعذر قراءة بيانات الحساب؛ تحقق من بيانات الملف الشخصي.');
    } on PlatformException {
      _setError('تعذر فتح صفحة اللعبة داخل التطبيق.');
    }
  }

  Future<_GameIdentity?> _loadIdentity() async {
    final token = await SessionStorage().readToken();
    if (token == null || token.isEmpty) {
      _setError('سجّل الدخول قبل الانضمام إلى اللعبة.');
      return null;
    }

    if (token.startsWith('local-')) {
      final handle = utf8.decode(
        base64Url.decode(token.substring('local-'.length)),
      );
      final file = File(_accountsPath);
      if (!await file.exists()) {
        return _GameIdentity(id: handle, name: handle, avatar: '');
      }
      final accounts =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final account = accounts[handle];
      if (account is! Map) {
        return _GameIdentity(id: handle, name: handle, avatar: '');
      }
      return _GameIdentity(
        id: handle,
        name: account['displayName']?.toString() ?? handle,
        avatar: account['avatarDataUrl']?.toString() ?? '',
      );
    }

    final response = await AuthApi(createApiClient()).me(token);
    final value = response['user'];
    final user = value is Map ? Map<String, dynamic>.from(value) : response;
    final id = user['id']?.toString() ?? user['handle']?.toString();
    if (id == null || id.isEmpty) {
      _setError('لم يرجع الحساب معرف لاعب صالحاً.');
      return null;
    }
    return _GameIdentity(
      id: id,
      name: user['displayName']?.toString() ?? user['name']?.toString() ?? id,
      avatar: user['avatarUrl']?.toString() ?? '',
    );
  }

  void _handleBridgePayload(String message) {
    try {
      final payload = jsonDecode(message);
      if (payload is! Map || payload['type'] != 'gameEnd') return;
      final winnerId = payload['winnerId']?.toString();
      final roundId = payload['roundId']?.toString();
      if (winnerId == null) return;
      final endKey = '$roundId:$winnerId';
      if (endKey == _lastEndKey) return;
      _lastEndKey = endKey;
      final label = winnerId == 'citizens'
          ? 'فاز فريق المواطنين'
          : winnerId == 'mafia'
          ? 'فاز فريق المافيا'
          : winnerId == 'draw'
          ? 'انتهت الجولة دون إجابة صحيحة'
          : 'معرف الفائز: $winnerId';
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(label)));
    } on FormatException {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('وصلت نتيجة لعبة غير صالحة.')),
      );
    }
  }

  @override
  void dispose() {
    _gameChannel.setMethodCallHandler(null);
    super.dispose();
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.fullScreen
          ? const Color(0xFF141418)
          : Colors.black54,
      body: Align(
        alignment: widget.fullScreen
            ? Alignment.center
            : Alignment.bottomCenter,
        child: FractionallySizedBox(
          heightFactor: widget.fullScreen ? 1 : .75,
          widthFactor: 1,
          child: Material(
            color: const Color(0xFF141418),
            borderRadius: widget.fullScreen
                ? BorderRadius.zero
                : const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              top: widget.fullScreen,
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Expanded(
                    child: _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ),
                          )
                        : Stack(
                            children: [
                              if (_html != null && _baseUrl != null)
                                AndroidView(
                                  viewType: 'com.amirchat.mobile/liar-webview',
                                  creationParams: {
                                    'html': _html,
                                    'baseUrl': _baseUrl,
                                  },
                                  creationParamsCodec:
                                      const StandardMessageCodec(),
                                ),
                              if (_loading)
                                const Positioned.fill(
                                  child: ColoredBox(
                                    color: Color(0xFF141418),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameIdentity {
  const _GameIdentity({
    required this.id,
    required this.name,
    required this.avatar,
  });

  final String id;
  final String name;
  final String avatar;
}
