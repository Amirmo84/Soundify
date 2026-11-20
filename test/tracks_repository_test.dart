import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/network/api_exception.dart';
import 'package:soundify/core/utils/digits.dart';
import 'package:soundify/data/models/track.dart';
import 'package:soundify/data/repositories/tracks_repository.dart';

import 'helpers/fake_server.dart';

/// A track exactly as the course server returns it.
Map<String, dynamic> trackJson(String id, {int duration = 238}) => {
      'id': id,
      'title': 'Ye Chizi Begoo (feat. Armin 2afm)',
      'artist': 'Amir Tataloo',
      'album': 'Tatality',
      'cover_url': 'https://lh3.googleusercontent.com/cover-$id',
      'duration': duration,
      'stream_url': 'https://soundify.easyfound.ir/api/v1/tracks/$id/stream/',
      'is_favorite': false,
    };

Map<String, dynamic> page(List<String> ids, {bool hasNext = false}) => {
      'count': 588,
      'next': hasNext ? 'https://soundify.easyfound.ir/api/v1/tracks?page=2' : null,
      'previous': null,
      'results': [for (final id in ids) trackJson(id)],
    };

void main() {
  late FakeServer server;
  late TracksRepository repo;

  TracksRepository repoFor(FakeServer s) => TracksRepository(
        Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = s,
      );

  group('Track.fromJson', () {
    test('reads every field of the real response', () {
      final t = Track.fromJson(trackJson('MLHI'));
      expect(t.id, 'MLHI');
      expect(t.title, 'Ye Chizi Begoo (feat. Armin 2afm)');
      expect(t.artist, 'Amir Tataloo');
      expect(t.album, 'Tatality');
      expect(t.coverUrl, startsWith('https://lh3.'));
      expect(t.duration, const Duration(minutes: 3, seconds: 58));
      expect(t.streamUrl, endsWith('/tracks/MLHI/stream/'));
      expect(t.isFavorite, isFalse);
    });

    test('tolerates missing optional fields', () {
      final t = Track.fromJson({'id': 7, 'title': 'x'});
      expect(t.id, '7');
      expect(t.coverUrl, isEmpty);
      expect(t.duration, Duration.zero);
    });

    test('equality is by id; copyWith toggles favorite', () {
      final a = Track.fromJson(trackJson('A'));
      final liked = a.copyWith(isFavorite: true);
      expect(liked.isFavorite, isTrue);
      expect(liked, a);
      expect({a, liked}, hasLength(1));
    });
  });

  group('TracksRepository', () {
    test('featured() → the page\'s tracks', () async {
      server = FakeServer((o, _) async => (200, page(['A', 'B', 'C'])));
      repo = repoFor(server);

      final tracks = await repo.featured();

      expect(server.requests.single.path, '/tracks/featured/');
      expect(tracks.map((t) => t.id), ['A', 'B', 'C']);
    });

    test('list() sends page, page_size, trimmed q and artist', () async {
      server = FakeServer((o, _) async => (200, page(['A'], hasNext: true)));
      repo = repoFor(server);

      final result =
          await repo.list(page: 2, query: '  ebi ', artist: 'Ebi');

      final params = server.requests.single.queryParameters;
      expect(server.requests.single.path, '/tracks/');
      expect(params['page'], 2);
      expect(params['page_size'], TracksRepository.pageSize);
      expect(params['q'], 'ebi');
      expect(params['artist'], 'Ebi');
      expect(result.items.single.id, 'A');
      expect(result.totalCount, 588);
      expect(result.hasMore, isTrue);
    });

    test('blank query / no artist are not sent', () async {
      server = FakeServer((o, _) async => (200, page([])));
      repo = repoFor(server);

      await repo.list(query: '   ');

      final params = server.requests.single.queryParameters;
      expect(params.containsKey('q'), isFalse);
      expect(params.containsKey('artist'), isFalse);
    });

    test('last page / page past the end', () async {
      server = FakeServer((o, _) async => (200, page([])));
      repo = repoFor(server);

      final result = await repo.list(page: 999);
      expect(result.items, isEmpty);
      expect(result.hasMore, isFalse);
    });

    test('server error → ApiException with Persian message', () async {
      server = FakeServer(
        (o, _) async => (500, {'error': {'code': 'server_error', 'message': 'x'}}),
      );
      repo = repoFor(server);

      await expectLater(
        repo.list(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 500)
              .having((e) => e.message, 'message', contains('سرور')),
        ),
      );
    });

    test('cancelled request → ApiException(code: cancelled)', () async {
      server = FakeServer((o, _) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return (200, page(['A']));
      });
      repo = repoFor(server);
      final token = CancelToken();

      final future = repo.list(query: 'a', cancelToken: token);
      token.cancel();

      await expectLater(
        future,
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'cancelled')),
      );
    });
  });

  group('Persian display', () {
    test('toPersianDigits', () {
      expect(toPersianDigits('Track 12: 3:58'), 'Track ۱۲: ۳:۵۸');
      expect(toPersianDigits(588), '۵۸۸');
    });

    test('formatDuration', () {
      expect(formatDuration(const Duration(seconds: 238)), '۳:۵۸');
      expect(formatDuration(const Duration(seconds: 59)), '۰:۵۹');
      expect(formatDuration(const Duration(seconds: 2888)), '۴۸:۰۸');
      expect(formatDuration(const Duration(seconds: 3725)), '۱:۰۲:۰۵');
      expect(formatDuration(const Duration(seconds: -5)), '۰:۰۰');
    });
  });
}
