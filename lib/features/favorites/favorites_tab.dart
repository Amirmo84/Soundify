import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/digits.dart';
import '../../shared/widgets/status_views.dart';
import '../../shared/widgets/track_tile.dart';
import '../player/mini_player.dart';
import '../tracks/track_actions.dart';
import '../tracks/track_row_actions.dart';
import 'favorites_controller.dart';

/// Library → "علاقه‌مندی‌ها": the liked tracks, newest first.
class FavoritesTab extends ConsumerWidget {
  const FavoritesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    final controller = ref.read(favoritesProvider.notifier);
    final currentId = ref.watch(currentTrackIdProvider);

    final Widget body;
    if (favorites.value case final tracks?) {
      body = tracks.isEmpty
          ? const _Scrollable(
              child: EmptyView(
                icon: Icons.favorite_border_rounded,
                title: 'هنوز آهنگی را لایک نکرده‌اید',
                message: 'با زدن ♡ کنار هر آهنگ، آن را به اینجا اضافه کنید.',
              ),
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: tracks.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.s16,
                      Space.s12,
                      Space.s16,
                      Space.s8,
                    ),
                    child: Text(
                      '${toPersianDigits(tracks.length)} آهنگ',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  );
                }
                final track = tracks[i - 1];
                return TrackTile(
                  key: ValueKey(track.id),
                  track: track,
                  isCurrent: track.id == currentId,
                  onTap: () =>
                      playTrack(context, ref, queue: tracks, index: i - 1),
                  trailing:
                      TrackRowActions(track: track, offerUndoOnUnlike: true),
                );
              },
            );
    } else if (favorites.hasError) {
      final error = favorites.error;
      body = _Scrollable(
        child: ErrorView(
          message: error is ApiException
              ? error.message
              : 'علاقه‌مندی‌ها بارگذاری نشد.',
          onRetry: controller.refresh,
        ),
      );
    } else {
      body = const TrackListSkeleton();
    }

    return RefreshIndicator(onRefresh: controller.refresh, child: body);
  }
}

/// Lets pull-to-refresh work on full-screen empty/error views too.
class _Scrollable extends StatelessWidget {
  const _Scrollable({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
    );
  }
}
