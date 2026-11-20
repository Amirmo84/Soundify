import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/core/router/app_router.dart';
import 'package:soundify/core/storage/prefs.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';
import 'package:soundify/features/auth/login_screen.dart';
import 'package:soundify/features/onboarding/onboarding_screen.dart';
import 'package:soundify/features/shell/app_shell.dart';

import 'helpers/fakes.dart';

void main() {
  group('appRedirect', () {
    const signedOut = AsyncData(AuthSession.signedOut());
    const signedIn = AsyncData(AuthSession.signedIn());
    const loading = AsyncLoading<AuthSession>();

    String? go(
      String location, {
      bool seen = true,
      AsyncValue<AuthSession> auth = signedOut,
      bool locked = false,
    }) =>
        appRedirect(
          location: location,
          onboardingSeen: seen,
          auth: auth,
          locked: locked,
        );

    test('first launch → onboarding, from anywhere', () {
      expect(go(Routes.splash, seen: false), Routes.onboarding);
      expect(go(Routes.home, seen: false, auth: signedIn), Routes.onboarding);
      expect(go(Routes.onboarding, seen: false), isNull);
    });

    test('session still loading → splash', () {
      expect(go(Routes.login, auth: loading), Routes.splash);
      expect(go(Routes.splash, auth: loading), isNull);
    });

    test('signed out → login; auth sub-pages allowed', () {
      expect(go(Routes.splash), Routes.login);
      expect(go(Routes.home), Routes.login);
      expect(go(Routes.profile), Routes.login);
      expect(go(Routes.login), isNull);
      expect(go(Routes.register), isNull);
      expect(go(Routes.otp), isNull);
      expect(go(Routes.forgotPassword), isNull);
    });

    test('signed in + locked → biometric lock', () {
      expect(go(Routes.splash, auth: signedIn, locked: true), Routes.lock);
      expect(go(Routes.home, auth: signedIn, locked: true), Routes.lock);
      expect(go(Routes.lock, auth: signedIn, locked: true), isNull);
    });

    test('signed in + unlocked → gates and auth pages lead home', () {
      for (final from in [
        Routes.splash,
        Routes.onboarding,
        Routes.lock,
        Routes.login,
        Routes.otp,
      ]) {
        expect(go(from, auth: signedIn), Routes.home, reason: from);
      }
      expect(go(Routes.search, auth: signedIn), isNull);
      expect(go(Routes.profile, auth: signedIn), isNull);
    });
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    MemoryTokenStorage? storage,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(prefs: prefs),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          tokenStorageProvider
              .overrideWithValue(storage ?? MemoryTokenStorage()),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('first launch: onboarding → "شروع کنید" → login, saved',
      (tester) async {
    await pumpApp(tester, prefs: {PrefKeys.onboardingSeen: false});
    expect(find.byType(OnboardingScreen), findsOneWidget);

    // Walk through all slides.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('بعدی'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('شروع کنید'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(PrefKeys.onboardingSeen), isTrue);
  });

  testWidgets('"رد شدن" skips onboarding', (tester) async {
    await pumpApp(tester, prefs: {PrefKeys.onboardingSeen: false});
    await tester.tap(find.text('رد شدن'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('later launches skip onboarding', (tester) async {
    await pumpApp(tester); // onboarding already seen
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('saved session → straight to the tabs; tabs switch',
      (tester) async {
    await pumpApp(
      tester,
      storage: MemoryTokenStorage()..tokens = FakeAuthRepository.tokens,
    );
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text('ساندیفای'), findsOneWidget); // home app bar

    await tester.tap(find.text('کتابخانه'));
    await tester.pumpAndSettle();
    expect(find.text('پلی‌لیست‌ها'), findsOneWidget);
  });

  testWidgets('logout from profile (after confirming) → login',
      (tester) async {
    final storage = MemoryTokenStorage()..tokens = FakeAuthRepository.tokens;
    await pumpApp(tester, storage: storage);

    await tester.tap(find.text('پروفایل'));
    await tester.pumpAndSettle();
    final logout = find.widgetWithText(OutlinedButton, 'خروج از حساب');
    await tester.scrollUntilVisible(logout, 300);
    await tester.ensureVisible(logout); // fully on screen, not under the bar
    await tester.pumpAndSettle();
    await tester.tap(logout);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'خروج'));
    await tester.pumpAndSettle();

    expect(storage.tokens, isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('theme choice is saved', (tester) async {
    await pumpApp(
      tester,
      storage: MemoryTokenStorage()..tokens = FakeAuthRepository.tokens,
    );
    await tester.tap(find.text('پروفایل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تاریک'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.themeMode), ThemeMode.dark.name);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
