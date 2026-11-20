import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/core/platform/notification_permission.dart';
import 'package:soundify/core/storage/prefs.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/shared/widgets/track_tile.dart';

import 'helpers/fakes.dart';

void main() {
  Future<ProviderContainer> containerWith(
    FakeNotificationPermission permission,
  ) async {
    final c = ProviderContainer(
      overrides: [
        ...await appTestOverrides(notifications: permission),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('not granted → asks once, then never again', () async {
    final permission = FakeNotificationPermission(userAllows: false);
    final c = await containerWith(permission);
    final prompt = c.read(notificationPromptProvider);

    await prompt.askOnceIfNeeded();
    await prompt.askOnceIfNeeded();

    expect(permission.requests, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(PrefKeys.notificationPermissionAsked), isTrue);
  });

  test('already granted (or Android < 13) → no dialog', () async {
    final permission = FakeNotificationPermission(granted: true);
    final c = await containerWith(permission);

    await c.read(notificationPromptProvider).askOnceIfNeeded();

    expect(permission.requests, 0);
  });

  testWidgets('the first playback triggers the request', (tester) async {
    final permission = FakeNotificationPermission();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(
            tracks: FakeTracksRepository([fakeTrack('1'), fakeTrack('2')]),
            notifications: permission,
          ),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          tokenStorageProvider.overrideWithValue(
            MemoryTokenStorage()..tokens = FakeAuthRepository.tokens,
          ),
        ],
        child: const SoundifyApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(permission.requests, 0, reason: 'not before playing');

    await tester.tap(find.widgetWithText(TrackTile, 'Song 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TrackTile, 'Song 2'));
    await tester.pumpAndSettle();

    expect(permission.requests, 1);
  });
}
