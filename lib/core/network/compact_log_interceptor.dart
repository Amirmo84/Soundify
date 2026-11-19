import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Debug-only, one line per request:
///   [dio] 200 POST /auth/login/ (312 ms)
///   [dio] 403 POST /auth/login/ (280 ms) email_not_verified
///   [dio] ERR GET /tracks/ (15002 ms) connectionTimeout
///
/// Never logs headers or bodies (tokens, passwords).
class CompactLogInterceptor extends Interceptor {
  static const _startKey = 'log_start';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _log(response.requestOptions, '${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final status = err.response?.statusCode;
    final data = err.response?.data;
    final code = data is Map && data['error'] is Map
        ? (data['error'] as Map)['code']
        : null;
    _log(
      err.requestOptions,
      status?.toString() ?? 'ERR',
      code?.toString() ?? (status == null ? err.type.name : null),
    );
    handler.next(err);
  }

  void _log(RequestOptions o, String status, [String? detail]) {
    final start = o.extra[_startKey];
    final ms = start is DateTime
        ? ' (${DateTime.now().difference(start).inMilliseconds} ms)'
        : '';
    final query = o.queryParameters.isEmpty ? '' : '?${Uri(queryParameters: {
          for (final e in o.queryParameters.entries) e.key: '${e.value}',
        }).query}';
    debugPrint(
      '[dio] $status ${o.method} ${o.path}$query$ms${detail == null ? '' : ' $detail'}',
    );
  }
}
