import '../auth/session_storage.dart';

class AppConfig {
  const AppConfig._();

  static const defaultApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3001',
  );

  static String _apiBaseUrl = defaultApiBaseUrl;

  static String get apiBaseUrl => _apiBaseUrl;

  static String socketIoNamespaceUrl(String namespace) {
    final uri = Uri.parse(apiBaseUrl);
    final webSocketScheme = uri.scheme == 'https' ? 'wss' : 'ws';
    return uri.replace(scheme: webSocketScheme, path: namespace).toString();
  }

  static Future<void> initialize() async {
    final savedApiBaseUrl = await SessionStorage().readApiBaseUrl();
    _apiBaseUrl = savedApiBaseUrl == null
        ? defaultApiBaseUrl
        : normalizeApiBaseUrl(savedApiBaseUrl);
  }

  static String normalizeApiBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException(
        'Enter an HTTP or HTTPS server URL without credentials or a path.',
      );
    }
    return uri.replace(path: '').toString().replaceFirst(RegExp(r'/$'), '');
  }

  static Future<void> saveApiBaseUrl(String value) async {
    final normalized = normalizeApiBaseUrl(value);
    await SessionStorage().writeApiBaseUrl(normalized);
    _apiBaseUrl = normalized;
  }

  static Future<void> resetApiBaseUrl() async {
    await SessionStorage().clearApiBaseUrl();
    _apiBaseUrl = defaultApiBaseUrl;
  }
}
