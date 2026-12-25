import 'package:dio/dio.dart';
import 'session_storage.dart';

class AuthTokenInterceptor extends Interceptor {
  AuthTokenInterceptor(this._dio, this._storage);

  static Future<_RefreshResult?>? _refreshInProgress;
  static _RefreshResult? _lastRefresh;

  final Dio _dio;
  final SessionStorage _storage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra['skipAuth'] == true ||
        options.headers.containsKey('Authorization') ||
        !_targetsApi(options.uri)) {
      handler.next(options);
      return;
    }

    try {
      final token = await _storage.readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    } catch (error) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'Could not read the saved authentication session',
          error: error,
        ),
      );
    }
  }

  bool _targetsApi(Uri requestUri) {
    final baseUri = Uri.tryParse(_dio.options.baseUrl);
    return baseUri != null &&
        (baseUri.scheme == 'http' || baseUri.scheme == 'https') &&
        requestUri.origin == baseUri.origin &&
        requestUri.path.startsWith('/api/');
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    if (err.response?.statusCode != 401 ||
        request.extra['skipAuthRefresh'] == true ||
        request.extra['authRefreshRetried'] == true) {
      handler.next(err);
      return;
    }

    final authorization = request.headers['Authorization'];
    if (authorization is! String || !authorization.startsWith('Bearer ')) {
      handler.next(err);
      return;
    }
    final expiredAccessToken = authorization.substring(7).trim();

    try {
      final result = await _rotateFor(expiredAccessToken);
      if (result == null) {
        handler.next(err);
        return;
      }

      request.headers['Authorization'] = 'Bearer ${result.accessToken}';
      request.extra['authRefreshRetried'] = true;
      handler.resolve(await _dio.fetch<dynamic>(request));
    } on DioException catch (refreshError) {
      handler.next(refreshError);
    } catch (refreshError) {
      handler.next(
        DioException(
          requestOptions: request,
          message: 'Session refresh failed',
          error: refreshError,
        ),
      );
    }
  }

  Future<_RefreshResult?> _rotateFor(String expiredAccessToken) async {
    final completed = _lastRefresh;
    if (completed != null &&
        completed.expiredAccessToken == expiredAccessToken &&
        completed.storageVersion == _storage.version) {
      return completed;
    }

    final pending = _refreshInProgress;
    if (pending != null) {
      final result = await pending;
      if (result?.expiredAccessToken == expiredAccessToken &&
          result?.storageVersion == _storage.version) {
        return result;
      }
    }

    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;

    final refreshTask = _refresh(expiredAccessToken, refreshToken);
    _refreshInProgress = refreshTask;
    try {
      final result = await refreshTask;
      if (result != null) _lastRefresh = result;
      return result;
    } finally {
      if (identical(_refreshInProgress, refreshTask)) {
        _refreshInProgress = null;
      }
    }
  }

  Future<_RefreshResult?> _refresh(
    String expiredAccessToken,
    String refreshToken,
  ) async {
    final request = RequestOptions(
      path: '/api/auth/refresh',
      baseUrl: _dio.options.baseUrl,
    );
    final rawDio = Dio(
      BaseOptions(
        baseUrl: _dio.options.baseUrl,
        connectTimeout: _dio.options.connectTimeout,
        receiveTimeout: _dio.options.receiveTimeout,
        sendTimeout: _dio.options.sendTimeout,
      ),
    );
    try {
      final response = await rawDio.post<Map<String, dynamic>>(
        '/api/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = response.data;
      final accessToken = data?['accessToken'];
      final nextRefreshToken = data?['refreshToken'];
      if (accessToken is! String || nextRefreshToken is! String) {
        throw DioException(
          requestOptions: request,
          message: 'Invalid session refresh response',
        );
      }

      await _storage.writeSession(accessToken, refreshToken: nextRefreshToken);
      return _RefreshResult(
        expiredAccessToken: expiredAccessToken,
        accessToken: accessToken,
        storageVersion: _storage.version,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await _storage.clear();
        _lastRefresh = null;
        return null;
      }
      rethrow;
    } finally {
      rawDio.close(force: true);
    }
  }
}

class _RefreshResult {
  const _RefreshResult({
    required this.expiredAccessToken,
    required this.accessToken,
    required this.storageVersion,
  });

  final String expiredAccessToken;
  final String accessToken;
  final int storageVersion;
}
