import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/auth_tokens.dart';
import '../models/otp_request_result.dart';
import '../models/otp_verify_result.dart';
import '../models/register_result.dart';
import '../models/user.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider)),
);

/// Auth endpoints of the course API. Every method throws [ApiException].
class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  /// `POST /auth/register/`. The server usually answers with
  /// `verification_required: true` and emails a code (no tokens yet).
  Future<RegisterResult> register({
    required String email,
    required String username,
    required String password,
    String? displayName,
  }) async {
    final data = await _post('/auth/register/', {
      'email': email,
      'username': username,
      'password': password,
      if (displayName != null && displayName.isNotEmpty)
        'display_name': displayName,
    });
    _debugShape('register', data);
    return RegisterResult.fromJson(data);
  }

  /// `POST /auth/login/`.
  Future<AuthTokens> login({
    required String email,
    required String password,
  }) async {
    final data = await _post('/auth/login/', {
      'email': email,
      'password': password,
    });
    _debugShape('login', data);
    return _requireTokens(data);
  }

  /// `POST /auth/otp/request/` — emails a one-time login code.
  Future<OtpRequestResult> requestOtp(String email) async {
    final data = await _post('/auth/otp/request/', {'email': email});
    _debugShape('otp/request', data);
    return OtpRequestResult.fromJson(data);
  }

  /// `POST /auth/otp/verify/` — checks the emailed code. On this server it
  /// marks the email verified and returns no tokens (see [OtpVerifyResult]).
  Future<OtpVerifyResult> verifyOtp({
    required String email,
    required String code,
  }) async {
    final data = await _post('/auth/otp/verify/', {
      'email': email,
      'code': code,
    });
    _debugShape('otp/verify', data);
    return OtpVerifyResult.fromJson(data);
  }

  /// `GET /users/me/` (needs a token — added by the interceptor).
  Future<User> me() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/users/me/');
      return User.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  AuthTokens _requireTokens(Object? data) {
    final tokens = AuthTokens.tryParse(data);
    if (tokens == null) {
      throw const ApiException(
        code: 'bad_response',
        message: 'پاسخ سرور قابل پردازش نبود.',
      );
    }
    return tokens;
  }

  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<dynamic>(path, data: body);
      return res.data;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Debug builds only: log the *field names* of an auth response (never the
  /// values), so we can confirm the undocumented token format.
  void _debugShape(String label, Object? data) {
    if (!kDebugMode) return;
    String shape(Object? v) => v is Map
        ? '{${v.entries.map((e) => '${e.key}: ${shape(e.value)}').join(', ')}}'
        : v.runtimeType.toString();
    debugPrint('[auth] $label response shape: ${shape(data)}');
  }
}
