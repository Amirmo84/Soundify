import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/data/repositories/tracks_repository.dart';
import 'package:soundify/features/home/home_providers.dart';
import 'package:soundify/features/search/search_controller.dart';
import 'package:soundify/features/tracks/track_list_controller.dart';

import 'helpers/fakes.dart';

void main() {
  late FakeTracksRepository repo;
  late ProviderContainer container;

  setUp(() {
    // 8 tracks → pages of 3: [1,2,3] [4,5,6] [7,8]
    repo = FakeTracksRepository([
      for (var i = 1; i <= 8; i++)
        fakeTrack('$i', artist: i.isEven ? 'Ebi' : 'Googoosh'),
    ]);
    container = ProviderContainer(
      overrides: [tracksRepositoryProvider.overrideWithValue(repo)],
    );
  });
  tearDown(() => container.dispose());

  /// Keeps an auto-disposed list alive, like a screen showing it.
  ProviderSubscription<AsyncValue<TrackListState>> watch(TrackQuery q) =>
      container.listen(trackListProvider(q), (_, _) {});

  TrackListController ctrl(TrackQuery q) =>
      container.read(trackListProvider(q).notifier);

  List<String> ids(TrackQuery q) => container
      .read(trackListProvider(q))
      .requireValue
      .items
      .map((t) => t.id)
      .toList();

  group('trackListProvider (paging)', () {
    test('first page, then loadMore appends until the end', () async {
      watch(TrackQuery.all);
      final first = await container.read(
        trackListProvider(TrackQuery.all).future,
      );
      expect(first.items.map((t) => t.id), ['1', '2', '3']);
      expect(first.hasMore, isTrue);
      expect(first.totalCount, 8);

      await ctrl(TrackQuery.all).loadMore();
      expect(ids(TrackQuery.all), ['1', '2', '3', '4', '5', '6']);

      await ctrl(TrackQuery.all).loadMore();
      final last = container
          .read(trackListProvider(TrackQuery.all))
          .requireValue;
      expect(last.items, hasLength(8));
      expect(last.hasMore, isFalse);

      await ctrl(TrackQuery.all).loadMore(); // nothing left → no request
      expect(repo.calls.map((c) => c.page), [1, 2, 3]);
    });

    test('loadMore while a page is loading is ignored', () async {
      watch(TrackQuery.all);
      await container.read(trackListProvider(TrackQuery.all).future);
      repo.delay = const Duration(milliseconds: 20);

      await Future.wait([
        ctrl(TrackQuery.all).loadMore(),
        ctrl(TrackQuery.all).loadMore(),
      ]);

      expect(repo.calls.where((c) => c.page == 2), hasLength(1));
      expect(ids(TrackQuery.all), hasLength(6));
    });

    test('duplicate tracks across pages are shown once', () async {
      watch(TrackQuery.all);
      await container.read(trackListProvider(TrackQuery.all).future);
      // The catalog shifts: track 3 moves onto page 2.
      repo.catalog.insert(3, fakeTrack('3'));

      await ctrl(TrackQuery.all).loadMore();

      expect(ids(TrackQuery.all), ['1', '2', '3', '4', '5']);
    });

    test('load-more error keeps the items; retry clears it', () async {
      watch(TrackQuery.all);
      await container.read(trackListProvider(TrackQuery.all).future);
      repo.failNext = FakeTracksRepository.serverError;

      await ctrl(TrackQuery.all).loadMore();
      var s = container.read(trackListProvider(TrackQuery.all)).requireValue;
      expect(s.items, hasLength(3));
      expect(s.loadMoreError?.statusCode, 500);
      expect(s.isLoadingMore, isFalse);

      await ctrl(TrackQuery.all).loadMore(); // the retry button
      s = container.read(trackListProvider(TrackQuery.all)).requireValue;
      expect(s.items, hasLength(6));
      expect(s.loadMoreError, isNull);
    });

    test('first-page error → AsyncError; refresh recovers', () async {
      repo.failNext = FakeTracksRepository.serverError;
      watch(TrackQuery.all);
      await expectLater(
        container.read(trackListProvider(TrackQuery.all).future),
        throwsA(isA<ApiException>()),
      );
      expect(
        container.read(trackListProvider(TrackQuery.all)).hasError,
        isTrue,
      );

      await ctrl(TrackQuery.all).refresh();
      expect(ids(TrackQuery.all), ['1', '2', '3']);
    });

    test('refresh starts again from page 1', () async {
      watch(TrackQuery.all);
      await container.read(trackListProvider(TrackQuery.all).future);
      await ctrl(TrackQuery.all).loadMore();
      repo.catalog.insert(0, fakeTrack('new'));

      await ctrl(TrackQuery.all).refresh();

      expect(ids(TrackQuery.all), ['new', '1', '2']);
      expect(
        container.read(trackListProvider(TrackQuery.all)).requireValue.page,
        1,
      );
    });

    test('a page that arrives after a refresh is dropped', () async {
      watch(TrackQuery.all);
      await container.read(trackListProvider(TrackQuery.all).future);
      repo.delay = const Duration(milliseconds: 30);

      final slowMore = ctrl(TrackQuery.all).loadMore(); // page 2, in flight
      final refresh = ctrl(TrackQuery.all).refresh();
      await Future.wait([slowMore, refresh]);

      expect(ids(TrackQuery.all), ['1', '2', '3']);
    });

    test('search and artist are passed to the repository', () async {
      const q = TrackQuery(search: 'song 1', artist: 'Googoosh');
      watch(q);
      await container.read(trackListProvider(q).future);
      expect(repo.calls.single.query, 'song 1');
      expect(repo.calls.single.artist, 'Googoosh');
      expect(ids(q), ['1']);
    });

    test('disposing a list cancels its request', () async {
      repo.delay = const Duration(milliseconds: 30);
      const q = TrackQuery(search: 'eb');
      final sub = watch(q);
      await Future<void>.delayed(Duration.zero);
      final token = repo.calls.single.token!;

      sub.close(); // nothing shows this query any more
      await Future<void>.delayed(Duration.zero);

      expect(token.isCancelled, isTrue);
    });
  });

  group('searchQueryProvider (debounce)', () {
    test('typing fast → one query, 400 ms after the last keystroke', () {
      fakeAsync((async) {
        final query = container.read(searchQueryProvider.notifier);
        final seen = <String>[];
        container.listen(searchQueryProvider, (_, next) => seen.add(next));

        query.onChanged('e');
        async.elapse(const Duration(milliseconds: 100));
        query.onChanged('eb');
        async.elapse(const Duration(milliseconds: 100));
        query.onChanged('ebi');
        async.elapse(const Duration(milliseconds: 399));
        expect(container.read(searchQueryProvider), '');

        async.elapse(const Duration(milliseconds: 1));
        expect(container.read(searchQueryProvider), 'ebi');
        expect(seen, ['ebi']);
      });
    });

    test('too short or cleared → empty immediately', () {
      fakeAsync((async) {
        final query = container.read(searchQueryProvider.notifier);
        query.onChanged('ebi');
        async.elapse(SearchQuery.debounce);
        expect(container.read(searchQueryProvider), 'ebi');

        query.onChanged('e');
        expect(container.read(searchQueryProvider), '');

        query.onChanged('ebi');
        async.elapse(SearchQuery.debounce);
        query.clear();
        expect(container.read(searchQueryProvider), '');
      });
    });

    test('submit skips the wait; input is normalized', () {
      final query = container.read(searchQueryProvider.notifier);
      query.submit('  Ebi   Live  ۲۰۲۴ ');
      expect(container.read(searchQueryProvider), 'Ebi Live 2024');
    });

    test('changing the query cancels the old search request', () async {
      repo.delay = const Duration(milliseconds: 30);
      // A screen: always watches the results of the *current* query.
      ProviderSubscription<AsyncValue<TrackListState>>? results;
      void show(String q) {
        results?.close();
        results = watch(TrackQuery(search: q));
      }

      show('eb');
      await Future<void>.delayed(Duration.zero);
      show('ebi');
      await Future<void>.delayed(Duration.zero);

      expect(repo.calls.map((c) => c.query), ['eb', 'ebi']);
      expect(repo.calls.first.token!.isCancelled, isTrue);
      expect(repo.calls.last.token!.isCancelled, isFalse);
      results?.close();
    });
  });

  group('home', () {
    test('featured tracks', () async {
      repo.featuredTracks = [fakeTrack('f1'), fakeTrack('f2')];
      final featured = await container.read(featuredTracksProvider.future);
      expect(featured.map((t) => t.id), ['f1', 'f2']);
    });

    test(
      'artists: most frequent first, from featured + loaded tracks',
      () async {
        repo.featuredTracks = [
          fakeTrack('f1', artist: 'Dariush'),
          fakeTrack('f2', artist: 'Dariush'),
          fakeTrack('f3', artist: 'Dariush'),
        ];
        watch(TrackQuery.all);
        container.listen(homeArtistsProvider, (_, _) {});
        await container.read(featuredTracksProvider.future);
        await container.read(trackListProvider(TrackQuery.all).future);

        // featured: Dariush ×3; page 1: Googoosh ×2 (1, 3), Ebi ×1 (2)
        expect(container.read(homeArtistsProvider), [
          'Dariush',
          'Googoosh',
          'Ebi',
        ]);
      },
    );

    test('topArtists ignores blanks and respects the limit', () {
      final tracks = [
        fakeTrack('1', artist: ' '),
        fakeTrack('2', artist: 'A'),
        fakeTrack('3', artist: 'B'),
        fakeTrack('4', artist: 'B'),
      ];
      expect(topArtists(tracks), ['B', 'A']);
      expect(topArtists(tracks, limit: 1), ['B']);
    });
  });
}
