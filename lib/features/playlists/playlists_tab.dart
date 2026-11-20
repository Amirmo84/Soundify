import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/playlist.dart';
import '../../shared/widgets/app_message.dart';
import '../../shared/widgets/status_views.dart';
import 'playlist_widgets.dart';
import 'playlists_controller.dart';

/// Library → "پلی‌لیست‌ها": the user's playlists, a "new playlist" button,
/// and edit / delete on each.
class PlaylistsTab extends ConsumerWidget {
  const PlaylistsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider);
    final controller = ref.read(playlistsProvider.notifier);

    final newButton = Padding(
      padding: const EdgeInsets.all(Space.s16),
      child: FilledButton.tonalIcon(
        onPressed: () => createPlaylistFlow(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('پلی‌لیست جدید'),
      ),
    );

    final List<Widget> slivers;
    if (playlists.value case final items?) {
      slivers = items.isEmpty
          ? [
              SliverToBoxAdapter(child: newButton),
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: Icons.queue_music_rounded,
                  title: 'هنوز پلی‌لیستی نساخته‌اید',
                  message: 'پلی‌لیست بسازید و آهنگ‌های دلخواهتان را در آن '
                      'جمع کنید.',
                ),
              ),
            ]
          : [
              SliverToBoxAdapter(child: newButton),
              SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, i) => _PlaylistRow(playlist: items[i]),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: Space.s16)),
            ];
    } else if (playlists.hasError) {
      final error = playlists.error;
      slivers = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(
            message: error is ApiException
                ? error.message
                : 'پلی‌لیست‌ها بارگذاری نشد.',
            onRetry: controller.refresh,
          ),
        ),
      ];
    } else {
      slivers = const [
        SliverToBoxAdapter(child: TrackListSkeleton(count: 5, shrinkWrap: true)),
      ];
    }

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: slivers,
      ),
    );
  }
}

class _PlaylistRow extends ConsumerWidget {
  const _PlaylistRow({required this.playlist});

  final Playlist playlist;

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final form = await showPlaylistForm(context, initial: playlist);
    if (form == null || !context.mounted) return;
    try {
      await ref
          .read(playlistsProvider.notifier)
          .edit(playlist, name: form.name, description: form.description);
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppMessage(context, e.message, type: MessageType.error);
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirmDeletePlaylist(context, playlist)) return;
    try {
      await ref.read(playlistsProvider.notifier).delete(playlist);
      if (context.mounted) {
        showAppMessage(
          context,
          'پلی‌لیست «${playlist.name}» حذف شد.',
          type: MessageType.success,
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppMessage(context, e.message, type: MessageType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subtitle = [
      trackCountLabel(playlist.trackCount),
      if (playlist.description.isNotEmpty) playlist.description,
    ].join(' · ');

    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(
        start: Space.s16,
        end: Space.s4,
      ),
      leading: PlaylistCover(playlist: playlist, size: 52),
      title: Text(
        playlist.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => context.push(Routes.playlistPath(playlist.id)),
      trailing: PopupMenuButton<String>(
        tooltip: 'گزینه‌ها',
        onSelected: (action) => action == 'edit'
            ? _edit(context, ref)
            : _delete(context, ref),
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'edit',
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('ویرایش'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: Icon(Icons.delete_outline),
              title: Text('حذف'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}
