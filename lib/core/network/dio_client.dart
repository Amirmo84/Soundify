import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../config.dart';
import '../storage/secure_token_storage.dart';
import 'auth_interceptor.dart';
import 'compact_log_interceptor.dart';

final tokenStorageProvider = Provider<SecureTokenStorage>(
  (ref) => SecureTokenStorage(),
);

BaseOptions _baseOptions() => BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.connectTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    );

/// The app's single configured HTTP client.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(_baseOptions());

  // First, so it also logs the 401 that the auth interceptor then retries
  // (the retry goes through the chain again and is logged as well).
  if (kDebugMode) dio.interceptors.add(CompactLogInterceptor());

  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      refreshDio: Dio(_baseOptions()),
      storage: ref.read(tokenStorageProvider),
      // Read lazily at call time (not while building) to avoid a provider cycle:
      // auth controller → repository → dio → interceptor → auth controller.
      onSessionExpired: () =>
          ref.read(authControllerProvider.notifier).onSessionExpired(),
    ),
  );
  return dio;
});
