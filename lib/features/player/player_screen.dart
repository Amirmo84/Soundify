import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/device_volume.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/digits.dart';
import '../../data/models/track.dart';
import '../../shared/widgets/cover_image.dart';
import '../favorites/favorite_button.dart';
import '../playlists/playlist_widgets.dart';
import 'equalizer_sheet.dart';
import 'player_controller.dart';
import 'player_engine.dart';

/// Full-screen player: big cover, title / artist, ♡, add to playlist, seek
/// bar with elapsed / total time, previous · play/pause · next, shuffle,
/// repeat, volume and the equalizer. Opened from the mini player; closed with the ⌄
/// button, the back gesture, or by swiping it down.
class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(playerControllerProvider);
    final track = now.track;
    final scheme = Theme.of(context).colorScheme;

    return SwipeDownToClose(
      onClose: () => context.pop(),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'بستن',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
            onPressed: () => context.pop(),
          ),
          title: const Text('در حال پخش'),
          actions: [
            IconButton(
              tooltip: 'اکولایزر',
              icon: const Icon(Icons.equalizer_rounded),
              onPressed: () => showEqualizerSheet(context, ref),
            ),
          ],
        ),
        extendBodyBehindAppBar: true,
        backgroundColor: scheme.surface,
        // The gradient fills the whole screen (behind the app bar and down to
        // the bottom edge) — no empty strip where the tabs would be.
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppPalette.brand.withValues(alpha: 0.35),
                scheme.surface,
              ],
            ),
          ),
          child: SizedBox.expand(
            child: SafeArea(
              child: track == null
                  ? const Center(child: Text('آهنگی در حال پخش نیست.'))
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        // Fits both width and height (short phones too).
                        final coverSize = [
                          constraints.maxWidth - Space.s48 * 2,
                          constraints.maxHeight * 0.45,
                          380.0,
                        ].reduce((a, b) => a < b ? a : b).clamp(140.0, 380.0);
                        return SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Space.s24,
                          ),
                          child: ConstrainedBox(
                            // At least the screen's height, so the content
                            // spreads out: cover up top, controls near the
                            // bottom. Scrolls only if it doesn't fit.
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: IntrinsicHeight(
                              child: Column(
                                children: [
                                  const Spacer(),
                                  Material(
                                    elevation: 12,
                                    shadowColor: Colors.black54,
                                    borderRadius: BorderRadius.circular(
                                      Radii.xl,
                                    ),
                                    child: CoverImage(
                                      url: track.coverUrl,
                                      seed: track.id,
                                      size: coverSize,
                                      radius: Radii.xl,
                                    ),
                                  ),
                                  const Spacer(),
                                  _TitleRow(track: track),
                                  const SizedBox(height: Space.s16),
                                  const _SeekBar(),
                                  const SizedBox(height: Space.s8),
                                  _Controls(now: now),
                                  const SizedBox(height: Space.s8),
                                  const _VolumeBar(),
                                  const Spacer(),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TitleRow extends ConsumerWidget {
  const _TitleRow({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  track.artist,
                  track.album,
                ].where((s) => s.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'افزودن به پلی‌لیست',
          icon: const Icon(Icons.playlist_add_rounded),
          onPressed: () => showAddToPlaylistSheet(context, ref, track),
        ),
        FavoriteButton(track: track),
      ],
    );
  }
}

/// Slider + elapsed / total times. While dragging, the thumb follows the
/// finger and the player seeks on release. Like all media controls it stays
/// left-to-right in the RTL app.
class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar();

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  /// Position under the finger while dragging (null = not dragging).
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final pos = ref.watch(playerPositionProvider).value ?? const PositionData();
    final totalMs = pos.duration.inMilliseconds.toDouble();
    final max = totalMs > 0 ? totalMs : 1.0;
    final value = (_dragMs ?? pos.position.inMilliseconds.toDouble()).clamp(
      0.0,
      max,
    );
    final buffered = pos.buffered.inMilliseconds.toDouble().clamp(0.0, max);
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          Slider(
            key: const Key('seekSlider'),
            min: 0,
            max: max,
            value: value,
            secondaryTrackValue: buffered,
            onChanged: totalMs > 0 ? (v) => setState(() => _dragMs = v) : null,
            onChangeEnd: (v) {
              ref
                  .read(playerControllerProvider.notifier)
                  .seek(Duration(milliseconds: v.round()));
              setState(() => _dragMs = null);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatDuration(Duration(milliseconds: value.round())),
                  style: style,
                ),
                Text(formatDuration(pos.duration), style: style),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 🔈 ──●── 🔊  The phone's media volume: follows the hardware buttons, and
/// changes live while dragging. Tapping the speaker mutes / restores.
class _VolumeBar extends ConsumerStatefulWidget {
  const _VolumeBar();

  @override
  ConsumerState<_VolumeBar> createState() => _VolumeBarState();
}

class _VolumeBarState extends ConsumerState<_VolumeBar> {
  /// Level under the finger while dragging (so the thumb doesn't jump back
  /// to the phone's rounded steps mid-drag).
  double? _drag;

  /// Level to restore when un-muting.
  double _beforeMute = 0.5;

  DeviceVolume get _volume => ref.read(deviceVolumeProvider);

  void _toggleMute(double current) {
    if (current > 0) {
      _beforeMute = current;
      _volume.set(0);
    } else {
      _volume.set(_beforeMute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final level = ref.watch(mediaVolumeProvider).value;
    final value = (_drag ?? level ?? 0).clamp(0.0, 1.0);
    final muted = value == 0;
    final color = Theme.of(context).colorScheme.onSurfaceVariant;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          IconButton(
            tooltip: muted ? 'صدادار کردن' : 'بی‌صدا کردن',
            onPressed: level == null ? null : () => _toggleMute(value),
            icon: Icon(
              muted
                  ? Icons.volume_off_rounded
                  : value < 0.5
                  ? Icons.volume_down_rounded
                  : Icons.volume_up_rounded,
              color: color,
            ),
          ),
          Expanded(
            child: Slider(
              key: const Key('volumeSlider'),
              value: value,
              semanticFormatterCallback: (v) =>
                  'میزان صدا ${toPersianDigits('${(v * 100).round()}')}٪',
              onChanged: level == null
                  ? null
                  : (v) {
                      setState(() => _drag = v);
                      _volume.set(v);
                    },
              onChangeEnd: (_) => setState(() => _drag = null),
            ),
          ),
        ],
      ),
    );
  }
}

/// shuffle · previous · play/pause · next · repeat (left → right).
class _Controls extends ConsumerWidget {
  const _Controls({required this.now});

  final NowPlaying now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(playerControllerProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    Color? active(bool on) => on ? scheme.primary : scheme.onSurfaceVariant;

    return Directionality(
      textDirection: TextDirection.ltr,
      // On very narrow screens the buttons shrink instead of overflowing.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 320,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: now.shuffle ? 'پخش تصادفی: روشن' : 'پخش تصادفی: خاموش',
                onPressed: player.toggleShuffle,
                icon: Icon(Icons.shuffle_rounded, color: active(now.shuffle)),
              ),
              IconButton(
                tooltip: 'آهنگ قبلی',
                iconSize: 40,
                onPressed: player.previous,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              SizedBox.square(
                dimension: 72,
                child: now.loading
                    ? const Padding(
                        padding: EdgeInsets.all(Space.s20),
                        child: CircularProgressIndicator(strokeWidth: 3),
                      )
                    : IconButton.filled(
                        tooltip: now.playing ? 'توقف' : 'پخش',
                        iconSize: 44,
                        onPressed: player.togglePlay,
                        icon: Icon(
                          now.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
              ),
              IconButton(
                tooltip: 'آهنگ بعدی',
                iconSize: 40,
                onPressed: now.hasNext ? player.next : null,
                icon: const Icon(Icons.skip_next_rounded),
              ),
              IconButton(
                tooltip: switch (now.repeat) {
                  PlayerRepeat.off => 'تکرار: خاموش',
                  PlayerRepeat.all => 'تکرار: همه',
                  PlayerRepeat.one => 'تکرار: همین آهنگ',
                },
                onPressed: player.cycleRepeat,
                icon: Icon(
                  now.repeat == PlayerRepeat.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  color: active(now.repeat != PlayerRepeat.off),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lets the user drag [child] down to close it: it follows the finger, and
/// on release closes if dragged far enough (or flicked down), otherwise
/// springs back. When the content scrolls (small screens), pulling down at
/// its top does the same.
class SwipeDownToClose extends StatefulWidget {
  const SwipeDownToClose({
    super.key,
    required this.onClose,
    required this.child,
  });

  final VoidCallback onClose;
  final Widget child;

  /// Fraction of the screen height to drag, or…
  static const closeFraction = 0.2;

  /// …flick speed (px/s) that closes on release.
  static const closeVelocity = 700.0;

  @override
  State<SwipeDownToClose> createState() => _SwipeDownToCloseState();
}

class _SwipeDownToCloseState extends State<SwipeDownToClose>
    with SingleTickerProviderStateMixin {
  double _offset = 0;
  bool _closing = false;
  late final AnimationController _settle =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 200),
      )..addListener(
        () => setState(() => _offset = _settleTween.evaluate(_settle)),
      );
  Tween<double> _settleTween = Tween(begin: 0, end: 0);

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _drag(double dy) {
    if (_closing) return;
    _settle.stop();
    setState(() => _offset = (_offset + dy).clamp(0.0, double.infinity));
  }

  void _release(double velocity) {
    if (_closing || _offset == 0) return;
    final height = MediaQuery.sizeOf(context).height;
    if (_offset > height * SwipeDownToClose.closeFraction ||
        velocity > SwipeDownToClose.closeVelocity) {
      _closing = true;
      widget.onClose();
    } else {
      // Not far enough: spring back up.
      _settleTween = Tween(begin: _offset, end: 0);
      _settle.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      // Scrollable content: pulling past its top drags the screen.
      onNotification: (n) {
        if (n is OverscrollNotification &&
            n.dragDetails != null &&
            n.overscroll < 0) {
          _drag(-n.overscroll);
        } else if (n is ScrollUpdateNotification &&
            n.dragDetails != null &&
            _offset > 0) {
          // Pushing back up while dragged down.
          _drag(-(n.scrollDelta ?? 0));
        } else if (n is ScrollEndNotification) {
          _release(n.dragDetails?.primaryVelocity ?? 0);
        }
        return false;
      },
      child: GestureDetector(
        // Content that doesn't scroll: a plain vertical drag.
        onVerticalDragUpdate: (d) => _drag(d.delta.dy),
        onVerticalDragEnd: (d) => _release(d.primaryVelocity ?? 0),
        child: Transform.translate(
          offset: Offset(0, _offset),
          child: widget.child,
        ),
      ),
    );
  }
}
