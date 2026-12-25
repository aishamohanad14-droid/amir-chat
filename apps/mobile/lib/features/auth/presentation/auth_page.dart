import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/auth/auth_api.dart';
import '../../../core/auth/session_storage.dart';
import '../../../core/data/dio_client.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/design_tokens.dart';

const _googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
const _googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _handle = TextEditingController();
  final _displayName = TextEditingController();
  final _password = TextEditingController();
  final _storage = SessionStorage();
  late AuthApi _api = AuthApi(createApiClient());
  bool _register = false;
  bool _loading = false;
  String? _error;

  String _localizedError(AppStrings strings, String error) {
    switch (error) {
      case 'Handle or password is invalid':
        return strings.authInvalidHandle;
      case 'Handle is already taken':
        return strings.authHandleTaken;
      case 'Invalid handle or password':
        return strings.authInvalidCredentials;
      case 'Google sign-in failed':
        return strings.googleSignInFailed;
      case 'Google account selection is unavailable':
        return strings.googleSignInUnavailable;
      case 'Google sign-in is not configured on the server':
        return strings.text(
          'Google sign-in is not configured on the server.',
          'تسجيل الدخول عبر Google غير مضبوط على الخادم.',
        );
      case 'Unable to reach the server':
        return strings.authServerUnavailable;
      default:
        return error;
    }
  }

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final token = await _storage.readToken();
      if (token == null || !mounted) return;
      await _api.me(token);
      if (mounted) context.go('/home');
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) await _storage.clear();
      if (mounted && error.response?.statusCode != 401) {
        setState(() => _error = AppStrings.of(context).authServerUnavailable);
      }
    } on FormatException {
      if (mounted) {
        setState(() {
          _error = AppStrings.of(context).text(
            'The saved sign-in session is invalid. Sign in again.',
            'جلسة الدخول المحفوظة غير صالحة. سجّل الدخول مجدداً.',
          );
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(() {
          _error = AppStrings.of(context).text(
            'Could not access secure sign-in storage.',
            'تعذر الوصول إلى التخزين الآمن لبيانات الدخول.',
          );
        });
      }
    }
  }

  Future<void> _storeSession(Map<String, dynamic> data) async {
    final accessToken = data['accessToken'] ?? data['token'];
    if (accessToken is! String) {
      throw const FormatException(
        'Authentication response has no access token',
      );
    }
    final refreshToken = data['refreshToken'];
    await _storage.writeSession(
      accessToken,
      refreshToken: refreshToken is String ? refreshToken : null,
    );
  }

  @override
  void dispose() {
    _handle.dispose();
    _displayName.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _googleSignIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final serverClientId = _googleServerClientId.trim();
      if (serverClientId.isEmpty) {
        throw const FormatException(
          'Google sign-in is not configured for this app build',
        );
      }
      final googleSignIn = GoogleSignIn(
        clientId:
            defaultTargetPlatform == TargetPlatform.iOS &&
                _googleIosClientId.trim().isNotEmpty
            ? _googleIosClientId.trim()
            : null,
        serverClientId: serverClientId,
        scopes: const ['email'],
      );
      final account = await googleSignIn.signIn();
      if (account == null) return;
      final idToken = (await account.authentication).idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const FormatException('Google did not return an ID token');
      }
      final data = await _api.googleLogin(idToken: idToken);
      await _storeSession(data);
      if (mounted) context.go('/home');
    } on DioException catch (error) {
      final response = error.response?.data;
      if (mounted) {
        setState(() {
          _error = _localizedError(
            AppStrings.of(context),
            response is Map
                ? (response['message']?.toString() ?? 'Google sign-in failed')
                : 'Google sign-in failed',
          );
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(() => _error = AppStrings.of(context).googleSignInUnavailable);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _error = AppStrings.of(context).text(
            error.message ==
                    'Google sign-in is not configured for this app build'
                ? 'Google sign-in is not configured for this app build.'
                : error.message,
            'Google غير مضبوط لهذا البناء أو لم يُرجع رمز مصادقة صالحاً.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var handle = _handle.text.trim();
      if (handle.isNotEmpty && !handle.startsWith('@')) {
        handle = '@$handle';
      }
      final data = _register
          ? await _api.register(
              handle: handle,
              displayName: _displayName.text.trim(),
              password: _password.text,
            )
          : await _api.login(handle: handle, password: _password.text);
      await _storeSession(data);
      if (mounted) context.go('/home');
    } on DioException catch (error) {
      final response = error.response?.data;
      if (mounted) {
        setState(() {
          _error = _localizedError(
            AppStrings.of(context),
            response is Map
                ? (response['message']?.toString() ?? 'Sign-in failed')
                : 'Unable to reach the server',
          );
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(() {
          _error = AppStrings.of(context).text(
            'Could not save your sign-in session securely.',
            'تعذر حفظ جلسة الدخول بأمان.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _debugQuickLogin() async {
    if (!kDebugMode) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final credentials = await _storage.readDebugAccountCredentials();
      late final Map<String, dynamic> data;
      if (credentials != null) {
        data = await _api.login(
          handle: credentials.handle,
          password: credentials.password,
        );
      } else {
        for (var attempt = 0; attempt < 3; attempt++) {
          final generated = DebugAccountCredentials.generate();
          try {
            data = await _api.register(
              handle: generated.handle,
              displayName: 'AMIR Debug Test',
              password: generated.password,
            );
            await _storage.writeDebugAccountCredentials(generated);
            break;
          } on DioException catch (error) {
            if (error.response?.statusCode != 409 || attempt == 2) rethrow;
          }
        }
      }
      await _storeSession(data);
      if (mounted) context.go('/home');
    } on DioException catch (error) {
      final response = error.response?.data;
      final message = response is Map ? response['message']?.toString() : null;
      if (mounted) {
        setState(() {
          _error =
              message ??
              AppStrings.of(context).text(
                'Could not reach the server. Check your network and try again.',
                'تعذر الاتصال بالخادم. تحقق من الشبكة وحاول مجدداً.',
              );
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PlatformException {
      if (mounted) {
        setState(() {
          _error = AppStrings.of(context).text(
            'Secure storage is unavailable on this device.',
            'التخزين الآمن غير متاح على هذا الجهاز.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openServerSettings() async {
    await context.push('/settings');
    if (!mounted) return;
    setState(() => _api = AuthApi(createApiClient()));
    await _restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AmirSpace.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'AMIR CHAT',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AmirColors.gold,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: AmirSpace.xl),
                  Text(
                    _register ? strings.createAccount : strings.authSignIn,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AmirSpace.lg),
                  if (_register)
                    TextField(
                      controller: _displayName,
                      decoration: InputDecoration(
                        labelText: strings.displayName,
                      ),
                    ),
                  if (_register) const SizedBox(height: AmirSpace.md),
                  TextField(
                    controller: _handle,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: strings.handle,
                      hintText: '@name',
                    ),
                  ),
                  const SizedBox(height: AmirSpace.md),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: strings.password),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AmirSpace.md),
                    Text(
                      _error!,
                      style: const TextStyle(color: AmirColors.red),
                    ),
                  ],
                  const SizedBox(height: AmirSpace.xl),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: Text(
                      _loading
                          ? strings.pleaseWait
                          : (_register
                                ? strings.createAccount
                                : strings.authSignIn),
                    ),
                  ),
                  const SizedBox(height: AmirSpace.sm),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _googleSignIn,
                    icon: const Icon(Icons.g_mobiledata_rounded),
                    label: Text(strings.continueWithGoogle),
                  ),
                  if (kDebugMode && !_register) ...[
                    const SizedBox(height: AmirSpace.sm),
                    OutlinedButton.icon(
                      onPressed: _loading ? null : _debugQuickLogin,
                      icon: const Icon(Icons.science_outlined),
                      label: Text(
                        strings.text(
                          'Quick sign-in with a test account',
                          'دخول سريع بحساب تجريبي',
                        ),
                      ),
                    ),
                  ],
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => setState(() => _register = !_register),
                    child: Text(
                      _register
                          ? strings.alreadyHaveAccount
                          : strings.newHereCreateAccount,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _loading ? null : _openServerSettings,
                    icon: const Icon(Icons.dns_outlined),
                    label: Text(
                      strings.text(
                        'Change server connection',
                        'تغيير اتصال الخادم',
                      ),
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
