import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';
import 'package:soundify/features/auth/forgot_password_screen.dart';
import 'package:soundify/features/auth/password_reset_controller.dart';
import 'package:soundify/features/dev/signed_in_placeholder.dart';

import 'helpers/fakes.dart';

void main() {
  late FakeAuthRepository repo;
  late MemoryTokenStorage storage;
  late ProviderContainer container;

  setUp(() {
    repo = FakeAuthRepository()..addVerifiedAccount('a@b.co', 'oldPass1');
    storage = MemoryTokenStorage();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        tokenStorageProvider.overrideWithValue(storage),
      ],
    );
    container.listen(passwordResetControllerProvider, (_, _) {});
  });
  tearDown(() => container.dispose());

  PasswordResetController reset() =>
      container.read(passwordResetControllerProvider.notifier);

  test('sendCode hits the reset endpoint and starts the countdown', () {
    fakeAsync((async) {
      reset().sendCode(' A@B.co ');
      async.flushMicrotasks();
      expect(repo.resetRequests, ['a@b.co']);
      expect(repo.otpRequests, isEmpty);
      final state = container.read(passwordResetControllerProvider);
      expect(state.codeSent, isTrue);
      expect(state.resendSecondsLeft, 60);
    });
  });

  test('confirm sets the new password and signs in with it', () async {
    await container.read(authControllerProvider.future);
    await reset().sendCode('a@b.co');

    final signedIn =
        await reset().confirm(code: '۱۲۳۴۵۶', newPassword: 'newPass1');

    expect(signedIn, isTrue);
    expect(storage.tokens?.accessToken, 'acc');
    expect(container.read(authControllerProvider).value!.isSignedIn, isTrue);
    // Old password no longer works.
    await expectLater(
      repo.login(email: 'a@b.co', password: 'oldPass1'),
      throwsA(isA<ApiException>()),
    );
  });

  test('wrong code throws and keeps the old password', () async {
    await container.read(authControllerProvider.future);
    await reset().sendCode('a@b.co');

    await expectLater(
      reset().confirm(code: '000000', newPassword: 'newPass1'),
      throwsA(isA<ApiException>()),
    );
    expect(storage.tokens, isNull);
    expect(
      container.read(passwordResetControllerProvider).isSubmitting,
      isFalse,
    );
    await repo.login(email: 'a@b.co', password: 'oldPass1'); // still valid
  });

  testWidgets('login → forgot password → code + new password → signed in',
      (tester) async {
    final repo = FakeAuthRepository()..addVerifiedAccount('a@b.co', 'oldPass1');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(),
          authRepositoryProvider.overrideWithValue(repo),
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Email typed on login carries over.
    await tester.enterText(find.byType(TextFormField).first, 'a@b.co');
    await tester.tap(find.text('فراموشی رمز عبور؟'));
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    await tester.tap(find.text('ارسال کد'));
    await tester.pumpAndSettle();
    expect(repo.resetRequests, ['a@b.co']);
    expect(find.text('تعیین رمز عبور جدید'), findsOneWidget);
    expect(find.text('ارسال مجدد کد تا 1:00'), findsOneWidget);

    // Mismatched repeat is caught locally.
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '123456');
    await tester.enterText(fields.at(1), 'newPass1');
    await tester.enterText(fields.at(2), 'newPass2');
    await tester.ensureVisible(find.text('تغییر رمز عبور'));
    await tester.tap(find.text('تغییر رمز عبور'));
    await tester.pump();
    expect(find.text('رمز عبور و تکرار آن یکسان نیستند.'), findsOneWidget);

    await tester.enterText(fields.at(2), 'newPass1');
    await tester.tap(find.text('تغییر رمز عبور'));
    await tester.pumpAndSettle();
    expect(find.byType(SignedInPlaceholder), findsOneWidget);
  });
}
