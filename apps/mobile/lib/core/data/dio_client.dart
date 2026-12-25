import 'package:dio/dio.dart';
import '../auth/auth_token_interceptor.dart';
import '../auth/session_storage.dart';
import '../config/app_config.dart';

Dio createApiClient({
  Duration connectTimeout = const Duration(seconds: 15),
  Duration receiveTimeout = const Duration(seconds: 30),
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
    ),
  );
  dio.interceptors.add(AuthTokenInterceptor(dio, SessionStorage()));
  return dio;
}
