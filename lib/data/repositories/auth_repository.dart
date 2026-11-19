import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/login_result.dart';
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

  /// `POST /auth/register/` — creates an unverified account and emails a code.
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
    return RegisterResult.fromJson(data);
  }

  /// `POST /auth/login/` — tokens plus the user. 403 if not verified yet.
  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _post('/auth/login/', {
      'email': email,
      'password': password,
    });
    final result = LoginResult.tryParse(data);
    if (result == null) {
      throw const ApiException(
        code: 'bad_response',
        message: 'پاسخ سرور قابل پردازش نبود.',
      );
    }
    return result;
  }

  /// `POST /auth/otp/request/` — emails a one-time code.
  Future<OtpRequestResult> requestOtp(String email) async {
    final data = await _post('/auth/otp/request/', {'email': email});
    return OtpRequestResult.fromJson(data);
  }

  /// `POST /auth/otp/verify/` — checks the emailed code (see [OtpVerifyResult]).
  Future<OtpVerifyResult> verifyOtp({
    required String email,
    required String code,
  }) async {
    final data = await _post('/auth/otp/verify/', {
      'email': email,
      'code': code,
    });
    return OtpVerifyResult.fromJson(data);
  }

  /// `POST /auth/password/reset/request/` — emails a password-reset code.
  Future<OtpRequestResult> requestPasswordReset(String email) async {
    final data = await _post('/auth/password/reset/request/', {'email': email});
    return OtpRequestResult.fromJson(data);
  }

  /// `POST /auth/password/reset/confirm/` — sets [newPassword] if [code] is
  /// valid.
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _post('/auth/password/reset/confirm/', {
      'email': email,
      // The server's error names a "verification code" but the docs don't
      // give the JSON key; otp/verify uses `code`. Both are sent until the
      // real one is confirmed on the server.
      'code': code,
      'verification_code': code,
      'new_password': newPassword,
    });
  }

  /// `GET /users/me/` (token added by the interceptor).
  Future<User> me() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/users/me/');
      final data = res.data ?? const <String, dynamic>{};
      // Accept the user object itself or wrapped as {"user": {...}}.
      final user = data['user'];
      return User.fromJson(user is Map<String, dynamic> ? user : data);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<dynamic>(path, data: body);
      return res.data;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
