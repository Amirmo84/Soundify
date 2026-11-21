import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/models/auth_tokens.dart';
import 'package:soundify/data/models/login_result.dart';
import 'package:soundify/data/models/otp_request_result.dart';
import 'package:soundify/data/models/otp_verify_result.dart';
import 'package:soundify/data/models/register_result.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';
import 'package:soundify/features/auth/validators.dart';

import 'helpers/fakes.dart';

void main() {
  // Shapes below are the real responses observed from the course server.
  group('response parsing', () {
    test('login: tokens + user', () {
      final r = LoginResult.tryParse({
        'access': 'a',
        'refresh': 'r',
        'user': {
          'id': 7,
          'username': 'amir',
          'email': 'a@b.co',
          'display_name': 'Amir',
          'avatar_url': null,
        },
      })!;
      expect(r.tokens.accessToken, 'a');
      expect(r.tokens.refreshToken, 'r');
      expect(r.user!.id, '7');
      expect(r.user!.name, 'Amir');
      expect(r.user!.avatarUrl, isNull);
    });

    test('no access token → null', () {
      expect(LoginResult.tryParse({'message': 'x'}), isNull);
      expect(AuthTokens.tryParse(null), isNull);
    });

    test('register: verification_required', () {
      final r = RegisterResult.fromJson({
        'message': 'sent',
        'user_id': 3,
        'verification_required': true,
      });
      expect(r.verificationRequired, isTrue);
    });

    test('otp/request: resend_after, with fallback', () {
      expect(
        OtpRequestResult.fromJson({
          'message': 'm',
          'expires_in': 300,
          'resend_after': 45,
        }).resendAfter,
        const Duration(seconds: 45),
      );
      expect(
        OtpRequestResult.fromJson({'message': 'm'}).resendAfter,
        OtpRequestResult.defaultResendAfter,
      );
    });

    test('otp/verify: verified, no tokens', () {
      final r = OtpVerifyResult.fromJson({'message': 'ok', 'verified': true});
      expect(r.verified, isTrue);
      expect(r.tokens, isNull);
    });
  });

  test('login uses the user from the response (no /users/me/ call)', () async {
    final repo = FakeAuthRepository()..addVerifiedAccount('a@b.co', 'passw0rd');
    final storage = MemoryTokenStorage();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        tokenStorageProvider.overrideWithValue(storage),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);

    await container
        .read(authControllerProvider.notifier)
        .login(email: 'a@b.co', password: 'passw0rd');

    expect(repo.meCalls, 0);
    expect(storage.tokens?.refreshToken, 'ref');
    expect(
      container.read(authControllerProvider).value!.user?.username,
      'amir',
    );
  });

  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('foo'), isNotNull);
      expect(Validators.email('foo@bar'), isNotNull);
      expect(Validators.email(' user.name+x@mail.example.com '), isNull);
    });

    test('username', () {
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('علی'), isNotNull);
      expect(Validators.username('amir_84'), isNull);
    });

    test('new password', () {
      expect(Validators.newPassword('short1'), isNotNull);
      expect(Validators.newPassword('onlyletters'), isNotNull);
      expect(Validators.newPassword('12345678'), isNotNull);
      expect(Validators.newPassword('passw0rd'), isNull);
    });

    test('confirm password', () {
      final v = Validators.confirmPassword(() => 'passw0rd');
      expect(v('different1'), isNotNull);
      expect(v('passw0rd'), isNull);
    });
  });
}
