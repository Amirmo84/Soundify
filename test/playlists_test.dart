import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/app.dart';
import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/models/playlist.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/data/repositories/playlists_repository.dart';
import 'package:soundify/features/playlists/playlist_screen.dart';
import 'package:soundify/features/playlists/playlists_controller.dart';
import 'package:soundify/shared/widgets/track_tile.dart';

import 'helpers/fake_server.dart';
import 'helpers/fakes.dart';

void main() {
  group('Playlist.fromJson (documented shapes)', () {
    test('Playlist: list item / create / PATCH', () {
      final p = Playlist.fromJson({
        'id': 1,
        'name': 'My Favorites',
        'description': 'Best tracks to study Flutter',
        'is_public': false,
        'track_count': 2,
        'created_at': '2026-11-13 12:00:00',
        'updated_at': '2026-11-13 12:00:00',
      });
      expect(p.id, '1');
      expect(p.name, 'My Favorites');
      expect(p.trackCount, 2);
      expect(p.tracks, isNull);
      expect(p.coverUrl, isEmpty);
    });

    test('PlaylistDetail: tracks ordered by position; cover from first', () {
      Map<String, dynamic> t(String id, int position) => {
        'id': id,
        'title': 'Yellow',
        'artist': 'Coldplay',
        'album': 'Parachutes',
        'cover_url': 'https://c/$id',
        'duration': 267,
        'stream_url': 'https://s/$id',
        'position': position,
      };
      final p = Playlist.fromJson({
        'id': 1,
        'name': 'My Favorites',
        'description': '',
        'is_public': false,
        'track_count': 2,
        'tracks': [t('B', 1), t('A', 0)],
      });
      expect(p.tracks!.map((t) => t.id), ['A', 'B']);
      expect(p.coverUrl, 'https://c/A');
      expect(p.trackCount, 2);
    });
  });

  group('PlaylistsRepository requests', () {
    late FakeServer server;
    late PlaylistsRepository repo;
    Object? lastBody;

    setUp(() {
      server = FakeServer((o, body) async {
        lastBody = body;
        if (o.method == 'GET' && o.path == '/playlists/') {
          return (
            200,
            {
              'count': 1,
              'next': null,
              'results': [
                {'id': 1, 'name': 'A', 'track_count': 0},
              ],
            },
          );
        }
        if (o.path.endsWith('/tracks/') && o.method == 'POST') {
          return (
            409,
            {
              'error': {'code': 'conflict', 'message': 'x'},
            },
          );
        }
        if (o.method == 'DELETE') return (204, null);
        return (201, {'id': 9, 'name': 'New', 'description': ''});
      });
      repo = PlaylistsRepository(
        Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = server,
      );
    });

    test('list', () async {
      expect((await repo.list()).single.name, 'A');
    });

    test('create → POST /playlists/ {name, description}', () async {
      final p = await repo.create(name: 'New', description: 'd');
      expect(server.requests.last.method, 'POST');
      expect(server.requests.last.path, '/playlists/');
      expect(lastBody, {'name': 'New', 'description': 'd', 'is_public': false});
      expect(p.id, '9');
    });

    test('update → PATCH /playlists/:id/', () async {
      await repo.update('9', name: 'N', description: 'D');
      expect(server.requests.last.method, 'PATCH');
      expect(server.requests.last.path, '/playlists/9/');
      expect(lastBody, {'name': 'N', 'description': 'D'});
    });

    test('delete → DELETE /playlists/:id/', () async {
      await repo.delete('9');
      expect(server.requests.last.method, 'DELETE');
      expect(server.requests.last.path, '/playlists/9/');
    });

    test('addTrack → POST {track_id}; 409 → false', () async {
      expect(await repo.addTrack('9', 't1'), isFalse);
      expect(server.requests.last.path, '/playlists/9/tracks/');
      expect(lastBody, {'track_id': 't1'});
    });

    test('removeTrack → DELETE /playlists/:id/tracks/:trackId/', () async {
      await repo.removeTrack('9', 't1');
      expect(server.requests.last.path, '/playlists/9/tracks/t1/');
    });
  });

  group('playlist state', () {
    late FakePlaylistsRepository repo;
    late ProviderContainer container;

    setUp(() {
      repo = FakePlaylistsRepository();
      container = ProviderContainer(
        overrides: [
          playlistsRepositoryProvider.overrideWithValue(repo),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          tokenStorageProvider.overrideWithValue(
            MemoryTokenStorage()..tokens = FakeAuthRepository.tokens,
          ),
        ],
      );
      container.listen(playlistsProvider, (_, _) {});
    });
    tearDown(() => container.dispose());

    PlaylistsController ctrl() => container.read(playlistsProvider.notifier);
    Future<List<Playlist>> lists() => container.read(playlistsProvider.future);

    test('create adds it to the top', () async {
      repo.seed('Old');
      await lists();
      await ctrl().create(name: 'New', description: 'd');
      expect((await lists()).map((p) => p.name), ['New', 'Old']);
    });

    test('edit is instant; rolled back on error', () async {
      final id = repo.seed('Old');
      final p = (await lists()).single;

      await ctrl().edit(p, name: 'Renamed', description: '');
      expect((await lists()).single.name, 'Renamed');
      expect(repo.requests.last, 'update:$id:Renamed');

      repo.failNext = FakeTracksRepository.serverError;
      await expectLater(
        ctrl().edit((await lists()).single, name: 'X', description: ''),
        throwsA(isA<ApiException>()),
      );
      expect((await lists()).single.name, 'Renamed');
    });

    test('delete; rolled back on error', () async {
      repo
        ..seed('A')
        ..seed('B');
      final all = await lists();

      repo.failNext = FakeTracksRepository.serverError;
      await expectLater(ctrl().delete(all.first), throwsA(isA<ApiException>()));
      expect(await lists(), hasLength(2));

      await ctrl().delete(all.first);
      expect((await lists()).map((p) => p.name), ['A']);
    });

    test('addTrack bumps the count; adding twice → false', () async {
      repo.seed('Mix');
      final p = (await lists()).single;

      expect(await ctrl().addTrack(p, fakeTrack('1')), isTrue);
      expect((await lists()).single.trackCount, 1);
      expect(await ctrl().addTrack(p, fakeTrack('1')), isFalse);
      expect((await lists()).single.trackCount, 1);
    });

    test('detail: tracks; removing one updates detail and list', () async {
      final id = repo.seed('Mix', tracks: [fakeTrack('1'), fakeTrack('2')]);
      await lists();
      container.listen(playlistDetailProvider(id), (_, _) {});
      final detail = await container.read(playlistDetailProvider(id).future);
      expect(detail.tracks!.map((t) => t.id), ['1', '2']);

      await container
          .read(playlistDetailProvider(id).notifier)
          .removeTrack(fakeTrack('1'));

      final after = container.read(playlistDetailProvider(id)).requireValue;
      expect(after.tracks!.map((t) => t.id), ['2']);
      expect((await lists()).single.trackCount, 1);
      expect(repo.requests.last, 'remove:$id:1');
    });

    test('detail: failed remove is rolled back', () async {
      final id = repo.seed('Mix', tracks: [fakeTrack('1')]);
      container.listen(playlistDetailProvider(id), (_, _) {});
      await container.read(playlistDetailProvider(id).future);
      repo.failNext = FakeTracksRepository.serverError;

      await expectLater(
        container
            .read(playlistDetailProvider(id).notifier)
            .removeTrack(fakeTrack('1')),
        throwsA(isA<ApiException>()),
      );
      expect(
        container.read(playlistDetailProvider(id)).requireValue.tracks,
        hasLength(1),
      );
    });
  });

  group('screens', () {
    late FakePlaylistsRepository playlists;

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final catalog = [for (var i = 1; i <= 5; i++) fakeTrack('$i')];
      playlists = FakePlaylistsRepository()
        ..known.addAll({for (final t in catalog) t.id: t});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...await appTestOverrides(
              tracks: FakeTracksRepository(catalog),
              playlists: playlists,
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

    Future<void> openPlaylistsTab(WidgetTester tester) async {
      await tester.tap(find.text('کتابخانه'));
      await tester.pumpAndSettle();
    }

    Future<void> fillForm(WidgetTester tester, String name) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'نام پلی‌لیست'),
        name,
      );
    }

    testWidgets('empty → create via dialog → listed', (tester) async {
      await pumpApp(tester);
      await openPlaylistsTab(tester);
      expect(find.text('هنوز پلی‌لیستی نساخته‌اید'), findsOneWidget);

      await tester.tap(find.text('پلی‌لیست جدید'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ساختن')); // empty name → error
      await tester.pumpAndSettle();
      expect(find.text('نام پلی‌لیست را وارد کنید.'), findsOneWidget);

      await fillForm(tester, 'Road trip');
      await tester.tap(find.text('ساختن'));
      await tester.pumpAndSettle();

      expect(find.text('Road trip'), findsOneWidget);
      expect(find.text('۰ آهنگ'), findsOneWidget);
      expect(playlists.requests, contains('create:Road trip'));
    });

    testWidgets('⋮ on Home → add to playlist → shows in the playlist', (
      tester,
    ) async {
      await pumpApp(tester);
      final id = playlists.seed('Mix');
      // Reload the list so the sheet shows the seeded playlist.
      await openPlaylistsTab(tester);
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('خانه'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.widgetWithText(TrackTile, 'Song 2'),
          matching: find.byTooltip('گزینه‌ها'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('افزودن به پلی‌لیست'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Mix'));
      await tester.pumpAndSettle();

      expect(find.text('«Song 2» به «Mix» اضافه شد.'), findsOneWidget);
      expect(playlists.requests, contains('add:$id:2'));

      await openPlaylistsTab(tester);
      expect(find.textContaining('۱ آهنگ'), findsOneWidget);
      await tester.tap(find.text('Mix'));
      await tester.pumpAndSettle();
      expect(find.byType(PlaylistScreen), findsOneWidget);
      expect(find.widgetWithText(TrackTile, 'Song 2'), findsOneWidget);
    });

    testWidgets('remove a track (swipe), rename, then delete', (tester) async {
      await pumpApp(tester);
      final id = playlists.seed(
        'Mix',
        tracks: [fakeTrack('1'), fakeTrack('2')],
      );
      await openPlaylistsTab(tester);
      await tester.drag(
        find.byType(CustomScrollView).last,
        const Offset(0, 300),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mix'));
      await tester.pumpAndSettle();

      // Swipe "Song 1" away: end→start, which in RTL is left→right.
      await tester.drag(
        find.widgetWithText(TrackTile, 'Song 1'),
        const Offset(600, 0),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TrackTile, 'Song 1'), findsNothing);
      expect(playlists.requests, contains('remove:$id:1'));
      expect(find.text('۱ آهنگ'), findsOneWidget);

      // Rename from the app bar menu.
      await tester.tap(find.byTooltip('گزینه‌های پلی‌لیست'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ویرایش'));
      await tester.pumpAndSettle();
      await fillForm(tester, 'Chill');
      await tester.tap(find.text('ذخیره'));
      await tester.pumpAndSettle();
      expect(find.text('Chill'), findsWidgets);

      // Delete (after confirming) → back to the library.
      await tester.tap(find.byTooltip('گزینه‌های پلی‌لیست'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حذف پلی‌لیست'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'حذف'));
      await tester.pumpAndSettle();

      expect(find.byType(PlaylistScreen), findsNothing);
      expect(find.text('هنوز پلی‌لیستی نساخته‌اید'), findsOneWidget);
      expect(playlists.requests, contains('delete:$id'));
    });
  });
}
