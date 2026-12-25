import 'package:dio/dio.dart';

class AuthApi {
  AuthApi(this._dio);

  final Dio _dio;

  Future<Map<String, dynamic>> register({
    required String handle,
    required String displayName,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/auth/register',
      data: {
        'handle': handle,
        'displayName': displayName,
        'password': password,
      },
      options: Options(extra: {'skipAuth': true, 'skipAuthRefresh': true}),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> login({
    required String handle,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/auth/login',
      data: {'handle': handle, 'password': password},
      options: Options(extra: {'skipAuth': true, 'skipAuthRefresh': true}),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> googleLogin({required String idToken}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/auth/google',
      data: {'idToken': idToken},
      options: Options(extra: {'skipAuth': true, 'skipAuthRefresh': true}),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> refresh(String refreshToken) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/auth/refresh',
      data: {'refreshToken': refreshToken},
      options: Options(extra: {'skipAuth': true, 'skipAuthRefresh': true}),
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> me(String token) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/auth/me',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return response.data!;
  }

  Future<void> logout() async {
    await _dio.delete<void>('/api/auth/session');
  }
}
