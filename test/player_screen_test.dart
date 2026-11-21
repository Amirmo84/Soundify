import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/player/mini_player.dart';
import 'package:soundify/features/player/player_engine.dart';
import 'package:soundify/features/player/player_screen.dart';
import 'package:soundify/shared/widgets/track_tile.dart';

import 'helpers/fakes.dart';

void main() {
  late FakePlayerEngine player;
  late FakeFavoritesRepository favorites;
  late FakeDeviceVolume volume;

  /// Signed in, "Song 2" (of 3) playing, full player open.
  Future<void> openPlayer(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    player = FakePlayerEngine();
    volume = FakeDeviceVolume(0.6);
    final catalog = [
      for (var i = 1; i <= 3; i++) fakeTrack('$i', artist: 'Artist $i'),
    ];
    favorites = FakeFavoritesRepository()
      ..known.addAll({for (final t in catalog) t.id: t});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(
            tracks: FakeTracksRepository(catalog),
            player: player,
            favorites: favorites,
            volume: volume,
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
    await tester.tap(find.widgetWithText(TrackTile, 'Song 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MiniPlayer));
    await tester.pumpAndSettle();
  }

  /// The tabs stay rendered underneath the player, so look only inside it.
  Finder inPlayer(Finder f) =>
      find.descendant(of: find.byType(PlayerScreen), matching: f);

  Future<void> tapTooltip(WidgetTester tester, String tooltip) async {
    await tester.tap(inPlayer(find.byTooltip(tooltip)));
    await tester.pumpAndSettle();
  }

  testWidgets('mini player opens the full player with the current track', (
    tester,
  ) async {
    await openPlayer(tester);

    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(inPlayer(find.text('در حال پخش')), findsOneWidget);
    expect(inPlayer(find.text('Song 2')), findsOneWidget);
    expect(inPlayer(find.text('Artist 2 · Album')), findsOneWidget);
    expect(inPlayer(find.byTooltip('توقف')), findsOneWidget);
  });

  testWidgets('seek bar shows elapsed / total in Persian and seeks', (
    tester,
  ) async {
    await openPlayer(tester);
    player.emitPosition(
      const PositionData(
        position: Duration(seconds: 83),
        buffered: Duration(seconds: 120),
        duration: Duration(seconds: 245),
      ),
    );
    await tester.pumpAndSettle();

    expect(inPlayer(find.text('۱:۲۳')), findsOneWidget);
    expect(inPlayer(find.text('۴:۰۵')), findsOneWidget);
    final slider = tester.widget<Slider>(
      inPlayer(find.byKey(const Key('seekSlider'))),
    );
    expect(slider.value, 83000);
    expect(slider.secondaryTrackValue, 120000);

    // Drag the thumb to the end → seeks there on release.
    await tester.drag(
      inPlayer(find.byKey(const Key('seekSlider'))),
      const Offset(600, 0),
    );
    await tester.pumpAndSettle();
    expect(player.calls.last, startsWith('seek:'));
    expect(int.parse(player.calls.last.split(':').last), greaterThan(83));
  });

  testWidgets('pause / play, next, previous', (tester) async {
    await openPlayer(tester);

    await tapTooltip(tester, 'توقف');
    expect(player.playing, isFalse);
    await tapTooltip(tester, 'پخش');
    expect(player.playing, isTrue);

    await tapTooltip(tester, 'آهنگ بعدی');
    expect(inPlayer(find.text('Song 3')), findsOneWidget);

    player.position = Duration.zero;
    await tapTooltip(tester, 'آهنگ قبلی');
    expect(inPlayer(find.text('Song 2')), findsOneWidget);
  });

  testWidgets('shuffle and repeat toggle with clear labels', (tester) async {
    await openPlayer(tester);

    await tapTooltip(tester, 'پخش تصادفی: خاموش');
    expect(inPlayer(find.byTooltip('پخش تصادفی: روشن')), findsOneWidget);

    await tapTooltip(tester, 'تکرار: خاموش');
    expect(inPlayer(find.byTooltip('تکرار: همه')), findsOneWidget);
    await tapTooltip(tester, 'تکرار: همه');
    expect(inPlayer(find.byTooltip('تکرار: همین آهنگ')), findsOneWidget);
    expect(inPlayer(find.byIcon(Icons.repeat_one_rounded)), findsOneWidget);
  });

  testWidgets('like from the player', (tester) async {
    await openPlayer(tester);
    await tapTooltip(tester, 'افزودن به علاقه‌مندی‌ها');
    expect(favorites.requests, ['add:2']);
    expect(inPlayer(find.byTooltip('حذف از علاقه‌مندی‌ها')), findsOneWidget);
  });

  testWidgets('equalizer sheet (no Android effect in tests)', (tester) async {
    await openPlayer(tester);
    await tapTooltip(tester, 'اکولایزر');
    expect(find.text('اکولایزر'), findsWidgets);
    expect(find.text('اکولایزر در این دستگاه در دسترس نیست.'), findsOneWidget);
  });

  testWidgets('close returns to the tabs; still playing', (tester) async {
    await openPlayer(tester);
    await tapTooltip(tester, 'بستن');
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect(player.playing, isTrue);
  });

  testWidgets('swipe down far → closes (like the ⌄ button)', (tester) async {
    await openPlayer(tester);
    await tester.drag(inPlayer(find.text('در حال پخش')), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
  });

  testWidgets('quick flick down → closes', (tester) async {
    await openPlayer(tester);
    await tester.fling(
      inPlayer(find.text('در حال پخش')),
      const Offset(0, 120),
      1500,
    );
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsNothing);
  });

  testWidgets('short slow drag → springs back, stays open', (tester) async {
    await openPlayer(tester);
    final top = tester.getTopLeft(inPlayer(find.text('در حال پخش'))).dy;

    final gesture = await tester.startGesture(
      tester.getCenter(inPlayer(find.text('در حال پخش'))),
    );
    await gesture.moveBy(const Offset(0, 30));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    // Follows the finger while dragging.
    expect(
      tester.getTopLeft(inPlayer(find.text('در حال پخش'))).dy,
      greaterThan(top + 40),
    );
    await tester.pump(const Duration(seconds: 1)); // slow: no fling
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(tester.getTopLeft(inPlayer(find.text('در حال پخش'))).dy, top);
  });

  testWidgets('dragging the seek bar sideways does not close it', (
    tester,
  ) async {
    await openPlayer(tester);
    player.emitPosition(const PositionData(duration: Duration(seconds: 200)));
    await tester.pumpAndSettle();
    await tester.drag(
      inPlayer(find.byKey(const Key('seekSlider'))),
      const Offset(300, 40),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsOneWidget);
  });

  Slider volumeSlider(WidgetTester tester) =>
      tester.widget<Slider>(inPlayer(find.byKey(const Key('volumeSlider'))));

  testWidgets('volume slider shows the phone volume and changes it', (
    tester,
  ) async {
    await openPlayer(tester);
    expect(volumeSlider(tester).value, 0.6);
    expect(inPlayer(find.byIcon(Icons.volume_up_rounded)), findsOneWidget);

    // Drag to the far left → silent.
    await tester.drag(
      inPlayer(find.byKey(const Key('volumeSlider'))),
      const Offset(-800, 0),
    );
    await tester.pumpAndSettle();
    expect(volume.sets, isNotEmpty);
    expect(volume.level, 0);
    expect(volumeSlider(tester).value, 0);
    expect(inPlayer(find.byIcon(Icons.volume_off_rounded)), findsOneWidget);
    expect(find.byType(PlayerScreen), findsOneWidget); // didn't close
  });

  testWidgets('hardware volume buttons move the slider', (tester) async {
    await openPlayer(tester);
    volume.pressHardwareButton(0.2);
    await tester.pumpAndSettle();
    expect(volumeSlider(tester).value, 0.2);
    expect(inPlayer(find.byIcon(Icons.volume_down_rounded)), findsOneWidget);
  });

  testWidgets('speaker button mutes and restores the level', (tester) async {
    await openPlayer(tester);
    await tapTooltip(tester, 'بی‌صدا کردن');
    expect(volume.level, 0);
    await tapTooltip(tester, 'صدادار کردن');
    expect(volume.level, 0.6);
  });
}
