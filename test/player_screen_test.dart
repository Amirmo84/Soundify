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

  /// Signed in, "Song 2" (of 3) playing, full player open.
  Future<void> openPlayer(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    player = FakePlayerEngine();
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

  Future<void> tapTooltip(WidgetTester tester, String tooltip) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }

  testWidgets('mini player opens the full player with the current track',
      (tester) async {
    await openPlayer(tester);

    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(find.text('در حال پخش'), findsOneWidget);
    expect(find.text('Song 2'), findsOneWidget);
    expect(find.text('Artist 2 · Album'), findsOneWidget);
    expect(find.byTooltip('توقف'), findsOneWidget);
  });

  testWidgets('seek bar shows elapsed / total in Persian and seeks',
      (tester) async {
    await openPlayer(tester);
    player.emitPosition(
      const PositionData(
        position: Duration(seconds: 83),
        buffered: Duration(seconds: 120),
        duration: Duration(seconds: 245),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('۱:۲۳'), findsOneWidget);
    expect(find.text('۴:۰۵'), findsOneWidget);
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.value, 83000);
    expect(slider.secondaryTrackValue, 120000);

    // Drag the thumb to the end → seeks there on release.
    await tester.drag(find.byType(Slider), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(player.calls.last, startsWith('seek:'));
    expect(
      int.parse(player.calls.last.split(':').last),
      greaterThan(83),
    );
  });

  testWidgets('pause / play, next, previous', (tester) async {
    await openPlayer(tester);

    await tapTooltip(tester, 'توقف');
    expect(player.playing, isFalse);
    await tapTooltip(tester, 'پخش');
    expect(player.playing, isTrue);

    await tapTooltip(tester, 'آهنگ بعدی');
    expect(find.text('Song 3'), findsOneWidget);

    player.position = Duration.zero;
    await tapTooltip(tester, 'آهنگ قبلی');
    expect(find.text('Song 2'), findsOneWidget);
  });

  testWidgets('shuffle and repeat toggle with clear labels', (tester) async {
    await openPlayer(tester);

    await tapTooltip(tester, 'پخش تصادفی: خاموش');
    expect(find.byTooltip('پخش تصادفی: روشن'), findsOneWidget);

    await tapTooltip(tester, 'تکرار: خاموش');
    expect(find.byTooltip('تکرار: همه'), findsOneWidget);
    await tapTooltip(tester, 'تکرار: همه');
    expect(find.byTooltip('تکرار: همین آهنگ'), findsOneWidget);
    expect(find.byIcon(Icons.repeat_one_rounded), findsOneWidget);
  });

  testWidgets('like from the player', (tester) async {
    await openPlayer(tester);
    await tapTooltip(tester, 'افزودن به علاقه‌مندی‌ها');
    expect(favorites.requests, ['add:2']);
    expect(find.byTooltip('حذف از علاقه‌مندی‌ها'), findsOneWidget);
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
}
