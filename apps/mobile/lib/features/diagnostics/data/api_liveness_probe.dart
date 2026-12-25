import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/data/dio_client.dart';

enum ApiLivenessStatus {
  notChecked,
  connected,
  connectionFailed,
  timeout,
  invalidResponse,
}

ApiLivenessStatus parseLivenessResponse(Object? body) {
  Object? decoded = body;
  if (body is String) {
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return ApiLivenessStatus.invalidResponse;
    }
  }

  if (decoded is! Map<String, dynamic>) {
    return ApiLivenessStatus.invalidResponse;
  }

  final timestamp = decoded['timestamp'];
  if (decoded['status'] != 'ok' ||
      timestamp is! String ||
      DateTime.tryParse(timestamp) == null) {
    return ApiLivenessStatus.invalidResponse;
  }
  return ApiLivenessStatus.connected;
}

class ApiLivenessProbe {
  ApiLivenessProbe({Dio? dio})
    : _dio =
          dio ??
          createApiClient(
            connectTimeout: const Duration(seconds: 3),
            receiveTimeout: const Duration(seconds: 5),
          ),
      _ownsDio = dio == null;

  final Dio _dio;
  final bool _ownsDio;

  Future<ApiLivenessStatus> check() async {
    try {
      final response = await _dio.get<Object?>(
        '/api/liveness',
        options: Options(responseType: ResponseType.plain),
      );
      return parseLivenessResponse(response.data);
    } on DioException catch (error) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return ApiLivenessStatus.timeout;
      }
      if (error.type == DioExceptionType.badResponse ||
          error.response != null) {
        return ApiLivenessStatus.invalidResponse;
      }
      return ApiLivenessStatus.connectionFailed;
    }
  }

  void dispose() {
    if (_ownsDio) {
      _dio.close(force: true);
    }
  }
}
