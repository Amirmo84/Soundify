import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/core/security/device_security.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/shared/widgets/device_security_widgets.dart';

import 'helpers/fakes.dart';

void main() {
  group('SecurityLevel', () {
    test('nothing found → secure', () {
      expect(FakeDeviceSecurityService.secure.level, SecurityLevel.secure);
    });

    test('root or emulator → insecure', () {
      expect(
        const DeviceSecurityReport(rooted: true).level,
        SecurityLevel.insecure,
      );
      expect(
        const DeviceSecurityReport(emulator: true, developerMode: true).level,
        SecurityLevel.insecure,
      );
    });

    test('developer mode / USB debugging / external storage → warning', () {
      for (final r in const [
        DeviceSecurityReport(developerMode: true),
        DeviceSecurityReport(usbDebugging: true),
        DeviceSecurityReport(externalStorage: true),
      ]) {
        expect(r.level, SecurityLevel.warning);
      }
    });

    test('checks that could not run (null) do not raise alarms', () {
      expect(const DeviceSecurityReport().level, SecurityLevel.secure);
    });
  });

  Future<void> pumpApp(
    WidgetTester tester,
    DeviceSecurityReport report, {
    bool signedIn = false,
  }) async {
    final storage = MemoryTokenStorage();
    if (signedIn) storage.tokens = FakeAuthRepository.tokens;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(deviceSecurity: report),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          tokenStorageProvider.overrideWithValue(storage),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('rooted device → red banner on the login screen',
      (tester) async {
    await pumpApp(tester, const DeviceSecurityReport(rooted: true));
    expect(
      find.textContaining('این دستگاه روت شده است'),
      findsOneWidget,
    );
  });

  testWidgets('emulator → banner names the emulator', (tester) async {
    await pumpApp(tester, const DeviceSecurityReport(emulator: true));
    expect(
      find.textContaining('شبیه‌ساز'),
      findsOneWidget,
    );
  });

  testWidgets('secure device or warnings only → no banner', (tester) async {
    await pumpApp(
      tester,
      const DeviceSecurityReport(
        rooted: false,
        emulator: false,
        developerMode: true,
        usbDebugging: true,
      ),
    );
    expect(find.byIcon(Icons.gpp_bad_outlined), findsNothing);
  });

  testWidgets('status card lists each check (developer phone)',
      (tester) async {
    await pumpApp(
      tester,
      const DeviceSecurityReport(
        rooted: false,
        emulator: false,
        developerMode: true,
        usbDebugging: true,
        externalStorage: false,
      ),
      signedIn: true,
    );
    await tester.tap(find.text('پروفایل'));
    await tester.pumpAndSettle();
    // The profile is a lazy list: scroll until the card is built.
    await tester.scrollUntilVisible(find.byType(DeviceSecurityCard), 300);

    expect(find.text('دستگاه امن است، با چند هشدار'), findsOneWidget);
    expect(find.text('شناسایی نشد'), findsNWidgets(3));
    expect(find.text('شناسایی شد'), findsNWidgets(2));
  });
}
