import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/features/auth/login_screen.dart';

import 'helpers/fakes.dart';

void main() {
  testWidgets('signed out: shows login screen, Persian RTL', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(),
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    final context = tester.element(find.byType(LoginScreen));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(Localizations.localeOf(context).languageCode, 'fa');
  });

  testWidgets('login form validates before calling the server',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(),
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'ورود'));
    await tester.pump();

    expect(find.text('ایمیل را وارد کنید.'), findsOneWidget);
    expect(find.text('رمز عبور را وارد کنید.'), findsOneWidget);
  });
}
