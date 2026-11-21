import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/player/mini_player.dart';
import 'package:soundify/features/player/player_engine.dart';
import 'package:soundify/shared/widgets/track_tile.dart';

import 'helpers/fakes.dart';

void main() {
  late FakePlayerEngine player;

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    player = FakePlayerEngine();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(
            tracks: FakeTracksRepository([
              for (var i = 1; i <= 3; i++) fakeTrack('$i', artist: 'Artist $i'),
            ]),
            player: player,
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
  }

  Finder inMini(Finder f) =>
      find.descendant(of: find.byType(MiniPlayer), matching: f);

  Future<void> playSong(WidgetTester tester, String title) async {
    await tester.tap(find.widgetWithText(TrackTile, title));
    await tester.pumpAndSettle();
  }

  testWidgets('hidden until something plays; then title, artist, pause', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(inMini(find.byType(Row)), findsNothing);

    await playSong(tester, 'Song 2');

    expect(inMini(find.text('Song 2')), findsOneWidget);
    expect(inMini(find.text('Artist 2')), findsOneWidget);
    expect(inMini(find.byTooltip('توقف')), findsOneWidget); // playing
  });

  testWidgets('play / pause and next from the mini player', (tester) async {
    await pumpApp(tester);
    await playSong(tester, 'Song 1');

    await tester.tap(inMini(find.byTooltip('توقف')));
    await tester.pumpAndSettle();
    expect(player.playing, isFalse);
    expect(inMini(find.byTooltip('پخش')), findsOneWidget);

    await tester.tap(inMini(find.byTooltip('آهنگ بعدی')));
    await tester.pumpAndSettle();
    expect(inMini(find.text('Song 2')), findsOneWidget);
  });

  testWidgets('next is disabled on the last track', (tester) async {
    await pumpApp(tester);
    await playSong(tester, 'Song 3');
    final next = tester.widget<IconButton>(
      inMini(find.widgetWithIcon(IconButton, Icons.skip_next_rounded)),
    );
    expect(next.onPressed, isNull);
  });

  testWidgets('progress line follows the position', (tester) async {
    await pumpApp(tester);
    await playSong(tester, 'Song 1');

    player.emitPosition(
      const PositionData(
        position: Duration(seconds: 30),
        duration: Duration(seconds: 120),
      ),
    );
    await tester.pumpAndSettle();

    final bar = tester.widget<LinearProgressIndicator>(
      inMini(find.byType(LinearProgressIndicator)),
    );
    expect(bar.value, closeTo(0.25, 0.001));
  });

  testWidgets('stays visible across tabs', (tester) async {
    await pumpApp(tester);
    await playSong(tester, 'Song 1');

    await tester.tap(find.text('پروفایل'));
    await tester.pumpAndSettle();
    expect(inMini(find.text('Song 1')), findsOneWidget);
  });

  testWidgets('the playing track is highlighted in the list', (tester) async {
    await pumpApp(tester);
    await playSong(tester, 'Song 2');

    final tile = tester.widget<TrackTile>(
      find.widgetWithText(TrackTile, 'Song 2'),
    );
    final other = tester.widget<TrackTile>(
      find.widgetWithText(TrackTile, 'Song 1'),
    );
    expect(tile.isCurrent, isTrue);
    expect(other.isCurrent, isFalse);
    expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
  });

  testWidgets('a failing track shows an error message', (tester) async {
    await pumpApp(tester);
    await playSong(tester, 'Song 1');

    player.emitFailure();
    await tester.pumpAndSettle();
    expect(find.textContaining('اتصال اینترنت را بررسی کنید'), findsOneWidget);
  });

  testWidgets('load failure on tap shows an error message', (tester) async {
    await pumpApp(tester);
    player.failNextLoad = true;
    await playSong(tester, 'Song 1');
    expect(find.textContaining('اتصال اینترنت را بررسی کنید'), findsOneWidget);
  });
}
