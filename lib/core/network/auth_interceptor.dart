import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/auth_tokens.dart';
import '../storage/secure_token_storage.dart';

/// Attaches the access token and transparently renews it.
///
/// It's a [QueuedInterceptor], so requests and errors pass through one at a
/// time: if several requests fail with 401 together, the first one refreshes
/// and the rest see the new token and just retry — only one refresh call.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.dio,
    required this.storage,
    required this.refreshDio,
    required this.onSessionExpired,
  });

  /// Main client, used to retry the original request.
  final Dio dio;

  /// Bare client (no interceptors) for the refresh call itself, so a failing
  /// refresh can't recurse into this interceptor.
  final Dio refreshDio;

  final SecureTokenStorage storage;

  /// Called when the refresh token is missing/rejected: tokens are already
  /// cleared, the app should go back to the login screen.
  final VoidCallback onSessionExpired;

  static const _refreshPath = '/auth/token/refresh/';
  static const _retriedFlag = 'auth_retried';

  /// Auth endpoints that must not carry (or refresh) an access token.
  static bool _isAuthEndpoint(String path) => path.startsWith('/auth/');

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isAuthEndpoint(options.path)) {
      final tokens = await storage.read();
      if (tokens != null) {
        options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final sentAuth = request.headers['Authorization'] as String?;

    final shouldTryRefresh = err.response?.statusCode == 401 &&
        sentAuth != null &&
        !_isAuthEndpoint(request.path) &&
        request.extra[_retriedFlag] != true;
    if (!shouldTryRefresh) return handler.next(err);

    final current = await storage.read();
    if (current == null) return handler.next(err);

    // Another queued request already refreshed while this one was in flight.
    final alreadyRefreshed = 'Bearer ${current.accessToken}' != sentAuth;

    AuthTokens? fresh = current;
    if (!alreadyRefreshed) fresh = await _refresh(current);

    if (fresh == null) {
      await storage.clear();
      onSessionExpired();
      return handler.next(err);
    }

    try {
      final retry = request.copyWith(
        headers: {
          ...request.headers,
          'Authorization': 'Bearer ${fresh.accessToken}',
        },
        extra: {...request.extra, _retriedFlag: true},
      );
      handler.resolve(await dio.fetch<dynamic>(retry));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Returns new tokens, or null if the session can't be renewed.
  Future<AuthTokens?> _refresh(AuthTokens current) async {
    final refreshToken = current.refreshToken;
    if (refreshToken == null) return null;
    try {
      final res = await refreshDio.post<dynamic>(
        _refreshPath,
        // Field name isn't documented; send both common spellings.
        data: {'refresh': refreshToken, 'refresh_token': refreshToken},
      );
      final parsed = AuthTokens.tryParse(res.data);
      if (parsed == null) return null;
      // Some servers don't rotate the refresh token — keep the old one then.
      final fresh = parsed.refreshToken == null
          ? parsed.copyWith(refreshToken: refreshToken)
          : parsed;
      await storage.save(fresh);
      return fresh;
    } on DioException catch (e) {
      debugPrint('Token refresh failed: ${e.response?.statusCode}');
      return null;
    }
  }
}
