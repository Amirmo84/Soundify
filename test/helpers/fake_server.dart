import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// In-memory "server" for Dio: every request goes to [handle].
class FakeServer implements HttpClientAdapter {
  FakeServer(this.handle);

  /// (request, decoded JSON body) → (status, JSON response)
  final Future<(int, Object?)> Function(RequestOptions o, Object? body) handle;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    Object? body;
    if (requestStream != null) {
      final bytes = await requestStream.expand((c) => c).toList();
      if (bytes.isNotEmpty) body = jsonDecode(utf8.decode(bytes));
    }
    final (status, json) = await handle(options, body);
    return ResponseBody.fromString(
      jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  int count(String path) => requests.where((r) => r.path == path).length;

  @override
  void close({bool force = false}) {}
}
