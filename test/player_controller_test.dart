import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/models/track.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';
import 'package:soundify/features/player/player_controller.dart';
import 'package:soundify/features/player/player_engine.dart';

import 'helpers/fakes.dart';

void main() {
  late FakePlayerEngine engine;
  late ProviderContainer container;
  final queue = [for (var i = 1; i <= 4; i++) fakeTrack('$i')];

  setUp(() async {
    engine = FakePlayerEngine();
    container = ProviderContainer(
      overrides: [
        playerEngineProvider.overrideWithValue(engine),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        tokenStorageProvider.overrideWithValue(
          MemoryTokenStorage()..tokens = FakeAuthRepository.tokens,
        ),
      ],
    );
    container.listen(playerControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
  });
  tearDown(() => container.dispose());

  PlayerController player() =>
      container.read(playerControllerProvider.notifier);
  NowPlaying now() => container.read(playerControllerProvider);

  /// Engine events are delivered asynchronously.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('nothing loaded at first', () {
    expect(now().isActive, isFalse);
    expect(now().track, isNull);
  });

  test(
    'playQueue loads the whole list at the tapped index and plays',
    () async {
      await player().playQueue(queue, 2);
      await settle();

      expect(engine.calls, ['load:4@2', 'play']);
      expect(now().track?.id, '3');
      expect(now().queue, hasLength(4));
      expect(now().playing, isTrue);
      expect(now().hasNext, isTrue);
      expect(now().hasPrevious, isTrue);
    },
  );

  test('tapping the current track again does not reload it', () async {
    await player().playQueue(queue, 0);
    await settle();
    await player().togglePlay(); // pause
    await settle();

    await player().playQueue(queue, 0);
    await settle();

    expect(engine.calls.where((c) => c.startsWith('load')), hasLength(1));
    expect(now().playing, isTrue);
  });

  test('a track ending moves to the next (auto-advance)', () async {
    await player().playQueue(queue, 0);
    await settle();

    engine.finishTrack();
    await settle();

    expect(now().track?.id, '2');
  });

  test('play / pause toggle', () async {
    await player().playQueue(queue, 0);
    await settle();
    await player().togglePlay();
    await settle();
    expect(now().playing, isFalse);
    await player().togglePlay();
    await settle();
    expect(now().playing, isTrue);
  });

  test('next; nothing after the last track', () async {
    await player().playQueue(queue, 2);
    await settle();
    await player().next();
    await settle();
    expect(now().track?.id, '4');
    expect(now().hasNext, isFalse);

    await player().next();
    expect(engine.calls.where((c) => c == 'next'), hasLength(1));
  });

  test('previous: restart if > 3 s in, otherwise previous track', () async {
    await player().playQueue(queue, 2);
    await settle();

    engine.position = const Duration(seconds: 10);
    await player().previous();
    await settle();
    expect(engine.calls.last, 'seek:0');
    expect(now().track?.id, '3');

    engine.position = const Duration(seconds: 1);
    await player().previous();
    await settle();
    expect(engine.calls.last, 'previous');
    expect(now().track?.id, '2');
  });

  test('previous on the first track restarts it', () async {
    await player().playQueue(queue, 0);
    await settle();
    engine.position = const Duration(seconds: 1);
    await player().previous();
    expect(engine.calls.last, 'seek:0');
  });

  test('seek', () async {
    await player().playQueue(queue, 0);
    await player().seek(const Duration(seconds: 42));
    expect(engine.calls.last, 'seek:42');
  });

  test('shuffle toggles; repeat cycles off → all → one → off', () async {
    await player().playQueue(queue, 0);
    await settle();

    await player().toggleShuffle();
    await settle();
    expect(now().shuffle, isTrue);

    final seen = <PlayerRepeat>[];
    for (var i = 0; i < 3; i++) {
      await player().cycleRepeat();
      await settle();
      seen.add(now().repeat);
    }
    expect(seen, [PlayerRepeat.all, PlayerRepeat.one, PlayerRepeat.off]);
  });

  group('repeat', () {
    Future<void> setRepeat(PlayerRepeat mode) async {
      while (now().repeat != mode) {
        await player().cycleRepeat();
        await settle();
      }
    }

    test('one: a track ending plays it again', () async {
      await player().playQueue(queue, 1);
      await settle();
      await setRepeat(PlayerRepeat.one);

      engine.finishTrack();
      await settle();
      expect(now().track?.id, '2');
    });

    test('one: next / previous still change track', () async {
      await player().playQueue(queue, 1);
      await settle();
      await setRepeat(PlayerRepeat.one);
      expect(now().hasNext, isTrue);

      await player().next();
      await settle();
      expect(now().track?.id, '3');

      await player().previous();
      await settle();
      expect(now().track?.id, '2');
    });

    test('all: the end of the queue wraps to the start', () async {
      await player().playQueue(queue, 3);
      await settle();
      expect(now().hasNext, isFalse); // off: last track
      await setRepeat(PlayerRepeat.all);
      expect(now().hasNext, isTrue);

      engine.finishTrack();
      await settle();
      expect(now().track?.id, '1');
    });

    test('off: the queue stops at the last track', () async {
      await player().playQueue(queue, 3);
      await settle();
      engine.finishTrack();
      await settle();
      expect(now().track?.id, '4');
      expect(now().hasNext, isFalse);
    });
  });

  group('skipTarget (next / previous rule)', () {
    const order = [2, 0, 3, 1]; // e.g. shuffled
    int? target(int? current, int offset, PlayerRepeat repeat) => skipTarget(
      order: order,
      current: current,
      offset: offset,
      repeat: repeat,
    );

    test('follows the play order', () {
      expect(target(0, 1, PlayerRepeat.off), 3);
      expect(target(0, -1, PlayerRepeat.off), 2);
    });

    test('ends: nothing, except repeat-all wraps', () {
      expect(target(1, 1, PlayerRepeat.off), isNull);
      expect(target(2, -1, PlayerRepeat.off), isNull);
      expect(target(1, 1, PlayerRepeat.one), isNull);
      expect(target(1, 1, PlayerRepeat.all), 2);
      expect(target(2, -1, PlayerRepeat.all), 1);
    });

    test('repeat-one moves to another track (not the same one)', () {
      expect(target(0, 1, PlayerRepeat.one), 3);
      expect(target(0, -1, PlayerRepeat.one), 2);
    });

    test('nothing loaded → null', () {
      expect(target(null, 1, PlayerRepeat.all), isNull);
      expect(target(9, 1, PlayerRepeat.all), isNull);
    });
  });

  test('load failure → PlayerFailure, not stuck loading', () async {
    engine.failNextLoad = true;
    await expectLater(
      player().playQueue(queue, 0),
      throwsA(isA<PlayerFailure>()),
    );
    expect(now().loading, isFalse);
    expect(engine.calls, isNot(contains('play')));
  });

  test('logout stops playback', () async {
    await player().playQueue(queue, 0);
    await settle();

    await container.read(authControllerProvider.notifier).logout();
    await settle();

    expect(engine.calls.last, 'stop');
    expect(now().isActive, isFalse);
  });

  test('positions and failures are exposed as providers', () async {
    final positions = <PositionData>[];
    container.listen(
      playerPositionProvider,
      (_, next) => next.whenData(positions.add),
    );
    final failures = <PlayerFailure>[];
    container.listen(
      playerFailuresProvider,
      (_, next) => next.whenData(failures.add),
    );

    engine.emitPosition(
      const PositionData(
        position: Duration(seconds: 5),
        duration: Duration(minutes: 3),
      ),
    );
    engine.emitFailure();
    await settle();

    expect(positions.single.position, const Duration(seconds: 5));
    expect(failures.single.message, contains('اتصال اینترنت'));
  });

  test('mediaItemFor: notification / lock-screen info', () {
    const t = Track(
      id: 'X',
      title: 'Yellow',
      artist: 'Coldplay',
      album: 'Parachutes',
      coverUrl: 'https://c/x.jpg',
      duration: Duration(seconds: 267),
      streamUrl: 'https://s/x',
    );
    final item = mediaItemFor(t);
    expect(item.id, 'X');
    expect(item.title, 'Yellow');
    expect(item.artist, 'Coldplay');
    expect(item.album, 'Parachutes');
    expect(item.artUri.toString(), 'https://c/x.jpg');
    expect(item.duration, const Duration(seconds: 267));

    final noCover = mediaItemFor(fakeTrack('Y'));
    expect(noCover.artUri, isNull);
  });
}
