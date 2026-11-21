import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../data/models/track.dart';

/// Repeat: off → whole queue → one track.
enum PlayerRepeat { off, all, one }

/// Raw playback state from the engine.
@immutable
class EngineState {
  const EngineState({
    this.index,
    this.playing = false,
    this.loading = false,
    this.completed = false,
    this.shuffle = false,
    this.repeat = PlayerRepeat.off,
    this.hasNext = false,
    this.hasPrevious = false,
  });

  /// Index of the current track in the loaded queue.
  final int? index;
  final bool playing;

  /// Loading or buffering (show a spinner on the play button).
  final bool loading;

  /// Reached the end of the queue.
  final bool completed;
  final bool shuffle;
  final PlayerRepeat repeat;
  final bool hasNext;
  final bool hasPrevious;
}

/// Position of the current track, for the seek bar.
@immutable
class PositionData {
  const PositionData({
    this.position = Duration.zero,
    this.buffered = Duration.zero,
    this.duration = Duration.zero,
  });

  final Duration position;
  final Duration buffered;
  final Duration duration;
}

/// A playback failure, with a Persian message for the UI.
class PlayerFailure implements Exception {
  const PlayerFailure(this.message);
  final String message;

  static const loadFailed = PlayerFailure(
    'پخش آهنگ ممکن نشد. اتصال اینترنت را بررسی کنید.',
  );

  @override
  String toString() => 'PlayerFailure($message)';
}

/// What the app needs from an audio player. [AudioPlayerEngine] is the real
/// one; tests use a fake.
abstract class PlayerEngine {
  Stream<EngineState> get states;
  Stream<PositionData> get positions;

  /// Tracks that failed while playing (e.g. connection lost mid-queue).
  Stream<PlayerFailure> get failures;

  /// Replaces the queue with [queue] and starts at [index].
  /// Throws [PlayerFailure] if the track can't be loaded.
  Future<void> load(List<Track> queue, int index);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> next();

  /// Goes to the previous track (the caller decides "restart" vs "previous").
  Future<void> previous();
  Future<void> setShuffle(bool enabled);
  Future<void> setRepeat(PlayerRepeat mode);

  /// Stops and unloads (logout).
  Future<void> stop();

  /// Current position (to decide "restart" vs "previous").
  Duration get position;

  /// Android equalizer of the playback pipeline (null on other platforms).
  AndroidEqualizer? get equalizer;

  Future<void> dispose();
}

/// Where "next" (`offset` +1) or "previous" (-1) goes from [current] in
/// [order] (the play order — shuffled or not). Wraps around only with
/// repeat-all. Repeat-one only decides what happens when a track *ends*;
/// the buttons still change track (just_audio alone would restart the same
/// track, so the player looked stuck with repeat-one on).
int? skipTarget({
  required List<int> order,
  required int? current,
  required int offset,
  required PlayerRepeat repeat,
}) {
  if (current == null) return null;
  final pos = order.indexOf(current);
  if (pos < 0) return null;
  var target = pos + offset;
  if (target < 0 || target >= order.length) {
    if (repeat != PlayerRepeat.all) return null;
    target %= order.length; // Dart's % is never negative
  }
  return order[target];
}

/// The notification / lock-screen info for [track].
MediaItem mediaItemFor(Track track) => MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album,
      duration: track.duration == Duration.zero ? null : track.duration,
      artUri: track.coverUrl.isEmpty ? null : Uri.tryParse(track.coverUrl),
    );

/// `just_audio` + `just_audio_background`: streams over HTTP with Range
/// requests (the server answers 206), plays in the background and shows the
/// media notification / lock-screen controls from each track's [MediaItem].
class AudioPlayerEngine implements PlayerEngine {
  AudioPlayerEngine() {
    _player = AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer]),
      // A track that fails to load is skipped instead of stopping the queue.
      maxSkipsOnError: 3,
    );
    // Music app: pause for calls, duck for navigation prompts, stop when
    // headphones are unplugged (just_audio handles these once configured).
    unawaited(
      AudioSession.instance.then(
        (s) => s.configure(const AudioSessionConfiguration.music()),
      ),
    );
    _subscriptions.addAll([
      _player.playerStateStream.listen((_) => _emit()),
      _player.sequenceStateStream.listen((_) => _emit()),
      _player.loopModeStream.listen((_) => _emit()),
      _player.shuffleModeEnabledStream.listen((_) => _emit()),
      _player.errorStream.listen((_) {
        _failures.add(PlayerFailure.loadFailed);
      }),
    ]);
  }

  late final AudioPlayer _player;
  final _equalizer = AndroidEqualizer();
  final _states = StreamController<EngineState>.broadcast();
  final _failures = StreamController<PlayerFailure>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];

  @override
  Stream<EngineState> get states => _states.stream;

  @override
  Stream<PlayerFailure> get failures => _failures.stream;

  @override
  Stream<PositionData> get positions => _player.positionStream.map(
        (p) => PositionData(
          position: p,
          buffered: _player.bufferedPosition,
          duration: _player.duration ?? Duration.zero,
        ),
      );

  @override
  Duration get position => _player.position;

  @override
  AndroidEqualizer? get equalizer =>
      defaultTargetPlatform == TargetPlatform.android ? _equalizer : null;

  void _emit() {
    final processing = _player.processingState;
    _states.add(
      EngineState(
        index: _player.currentIndex,
        playing: _player.playing,
        loading: processing == ProcessingState.loading ||
            processing == ProcessingState.buffering,
        completed: processing == ProcessingState.completed,
        shuffle: _player.shuffleModeEnabled,
        repeat: _repeat,
        hasNext: _target(1) != null,
        hasPrevious: _target(-1) != null,
      ),
    );
  }

  PlayerRepeat get _repeat => switch (_player.loopMode) {
        LoopMode.off => PlayerRepeat.off,
        LoopMode.all => PlayerRepeat.all,
        LoopMode.one => PlayerRepeat.one,
      };

  int? _target(int offset) => skipTarget(
        order: _player.effectiveIndices,
        current: _player.currentIndex,
        offset: offset,
        repeat: _repeat,
      );

  Future<void> _skip(int offset) async {
    final target = _target(offset);
    if (target != null) await _player.seek(Duration.zero, index: target);
  }

  @override
  Future<void> load(List<Track> queue, int index) async {
    try {
      await _player.setAudioSources(
        [
          for (final t in queue)
            AudioSource.uri(Uri.parse(t.streamUrl), tag: mediaItemFor(t)),
        ],
        initialIndex: index,
      );
    } on PlayerException {
      throw PlayerFailure.loadFailed;
    } on PlayerInterruptedException {
      // A newer load replaced this one — not an error.
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> next() => _skip(1);

  @override
  Future<void> previous() => _skip(-1);

  @override
  Future<void> setShuffle(bool enabled) async {
    if (enabled) await _player.shuffle();
    await _player.setShuffleModeEnabled(enabled);
  }

  @override
  Future<void> setRepeat(PlayerRepeat mode) => _player.setLoopMode(
        switch (mode) {
          PlayerRepeat.off => LoopMode.off,
          PlayerRepeat.all => LoopMode.all,
          PlayerRepeat.one => LoopMode.one,
        },
      );

  @override
  Future<void> stop() async {
    await _player.stop();
    await _player.clearAudioSources();
  }

  @override
  Future<void> dispose() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    await _states.close();
    await _failures.close();
    await _player.dispose();
  }
}
