import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef _ResponseFactory =
    Future<ResponseBody> Function(RequestOptions options);

class FakeDioAdapter implements HttpClientAdapter {
  final Queue<_ResponseFactory> _responses = Queue<_ResponseFactory>();
  final List<RequestOptions> requests = [];

  void enqueueResponse({
    required int statusCode,
    required String body,
    Map<String, List<String>> headers = const {
      'content-type': ['application/json'],
    },
  }) {
    _responses.add(
      (_) async => ResponseBody.fromString(body, statusCode, headers: headers),
    );
  }

  void enqueueFailure(DioException Function(RequestOptions options) failure) {
    _responses.add((options) async => throw failure(options));
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    if (_responses.isEmpty) {
      throw StateError('No fake HTTP response was queued');
    }
    return _responses.removeFirst()(options);
  }

  @override
  void close({bool force = false}) {}
}
