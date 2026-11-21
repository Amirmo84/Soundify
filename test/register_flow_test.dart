import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';
import 'package:soundify/features/auth/otp_screen.dart';
import 'package:soundify/features/shell/app_shell.dart';

import 'helpers/fakes.dart';

void main() {
  test(
    'register: verification required → no login attempt, not signed in',
    () async {
      final repo = FakeAuthRepository();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);

      final outcome = await container
          .read(authControllerProvider.notifier)
          .register(
            email: 'n@b.co',
            username: 'new_user',
            password: 'passw0rd',
          );

      expect(outcome, RegisterOutcome.verificationRequired);
      expect(repo.loginCalls, 0);
      expect(container.read(authControllerProvider).value!.isSignedIn, isFalse);
    },
  );

  testWidgets('sign up → code screen (no second send) → verified & signed in', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    final storage = MemoryTokenStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(),
          authRepositoryProvider.overrideWithValue(repo),
          tokenStorageProvider.overrideWithValue(storage),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'ثبت‌نام'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), 'new_user');
    await tester.enterText(fields.at(2), 'n@b.co');
    await tester.enterText(fields.at(3), 'passw0rd');
    await tester.enterText(fields.at(4), 'passw0rd');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'ثبت‌نام'));
    await tester.tap(find.widgetWithText(FilledButton, 'ثبت‌نام'));
    await tester.pumpAndSettle();

    // Straight to the code step; register already sent the code.
    expect(repo.registered, ['n@b.co']);
    expect(find.byType(OtpScreen), findsOneWidget);
    expect(find.text('تأیید ایمیل'), findsOneWidget);
    expect(find.text('n@b.co'), findsOneWidget);
    expect(find.text('ارسال مجدد کد تا ۱:۰۰'), findsOneWidget);
    expect(repo.otpRequests, isEmpty);

    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.text('تأیید و ورود'));
    await tester.pumpAndSettle();

    expect(storage.tokens?.accessToken, 'acc');
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('login with unverified account offers to send a code', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await repo.register(email: 'n@b.co', username: 'n', password: 'passw0rd');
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

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'n@b.co');
    await tester.enterText(fields.at(1), 'passw0rd');
    await tester.tap(find.widgetWithText(FilledButton, 'ورود'));
    await tester.pumpAndSettle();

    expect(find.text('ایمیل این حساب هنوز تأیید نشده است.'), findsOneWidget);
    await tester.tap(find.text('ارسال کد تأیید'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpScreen), findsOneWidget);
  });
}
