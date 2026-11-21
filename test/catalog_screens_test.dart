import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/home/artist_screen.dart';
import 'package:soundify/features/search/search_controller.dart';
import 'package:soundify/shared/widgets/track_tile.dart';

import 'helpers/fakes.dart';

void main() {
  late FakeTracksRepository tracks;
  late FakePlayerEngine player;

  setUp(() {
    player = FakePlayerEngine();
    // 40 tracks: even → Ebi, odd → Googoosh; pages of 10.
    tracks = FakeTracksRepository(
      [
        for (var i = 1; i <= 40; i++)
          fakeTrack('$i', artist: i.isEven ? 'Ebi' : 'Googoosh'),
      ],
      featuredTracks: [
        fakeTrack('f1', artist: 'Dariush'),
        fakeTrack('f2', artist: 'Dariush'),
      ],
    )..pageSize = 10;
  });

  /// Signed in, on the Home tab, on a phone-sized screen (Galaxy A51).
  Future<void> pumpHome(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...await appTestOverrides(tracks: tracks, player: player),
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

  group('Home', () {
    testWidgets('greeting, featured, artist chips, all tracks with count', (
      tester,
    ) async {
      await pumpHome(tester);

      expect(find.text('سلام amir!'), findsOneWidget);
      expect(find.text('منتخب‌ها'), findsOneWidget);
      expect(find.text('Song f1'), findsOneWidget);
      expect(find.text('خواننده‌ها'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'Dariush'), findsOneWidget);
      expect(find.text('همه آهنگ‌ها'), findsOneWidget);
      expect(find.text('۴۰ آهنگ'), findsOneWidget);
      expect(find.text('Song 1'), findsOneWidget);
    });

    testWidgets('scrolling down loads the next pages', (tester) async {
      await pumpHome(tester);
      // Only what's needed to fill the screen (+ prefetch), not everything.
      expect(tracks.calls.map((c) => c.page), isNot(contains(4)));

      await tester.scrollUntilVisible(
        find.text('Song 35'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(tracks.calls.map((c) => c.page), containsAllInOrder([1, 2, 3, 4]));
      expect(find.text('Song 35'), findsOneWidget);
    });

    testWidgets('first-page error → error view → retry', (tester) async {
      tracks.failNextList = FakeTracksRepository.serverError;
      await pumpHome(tester);

      expect(find.text('مشکلی پیش آمد'), findsOneWidget);
      expect(find.text('خطای سرور. کمی بعد دوباره تلاش کنید.'), findsOneWidget);
      expect(find.text('Song f1'), findsOneWidget, reason: 'featured still ok');

      await tester.tap(find.widgetWithText(FilledButton, 'تلاش مجدد'));
      await tester.pumpAndSettle();
      expect(find.text('Song 1'), findsOneWidget);
      expect(find.text('مشکلی پیش آمد'), findsNothing);
    });

    testWidgets('artist chip → artist page with that artist only', (
      tester,
    ) async {
      await pumpHome(tester);

      await tester.tap(find.widgetWithText(ActionChip, 'Ebi'));
      await tester.pumpAndSettle();

      expect(find.byType(ArtistScreen), findsOneWidget);
      expect(tracks.calls.last.artist, 'Ebi');
      expect(find.text('۲۰ آهنگ'), findsOneWidget);
      expect(find.text('Song 2'), findsOneWidget);
      expect(find.text('Song 1'), findsNothing);
      // Still inside the tabs.
      expect(find.text('جست‌وجو'), findsOneWidget);
    });

    testWidgets('tapping a track plays it, with the list as the queue', (
      tester,
    ) async {
      await pumpHome(tester);
      await tester.tap(find.widgetWithText(TrackTile, 'Song 2'));
      await tester.pumpAndSettle();
      expect(player.calls.take(2), ['load:${player.queue.length}@1', 'play']);
      expect(player.queue.first.id, '1');
    });
  });

  group('Search', () {
    Future<void> openSearch(WidgetTester tester) async {
      await pumpHome(tester);
      await tester.tap(find.text('جست‌وجو'));
      await tester.pumpAndSettle();
    }

    testWidgets('hint first; results 400 ms after typing stops', (
      tester,
    ) async {
      await openSearch(tester);
      expect(find.text('جست‌وجوی آهنگ'), findsOneWidget);
      final before = tracks.calls.length;

      await tester.enterText(find.byType(TextField), 'song 3');
      await tester.pump(const Duration(milliseconds: 300));
      expect(tracks.calls.length, before, reason: 'still debouncing');

      await tester.pump(SearchQuery.debounce);
      await tester.pumpAndSettle();
      expect(tracks.calls.last.query, 'song 3');
      // "Song 3", "Song 30".."Song 39"
      expect(find.text('۱۱ نتیجه'), findsOneWidget);
      expect(find.text('Song 3'), findsOneWidget);
    });

    testWidgets('one letter → asks for more; no request', (tester) async {
      await openSearch(tester);
      final before = tracks.calls.length;

      await tester.enterText(find.byType(TextField), 'e');
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('حداقل ۲ حرف وارد کنید.'), findsOneWidget);
      expect(tracks.calls.length, before);
    });

    testWidgets('no matches → empty view', (tester) async {
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pump(SearchQuery.debounce);
      await tester.pumpAndSettle();

      expect(find.text('نتیجه‌ای یافت نشد'), findsOneWidget);
    });

    testWidgets('search by artist name; clear button resets', (tester) async {
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'googoosh');
      await tester.pump(SearchQuery.debounce);
      await tester.pumpAndSettle();
      expect(find.text('۲۰ نتیجه'), findsOneWidget);

      await tester.tap(find.byTooltip('پاک کردن'));
      await tester.pumpAndSettle();
      expect(find.text('جست‌وجوی آهنگ'), findsOneWidget);
    });
  });
}
