import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/core/security/biometric_service.dart';
import 'package:soundify/core/storage/prefs.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/biometric_controller.dart';
import 'package:soundify/features/auth/biometric_lock_screen.dart';
import 'package:soundify/features/auth/login_screen.dart';
import 'package:soundify/features/shell/app_shell.dart';

import 'helpers/fakes.dart';

void main() {
  late FakeAuthRepository repo;
  late FakeBiometricService biometric;

  setUp(() {
    repo = FakeAuthRepository()..addVerifiedAccount('a@b.co', 'passw0rd');
    biometric = FakeBiometricService();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    required MemoryTokenStorage storage,
    bool biometricOn = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(
            biometric: biometric,
            prefs: {PrefKeys.biometricEnabled: biometricOn},
          ),
          authRepositoryProvider.overrideWithValue(repo),
          tokenStorageProvider.overrideWithValue(storage),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  MemoryTokenStorage savedSession() =>
      MemoryTokenStorage()..tokens = FakeAuthRepository.tokens;

  group('settings', () {
    test('enable requires a successful scan', () async {
      final container = ProviderContainer(
        overrides: await appTestOverrides(biometric: biometric),
      );
      addTearDown(container.dispose);
      final settings = container.read(biometricEnabledProvider.notifier);

      biometric.nextResult = BiometricResult.cancelled;
      expect(await settings.enable(), BiometricResult.cancelled);
      expect(container.read(biometricEnabledProvider), isFalse);

      biometric.nextResult = BiometricResult.success;
      expect(await settings.enable(), BiometricResult.success);
      expect(container.read(biometricEnabledProvider), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(PrefKeys.biometricEnabled), isTrue);

      await settings.disable();
      expect(prefs.getBool(PrefKeys.biometricEnabled), isFalse);
    });
  });

  testWidgets('saved session + biometric on → auto-prompt → unlocked', (
    tester,
  ) async {
    await pumpApp(tester, storage: savedSession(), biometricOn: true);

    // The lock screen prompted on open; the (fake) scan succeeded.
    expect(biometric.prompts, 1);
    expect(find.byType(BiometricLockScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('cancelled prompt stays locked; retry unlocks', (tester) async {
    biometric.nextResult = BiometricResult.cancelled;
    await pumpApp(tester, storage: savedSession(), biometricOn: true);
    expect(find.byType(BiometricLockScreen), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing); // cancel isn't an error

    biometric.nextResult = BiometricResult.success;
    await tester.tap(find.widgetWithText(FilledButton, 'ورود با اثر انگشت'));
    await tester.pumpAndSettle();
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('"use password" signs out and turns biometrics off', (
    tester,
  ) async {
    biometric.nextResult = BiometricResult.cancelled;
    final storage = savedSession();
    await pumpApp(tester, storage: storage, biometricOn: true);

    await tester.tap(find.text('ورود با رمز عبور'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(storage.tokens, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(PrefKeys.biometricEnabled), isFalse);
  });

  testWidgets('biometric off → no lock screen', (tester) async {
    await pumpApp(tester, storage: savedSession());
    expect(find.byType(AppShell), findsOneWidget);
    expect(biometric.prompts, 0);
  });

  testWidgets('fresh password login never shows the lock', (tester) async {
    await pumpApp(tester, storage: MemoryTokenStorage(), biometricOn: true);
    expect(find.byType(LoginScreen), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'a@b.co');
    await tester.enterText(fields.at(1), 'passw0rd');
    await tester.tap(find.widgetWithText(FilledButton, 'ورود'));
    await tester.pumpAndSettle();

    expect(find.byType(AppShell), findsOneWidget);
    expect(biometric.prompts, 0);
  });

  testWidgets('switch on the profile tab enables it', (tester) async {
    await pumpApp(tester, storage: savedSession());
    await tester.tap(find.text('پروفایل'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(biometric.prompts, 1);
    expect(find.text('ورود با اثر انگشت فعال شد.'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(PrefKeys.biometricEnabled), isTrue);
  });
}
