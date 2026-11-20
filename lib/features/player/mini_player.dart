import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/cover_image.dart';
import 'player_controller.dart';

/// Which track is playing (or loaded), for highlighting it in lists.
final currentTrackIdProvider = Provider<String?>(
  (ref) => ref.watch(playerControllerProvider.select((s) => s.track?.id)),
);

/// Bar above the bottom tabs while something is loaded: cover, title,
/// artist, play/pause, next and a thin progress line. [onOpen] (tap) opens
/// the full player.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key, this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(playerControllerProvider);
    final track = now.track;
    if (track == null) return const SizedBox.shrink();

    final player = ref.read(playerControllerProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Material(
      color: scheme.surfaceContainerHigh,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _ProgressLine(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s12,
                Space.s8,
                Space.s4,
                Space.s8,
              ),
              child: Row(
                children: [
                  CoverImage(url: track.coverUrl, seed: track.id, size: 44),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  // Media controls keep their left-to-right layout in RTL.
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 48,
                          child: now.loading
                              ? const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : IconButton(
                                  tooltip: now.playing ? 'توقف' : 'پخش',
                                  onPressed: player.togglePlay,
                                  icon: Icon(
                                    now.playing
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 32,
                                  ),
                                ),
                        ),
                        IconButton(
                          tooltip: 'آهنگ بعدی',
                          onPressed: now.hasNext ? player.next : null,
                          icon: const Icon(Icons.skip_next_rounded, size: 28),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2 px progress of the current track (left → right, as media is).
class _ProgressLine extends ConsumerWidget {
  const _ProgressLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = ref.watch(playerPositionProvider).value;
    final total = position?.duration.inMilliseconds ?? 0;
    final value = total <= 0
        ? 0.0
        : (position!.position.inMilliseconds / total).clamp(0.0, 1.0);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LinearProgressIndicator(
        value: value,
        minHeight: 2,
        backgroundColor: Colors.transparent,
      ),
    );
  }
}
