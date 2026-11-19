import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/network/auth_interceptor.dart';
import 'package:soundify/data/models/auth_tokens.dart';

import 'helpers/fakes.dart';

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

void main() {
  const refreshPath = '/auth/token/refresh/';
  const unauthorized = {
    'error': {'code': 'authentication_required', 'message': 'x', 'details': {}},
  };

  late MemoryTokenStorage storage;
  late int sessionExpiredCalls;
  late Dio dio;

  /// Server where only [validAccess] is accepted on /users/me/; the refresh
  /// endpoint answers with [refreshStatus] and [refreshJson].
  FakeServer setUpServer({
    String validAccess = 'new-access',
    int refreshStatus = 200,
    Object? refreshJson = const {'access': 'new-access', 'refresh': 'new-ref'},
    Duration refreshDelay = Duration.zero,
  }) {
    final server = FakeServer((o, body) async {
      if (o.path == refreshPath) {
        await Future<void>.delayed(refreshDelay);
        return (refreshStatus, refreshJson);
      }
      if (o.headers['Authorization'] == 'Bearer $validAccess') {
        return (200, {'ok': o.path});
      }
      return (401, unauthorized);
    });
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    dio.interceptors.add(
      AuthInterceptor(
        bareDio: Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = server,
        storage: storage,
        onSessionExpired: () => sessionExpiredCalls++,
      ),
    );
    return server;
  }

  setUp(() {
    storage = MemoryTokenStorage()
      ..tokens = const AuthTokens(accessToken: 'old-access', refreshToken: 'ref');
    sessionExpiredCalls = 0;
  });

  test('attaches the access token, but not to /auth/ endpoints', () async {
    final server = setUpServer(validAccess: 'old-access');

    await dio.get<dynamic>('/users/me/');
    await dio.post<dynamic>('/auth/login/', data: {'email': 'a'}).catchError(
      (_) => Response<dynamic>(requestOptions: RequestOptions()),
    );

    expect(server.requests[0].headers['Authorization'], 'Bearer old-access');
    expect(server.requests[1].headers['Authorization'], isNull);
  });

  test('401 → refresh with {refresh} → retry succeeds, tokens saved',
      () async {
    Object? refreshBody;
    final server = FakeServer((o, body) async {
      if (o.path == refreshPath) {
        refreshBody = body;
        return (200, {'access': 'new-access', 'refresh': 'new-ref'});
      }
      return o.headers['Authorization'] == 'Bearer new-access'
          ? (200, {'ok': true})
          : (401, unauthorized);
    });
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    dio.interceptors.add(
      AuthInterceptor(
        bareDio: Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = server,
        storage: storage,
        onSessionExpired: () => sessionExpiredCalls++,
      ),
    );

    final res = await dio.get<dynamic>('/users/me/');

    expect(res.statusCode, 200);
    expect(refreshBody, {'refresh': 'ref'});
    expect(storage.tokens?.accessToken, 'new-access');
    expect(storage.tokens?.refreshToken, 'new-ref');
    expect(server.count('/users/me/'), 2); // original + retry
    expect(sessionExpiredCalls, 0);
  });

  test('refresh without a new refresh token keeps the old one', () async {
    setUpServer(refreshJson: const {'access': 'new-access'});

    await dio.get<dynamic>('/users/me/');

    expect(storage.tokens?.accessToken, 'new-access');
    expect(storage.tokens?.refreshToken, 'ref');
  });

  test('three simultaneous 401s → exactly one refresh call', () async {
    final server = setUpServer(refreshDelay: const Duration(milliseconds: 50));

    final results = await Future.wait([
      dio.get<dynamic>('/users/me/'),
      dio.get<dynamic>('/playlists/'),
      dio.get<dynamic>('/favorites/'),
    ]);

    expect(results.map((r) => r.statusCode), everyElement(200));
    expect(server.count(refreshPath), 1);
    expect(storage.tokens?.accessToken, 'new-access');
    expect(sessionExpiredCalls, 0);
  });

  test('refresh rejected → tokens cleared, session expired, error passed on',
      () async {
    setUpServer(refreshStatus: 401, refreshJson: unauthorized);

    await expectLater(
      dio.get<dynamic>('/users/me/'),
      throwsA(
        isA<DioException>()
            .having((e) => e.response?.statusCode, 'status', 401),
      ),
    );
    expect(storage.tokens, isNull);
    expect(sessionExpiredCalls, 1);
  });

  test('no refresh token → session expired without calling refresh',
      () async {
    storage.tokens = const AuthTokens(accessToken: 'old-access');
    final server = setUpServer();

    await expectLater(dio.get<dynamic>('/users/me/'), throwsA(anything));
    expect(server.count(refreshPath), 0);
    expect(storage.tokens, isNull);
    expect(sessionExpiredCalls, 1);
  });

  test('retry that 401s again fails cleanly: one refresh, no hang', () async {
    // Refresh "succeeds" but the server still rejects the new token.
    final server = setUpServer(validAccess: 'never-valid');

    await expectLater(dio.get<dynamic>('/users/me/'), throwsA(anything));
    expect(server.count(refreshPath), 1);
    expect(server.count('/users/me/'), 2);
  });

  test('non-401 errors pass through untouched', () async {
    final server = FakeServer((o, _) async => (500, {'error': {}}));
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    dio.interceptors.add(
      AuthInterceptor(
        bareDio: Dio()..httpClientAdapter = server,
        storage: storage,
        onSessionExpired: () => sessionExpiredCalls++,
      ),
    );

    await expectLater(dio.get<dynamic>('/tracks/'), throwsA(anything));
    expect(server.count(refreshPath), 0);
    expect(storage.tokens?.accessToken, 'old-access');
  });
}
