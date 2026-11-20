import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../auth/auth_controller.dart';
import 'player_engine.dart';

/// The app's single audio player. Lives as long as the app (not disposed
/// when screens change), so playback continues across tabs.
final playerEngineProvider = Provider<PlayerEngine>((ref) {
  final engine = AudioPlayerEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// What is playing — for the mini player, full player and track highlights.
final playerControllerProvider =
    NotifierProvider<PlayerController, NowPlaying>(PlayerController.new);

/// Position / buffered / duration of the current track (seek bar).
final playerPositionProvider = StreamProvider<PositionData>(
  (ref) => ref.watch(playerEngineProvider).positions,
);

/// Failures while a queue is playing (shown as a message by the UI).
final playerFailuresProvider = StreamProvider<PlayerFailure>(
  (ref) => ref.watch(playerEngineProvider).failures,
);

@immutable
class NowPlaying {
  const NowPlaying({
    this.queue = const [],
    this.index,
    this.playing = false,
    this.loading = false,
    this.shuffle = false,
    this.repeat = PlayerRepeat.off,
    this.hasNext = false,
    this.hasPrevious = false,
  });

  /// The list the current track was started from ("up next").
  final List<Track> queue;
  final int? index;
  final bool playing;

  /// Loading / buffering.
  final bool loading;
  final bool shuffle;
  final PlayerRepeat repeat;
  final bool hasNext;
  final bool hasPrevious;

  Track? get track {
    final i = index;
    return (i == null || i < 0 || i >= queue.length) ? null : queue[i];
  }

  /// Something is loaded (show the mini player).
  bool get isActive => track != null;

  NowPlaying copyWith({
    List<Track>? queue,
    int? index,
    bool? playing,
    bool? loading,
    bool? shuffle,
    PlayerRepeat? repeat,
    bool? hasNext,
    bool? hasPrevious,
  }) =>
      NowPlaying(
        queue: queue ?? this.queue,
        index: index ?? this.index,
        playing: playing ?? this.playing,
        loading: loading ?? this.loading,
        shuffle: shuffle ?? this.shuffle,
        repeat: repeat ?? this.repeat,
        hasNext: hasNext ?? this.hasNext,
        hasPrevious: hasPrevious ?? this.hasPrevious,
      );
}

/// Plays queues of tracks. Next track at the end of one is automatic (the
/// engine plays the queue); the notification / lock screen controls go
/// straight to the engine, and their effect shows up here through
/// [PlayerEngine.states].
class PlayerController extends Notifier<NowPlaying> {
  /// "Previous" restarts the track when it's further in than this.
  static const restartThreshold = Duration(seconds: 3);

  PlayerEngine get _engine => ref.read(playerEngineProvider);

  @override
  NowPlaying build() {
    final sub = _engine.states.listen(_onEngine);
    ref.onDispose(sub.cancel);

    // Signing out stops playback (the next user starts fresh).
    ref.listen(
      authControllerProvider.select((a) => a.value?.isSignedIn),
      (prev, next) {
        if (prev == true && next == false) unawaited(stop());
      },
    );
    return const NowPlaying();
  }

  void _onEngine(EngineState s) {
    state = state.copyWith(
      index: s.index,
      playing: s.playing && !s.completed,
      loading: s.loading,
      shuffle: s.shuffle,
      repeat: s.repeat,
      hasNext: s.hasNext,
      hasPrevious: s.hasPrevious,
    );
  }

  /// Plays `queue[index]`, with the rest of [queue] as up next. Tapping the
  /// track that is already current just resumes it.
  /// Throws [PlayerFailure] if it can't be loaded.
  Future<void> playQueue(List<Track> queue, int index) async {
    if (state.track?.id == queue[index].id &&
        listEquals(state.queue, queue)) {
      if (!state.playing) await _engine.play();
      return;
    }
    state = state.copyWith(
      queue: List.unmodifiable(queue),
      index: index,
      loading: true,
    );
    try {
      await _engine.load(queue, index);
    } catch (_) {
      state = state.copyWith(loading: false);
      rethrow;
    }
    // Not awaited: play() completes only when playback pauses/stops.
    unawaited(_engine.play());
  }

  Future<void> togglePlay() =>
      state.playing ? _engine.pause() : _engine.play();

  Future<void> pause() => _engine.pause();

  Future<void> seek(Duration position) => _engine.seek(position);

  Future<void> next() async {
    if (state.hasNext) await _engine.next();
  }

  /// Restarts the track if it's more than [restartThreshold] in (or it's
  /// the first); otherwise goes to the previous track.
  Future<void> previous() async {
    if (_engine.position > restartThreshold || !state.hasPrevious) {
      await _engine.seek(Duration.zero);
    } else {
      await _engine.previous();
    }
  }

  Future<void> toggleShuffle() => _engine.setShuffle(!state.shuffle);

  /// off → all → one → off
  Future<void> cycleRepeat() => _engine.setRepeat(
        PlayerRepeat.values[(state.repeat.index + 1) % PlayerRepeat.values.length],
      );

  Future<void> stop() async {
    await _engine.stop();
    state = const NowPlaying();
  }
}
