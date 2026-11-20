import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/data/repositories/favorites_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';
import 'package:soundify/features/favorites/favorite_button.dart';
import 'package:soundify/features/favorites/favorites_controller.dart';
import 'package:soundify/shared/widgets/track_tile.dart';

import 'helpers/fake_server.dart';
import 'helpers/fakes.dart';

Map<String, dynamic> trackJson(String id) => {
      'id': id,
      'title': 'Song $id',
      'artist': 'Ebi',
      'album': 'A',
      'cover_url': '',
      'duration': 200,
      'stream_url': '',
      'is_favorite': false,
    };

void main() {
  group('FavoritesRepository', () {
    FavoritesRepository repoFor(FakeServer s) => FavoritesRepository(
          Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = s,
        );

    test('parses the real paged response of plain tracks', () {
      final t = FavoritesRepository.parseFavorites({
        'count': 1,
        'next': null,
        'previous': null,
        'results': [
          {
            'id': 'H6D4',
            'title': 'Song',
            'artist': 'Ebi',
            'album': 'A',
            'cover_url': '',
            'duration': 200,
            'stream_url': '',
          },
        ],
      });
      expect(t.single.id, 'H6D4');
      expect(t.single.isFavorite, isTrue, reason: 'no is_favorite in items');
    });

    test('unexpected body → empty list', () {
      expect(FavoritesRepository.parseFavorites(null), isEmpty);
      expect(FavoritesRepository.parseFavorites('x'), isEmpty);
    });

    test('list() follows pages', () async {
      final server = FakeServer((o, _) async {
        final page = o.queryParameters['page'];
        return (
          200,
          {
            'count': 2,
            'next': page == 1 ? 'next' : null,
            'results': [trackJson('p$page')],
          },
        );
      });
      final ids = (await repoFor(server).list()).map((t) => t.id);
      expect(ids, ['p1', 'p2']);
    });

    test('add sends {track_id}; 409 (already liked) is fine', () async {
      Object? body;
      final server = FakeServer((o, b) async {
        body = b;
        return (409, {'error': {'code': 'conflict', 'message': 'x'}});
      });
      await repoFor(server).add('42');
      expect(server.requests.single.method, 'POST');
      expect(server.requests.single.path, '/favorites/');
      expect(body, {'track_id': '42'});
    });

    test('remove → DELETE /favorites/:id/; 404 (already gone) is fine',
        () async {
      final server = FakeServer((o, _) async => (404, {'error': {}}));
      await repoFor(server).remove('42');
      expect(server.requests.single.method, 'DELETE');
      expect(server.requests.single.path, '/favorites/42/');
    });

    test('other errors → ApiException', () async {
      final server = FakeServer((o, _) async => (500, {'error': {}}));
      await expectLater(
        repoFor(server).add('1'),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('favoritesProvider', () {
    late FakeFavoritesRepository repo;
    late MemoryTokenStorage storage;
    late ProviderContainer container;

    setUp(() {
      repo = FakeFavoritesRepository([fakeTrack('1')]);
      storage = MemoryTokenStorage()..tokens = FakeAuthRepository.tokens;
      container = ProviderContainer(
        overrides: [
          favoritesRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          tokenStorageProvider.overrideWithValue(storage),
        ],
      );
      container.listen(favoritesProvider, (_, _) {});
    });
    tearDown(() => container.dispose());

    Future<List<String>> ids() async =>
        (await container.read(favoritesProvider.future))
            .map((t) => t.id)
            .toList();

    test('signed in → loads; signed out → empty', () async {
      expect(await ids(), ['1']);

      await container.read(authControllerProvider.notifier).logout();
      await Future<void>.delayed(Duration.zero); // rebuild is scheduled
      expect(await ids(), isEmpty);
    });

    test('like is optimistic, then sent to the server', () async {
      await ids();
      repo.delay = const Duration(milliseconds: 20);

      final pending = container
          .read(favoritesProvider.notifier)
          .toggle(fakeTrack('2'));
      // Already updated, before the server answered.
      expect(container.read(isFavoriteProvider(fakeTrack('2'))), isTrue);
      expect(container.read(favoritesProvider).value!.first.id, '2');

      await pending;
      expect(repo.requests, ['add:2']);
    });

    test('unlike removes it and calls DELETE', () async {
      await ids();
      await container.read(favoritesProvider.notifier).toggle(fakeTrack('1'));
      expect(container.read(isFavoriteProvider(fakeTrack('1'))), isFalse);
      expect(repo.requests, ['remove:1']);
    });

    test('server error → rolled back and rethrown', () async {
      await ids();
      repo.failNext = FakeTracksRepository.serverError;

      await expectLater(
        container.read(favoritesProvider.notifier).toggle(fakeTrack('2')),
        throwsA(isA<ApiException>()),
      );
      expect(container.read(isFavoriteProvider(fakeTrack('2'))), isFalse);
      expect(await ids(), ['1']);
    });

    test('double tap while the request runs is ignored', () async {
      await ids();
      repo.delay = const Duration(milliseconds: 20);
      final notifier = container.read(favoritesProvider.notifier);

      await Future.wait([
        notifier.toggle(fakeTrack('2')),
        notifier.toggle(fakeTrack('2')),
      ]);

      expect(repo.requests, ['add:2']);
      expect(container.read(isFavoriteProvider(fakeTrack('2'))), isTrue);
    });

    test('before the list loads, the catalog flag is used', () {
      final c = ProviderContainer(
        overrides: [
          favoritesRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          tokenStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(c.dispose);
      final liked = fakeTrack('9').copyWith(isFavorite: true);
      expect(c.read(isFavoriteProvider(liked)), isTrue);
    });
  });

  group('screens', () {
    late FakeFavoritesRepository favorites;

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final catalog = [for (var i = 1; i <= 5; i++) fakeTrack('$i')];
      favorites = FakeFavoritesRepository()
        ..known.addAll({for (final t in catalog) t.id: t});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...await appTestOverrides(
              tracks: FakeTracksRepository(catalog),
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
    }

    Finder heartOf(String title) => find.descendant(
          of: find.widgetWithText(TrackTile, title),
          matching: find.byType(FavoriteButton),
        );

    Future<void> openFavorites(WidgetTester tester) async {
      await tester.tap(find.text('کتابخانه'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('علاقه‌مندی‌ها'));
      await tester.pumpAndSettle();
    }

    testWidgets('empty favorites tab', (tester) async {
      await pumpApp(tester);
      await openFavorites(tester);
      expect(find.text('هنوز آهنگی را لایک نکرده‌اید'), findsOneWidget);
    });

    testWidgets('like on Home → appears in the favorites tab',
        (tester) async {
      await pumpApp(tester);

      await tester.tap(heartOf('Song 2'));
      await tester.pumpAndSettle();
      expect(favorites.requests, ['add:2']);
      expect(
        find.descendant(
          of: heartOf('Song 2'),
          matching: find.byIcon(Icons.favorite_rounded),
        ),
        findsOneWidget,
      );

      expect(
        find.text('«Song 2» به علاقه‌مندی‌ها اضافه شد.'),
        findsOneWidget,
        reason: 'green confirmation after liking',
      );

      await openFavorites(tester);
      expect(find.text('۱ آهنگ'), findsOneWidget);
      expect(find.widgetWithText(TrackTile, 'Song 2'), findsOneWidget);
    });

    testWidgets('unlike in the tab removes it; undo brings it back',
        (tester) async {
      await pumpApp(tester);
      await tester.tap(heartOf('Song 3'));
      await tester.pumpAndSettle();
      await openFavorites(tester);

      await tester.tap(heartOf('Song 3'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TrackTile, 'Song 3'), findsNothing);
      expect(find.textContaining('از علاقه‌مندی‌ها حذف شد'), findsOneWidget);

      await tester.tap(find.text('بازگرداندن'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TrackTile, 'Song 3'), findsOneWidget);
      expect(favorites.requests, ['add:3', 'remove:3', 'add:3']);
    });

    testWidgets('failed like flips back with an error message',
        (tester) async {
      await pumpApp(tester);
      favorites.failNext = FakeTracksRepository.serverError;

      await tester.tap(heartOf('Song 1'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: heartOf('Song 1'),
          matching: find.byIcon(Icons.favorite_border_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('خطای سرور. کمی بعد دوباره تلاش کنید.'), findsOneWidget);
    });

    testWidgets('unlike on Home also offers undo', (tester) async {
      await pumpApp(tester);
      await tester.tap(heartOf('Song 4'));
      await tester.pumpAndSettle();

      await tester.tap(heartOf('Song 4'));
      await tester.pumpAndSettle();
      expect(find.text('«Song 4» از علاقه‌مندی‌ها حذف شد.'), findsOneWidget);

      await tester.tap(find.text('بازگرداندن'));
      await tester.pumpAndSettle();
      expect(favorites.requests, ['add:4', 'remove:4', 'add:4']);
    });

    testWidgets('message still shows when the server is slow and the row '
        'is gone (favorites tab)', (tester) async {
      await pumpApp(tester);
      await tester.tap(heartOf('Song 5'));
      await tester.pumpAndSettle();
      await openFavorites(tester);
      favorites.delay = const Duration(milliseconds: 300);

      await tester.tap(heartOf('Song 5'));
      await tester.pump(); // row removed at once (optimistic)
      expect(find.widgetWithText(TrackTile, 'Song 5'), findsNothing);
      await tester.pump(const Duration(milliseconds: 400)); // server answers
      await tester.pumpAndSettle();

      expect(find.text('«Song 5» از علاقه‌مندی‌ها حذف شد.'), findsOneWidget);
    });
  });
}
