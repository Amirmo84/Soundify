import 'package:dio/dio.dart';

import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/core/storage/secure_token_storage.dart';
import 'package:soundify/data/models/auth_tokens.dart';
import 'package:soundify/data/models/otp_request_result.dart';
import 'package:soundify/data/models/register_result.dart';
import 'package:soundify/data/models/user.dart';
import 'package:soundify/data/repositories/auth_repository.dart';

/// In-memory token storage (no platform channel in tests).
class MemoryTokenStorage extends SecureTokenStorage {
  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;
  @override
  Future<void> save(AuthTokens t) async => tokens = t;
  @override
  Future<void> clear() async => tokens = null;
}

/// Auth repository that never touches the network.
class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(Dio());

  static const validCode = '123456';
  final otpRequests = <String>[];
  Duration resendAfter = const Duration(seconds: 60);

  final registered = <String>[];
  int loginCalls = 0;

  /// Mirrors the real server: no tokens, a code is emailed.
  @override
  Future<RegisterResult> register({
    required String email,
    required String username,
    required String password,
    String? displayName,
  }) async {
    registered.add(email);
    return const RegisterResult(
      verificationRequired: true,
      message: 'Verification code sent to your email.',
    );
  }

  @override
  Future<AuthTokens> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    throw const ApiException(
      code: 'email_not_verified',
      message: 'not verified',
      statusCode: 403,
    );
  }

  @override
  Future<OtpRequestResult> requestOtp(String email) async {
    otpRequests.add(email);
    return OtpRequestResult(resendAfter: resendAfter);
  }

  @override
  Future<AuthTokens> verifyOtp({
    required String email,
    required String code,
  }) async {
    if (code != validCode) {
      throw const ApiException(
        code: 'invalid_code',
        message: 'کد نادرست است.',
        statusCode: 400,
      );
    }
    return const AuthTokens(accessToken: 'acc', refreshToken: 'ref');
  }

  @override
  Future<User> me() async =>
      const User(id: '1', email: 'a@b.co', username: 'amir');
}
