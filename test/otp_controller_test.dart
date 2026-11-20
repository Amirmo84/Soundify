import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/core/utils/digits.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';
import 'package:soundify/features/auth/email_code_flow.dart';
import 'package:soundify/features/auth/otp_controller.dart';
import 'package:soundify/features/auth/validators.dart';

import 'helpers/fakes.dart';

void main() {
  late FakeAuthRepository repo;
  late MemoryTokenStorage storage;
  late ProviderContainer container;

  setUp(() {
    repo = FakeAuthRepository();
    storage = MemoryTokenStorage();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        tokenStorageProvider.overrideWithValue(storage),
      ],
    );
  });
  tearDown(() => container.dispose());

  OtpController otp() => container.read(otpControllerProvider.notifier);
  EmailCodeState state() => container.read(otpControllerProvider);

  test('sendCode stores normalized email and starts countdown', () {
    fakeAsync((async) {
      container.listen(otpControllerProvider, (_, _) {}); // keep alive
      otp().sendCode('  Amir@Example.com ');
      async.flushMicrotasks();

      expect(repo.otpRequests, ['amir@example.com']);
      expect(state().codeSent, isTrue);
      expect(state().resendSecondsLeft, 60);
      expect(state().canResend, isFalse);

      async.elapse(const Duration(seconds: 59));
      expect(state().resendSecondsLeft, 1);
      expect(state().resendLabel, '۰:۰۱');

      async.elapse(const Duration(seconds: 1));
      expect(state().resendSecondsLeft, 0);
      expect(state().canResend, isTrue);

      otp().resend();
      async.flushMicrotasks();
      expect(repo.otpRequests, hasLength(2));
      expect(state().resendSecondsLeft, 60);
    });
  });

  test('resend is ignored while the countdown runs', () {
    fakeAsync((async) {
      container.listen(otpControllerProvider, (_, _) {});
      otp().sendCode('a@b.co');
      async.flushMicrotasks();
      otp().resend();
      async.flushMicrotasks();
      expect(repo.otpRequests, hasLength(1));
    });
  });

  test('verify (real server: no tokens) → verifiedNeedsPassword', () async {
    container.listen(otpControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    await otp().sendCode('a@b.co');

    final outcome = await otp().verify('۱۲۳۴۵۶'); // Persian digits

    expect(outcome, OtpOutcome.verifiedNeedsPassword);
    expect(storage.tokens, isNull);
    expect(container.read(authControllerProvider).value!.isSignedIn, isFalse);
    expect(state().isSubmitting, isFalse);
  });

  test('verify after sign-up uses the password to sign in', () async {
    container.listen(otpControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    await repo.register(email: 'n@b.co', username: 'n', password: 'passw0rd');
    otp().startWithSentCode('n@b.co', password: 'passw0rd');

    final outcome = await otp().verify('123456');

    expect(outcome, OtpOutcome.signedIn);
    expect(repo.loginCalls, 1);
    expect(storage.tokens?.accessToken, 'acc');
    final session = container.read(authControllerProvider).value!;
    expect(session.isSignedIn, isTrue);
    expect(session.user?.username, 'amir');
  });

  test('verify signs in directly if the server returns tokens', () async {
    repo.otpReturnsTokens = true;
    container.listen(otpControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    await otp().sendCode('a@b.co');

    expect(await otp().verify('123456'), OtpOutcome.signedIn);
    expect(repo.loginCalls, 0);
    expect(storage.tokens?.accessToken, 'acc');
  });

  test('wrong code throws ApiException and stays signed out', () async {
    container.listen(otpControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    await otp().sendCode('a@b.co');

    await expectLater(otp().verify('000000'), throwsA(isA<ApiException>()));
    expect(storage.tokens, isNull);
    expect(container.read(authControllerProvider).value!.isSignedIn, isFalse);
    expect(state().isSubmitting, isFalse);
  });

  test('changeEmail resets the flow', () async {
    container.listen(otpControllerProvider, (_, _) {});
    await otp().sendCode('a@b.co');
    otp().changeEmail();
    expect(state().codeSent, isFalse);
    expect(state().resendSecondsLeft, 0);
  });

  test('normalizeDigits and otpCode validator', () {
    expect(normalizeDigits('۱۲۳٤٥٦abc'), '123456abc');
    expect(Validators.otpCode('۱۲۳۴۵۶'), isNull);
    expect(Validators.otpCode('12a456'), isNotNull);
    expect(Validators.otpCode(''), isNotNull);
  });
}
