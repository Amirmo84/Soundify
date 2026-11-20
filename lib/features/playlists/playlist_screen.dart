import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../shared/widgets/app_message.dart';
import '../../shared/widgets/status_views.dart';
import '../../shared/widgets/track_tile.dart';
import '../favorites/favorite_button.dart';
import '../player/mini_player.dart';
import '../tracks/track_actions.dart';
import 'playlist_widgets.dart';
import 'playlists_controller.dart';

/// One playlist: header (cover, name, description, count, play all) and its
/// tracks. Swipe a track (or use its ⋮ menu) to remove it.
class PlaylistScreen extends ConsumerWidget {
  const PlaylistScreen({super.key, required this.playlistId});

  final String playlistId;

  Future<void> _edit(BuildContext context, WidgetRef ref, Playlist p) async {
    final form = await showPlaylistForm(context, initial: p);
    if (form == null || !context.mounted) return;
    try {
      await ref
          .read(playlistsProvider.notifier)
          .edit(p, name: form.name, description: form.description);
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppMessage(context, e.message, type: MessageType.error);
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Playlist p) async {
    if (!await confirmDeletePlaylist(context, p)) return;
    try {
      await ref.read(playlistsProvider.notifier).delete(p);
      if (context.mounted) {
        showAppMessage(
          context,
          'پلی‌لیست «${p.name}» حذف شد.',
          type: MessageType.success,
        );
        context.pop();
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppMessage(context, e.message, type: MessageType.error);
      }
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, Track track) async {
    try {
      await ref
          .read(playlistDetailProvider(playlistId).notifier)
          .removeTrack(track);
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppMessage(context, e.message, type: MessageType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(playlistDetailProvider(playlistId));
    final controller = ref.read(playlistDetailProvider(playlistId).notifier);
    final playlist = detail.value;
    final currentId = ref.watch(currentTrackIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(playlist?.name ?? 'پلی‌لیست'),
        actions: [
          if (playlist != null)
            PopupMenuButton<String>(
              tooltip: 'گزینه‌های پلی‌لیست',
              onSelected: (action) => action == 'edit'
                  ? _edit(context, ref, playlist)
                  : _delete(context, ref, playlist),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('ویرایش')),
                PopupMenuItem(value: 'delete', child: Text('حذف پلی‌لیست')),
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (playlist != null) ...[
              SliverToBoxAdapter(child: _Header(playlist: playlist)),
              if ((playlist.tracks ?? const []).isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(
                    icon: Icons.music_off_outlined,
                    title: 'این پلی‌لیست خالی است',
                    message: 'از منوی ⋮ کنار هر آهنگ، «افزودن به پلی‌لیست» '
                        'را بزنید.',
                  ),
                )
              else
                SliverList.builder(
                  itemCount: playlist.tracks!.length,
                  itemBuilder: (context, i) {
                    final tracks = playlist.tracks!;
                    final track = tracks[i];
                    return Dismissible(
                      key: ValueKey(track.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Theme.of(context).colorScheme.error,
                        alignment: AlignmentDirectional.centerEnd,
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s24,
                        ),
                        child: const Icon(
                          Icons.playlist_remove,
                          color: Colors.white,
                        ),
                      ),
                      onDismissed: (_) => _remove(context, ref, track),
                      child: TrackTile(
                        track: track,
                        isCurrent: track.id == currentId,
                        onTap: () =>
                            playTrack(context, ref, queue: tracks, index: i),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FavoriteButton(track: track),
                            TrackMenuButton(
                              track: track,
                              onRemove: () => _remove(context, ref, track),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SliverToBoxAdapter(child: SizedBox(height: Space.s16)),
            ] else if (detail.hasError)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  message: detail.error is ApiException
                      ? (detail.error! as ApiException).message
                      : 'پلی‌لیست بارگذاری نشد.',
                  onRetry: controller.refresh,
                ),
              )
            else
              const SliverToBoxAdapter(
                child: TrackListSkeleton(count: 6, shrinkWrap: true),
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.playlist});

  final Playlist playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final tracks = playlist.tracks ?? const <Track>[];

    return Padding(
      padding: const EdgeInsets.all(Space.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlaylistCover(playlist: playlist, size: 112),
          const SizedBox(width: Space.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  playlist.name,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (playlist.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    playlist.description,
                    style: text.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  trackCountLabel(tracks.length),
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: Space.s12),
                FilledButton.icon(
                  onPressed: tracks.isEmpty
                      ? null
                      : () => playTrack(context, ref, queue: tracks, index: 0),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('پخش همه'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
