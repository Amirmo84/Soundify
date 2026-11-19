import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/otp_screen.dart';
import 'package:soundify/features/dev/signed_in_placeholder.dart';

import 'helpers/fakes.dart';

void main() {
  testWidgets(
      'OTP flow: email → code with countdown → verified → '
      'back to login with email filled → password → signed in',
      (tester) async {
    final repo = FakeAuthRepository()..addVerifiedAccount('a@b.co', 'passw0rd');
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

    // Login screen → OTP screen.
    await tester.tap(find.text('ورود با کد یک‌بار مصرف'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpScreen), findsOneWidget);

    // Step 1: email.
    await tester.enterText(find.byType(TextFormField), 'a@b.co');
    await tester.tap(find.text('ارسال کد'));
    await tester.pumpAndSettle();
    expect(repo.otpRequests, ['a@b.co']);

    // Step 2: code + countdown.
    expect(find.text('کد تأیید را وارد کنید'), findsOneWidget);
    expect(find.text('ارسال مجدد کد تا 1:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 15));
    expect(find.text('ارسال مجدد کد تا 0:45'), findsOneWidget);

    // Wrong code → error, still on the code step.
    await tester.enterText(find.byType(TextFormField), '000000');
    await tester.tap(find.text('تأیید و ورود'));
    await tester.pump();
    await tester.pump();
    expect(find.text('کد نادرست است.'), findsOneWidget);
    expect(storage.tokens, isNull);

    // Correct code (Persian digits). The server only verifies — no tokens —
    // so we're sent back to login with the email filled in.
    await tester.enterText(find.byType(TextFormField), '۱۲۳۴۵۶');
    await tester.tap(find.text('تأیید و ورود'));
    await tester.pumpAndSettle();
    expect(storage.tokens, isNull);
    expect(find.byType(OtpScreen), findsNothing);
    expect(
      find.text('ایمیل شما تأیید شد. اکنون با رمز عبور وارد شوید.'),
      findsOneWidget,
    );
    expect(find.text('a@b.co'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'passw0rd');
    await tester.tap(find.widgetWithText(FilledButton, 'ورود'));
    await tester.pumpAndSettle();
    expect(storage.tokens?.accessToken, 'acc');
    expect(find.byType(SignedInPlaceholder), findsOneWidget);
  });
}
