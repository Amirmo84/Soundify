import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/digits.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../shared/widgets/app_message.dart';
import '../../shared/widgets/cover_image.dart';
import 'playlists_controller.dart';

/// A playlist's cover: its first track's cover, or a gradient with a
/// playlist icon when it's empty.
class PlaylistCover extends StatelessWidget {
  const PlaylistCover({super.key, required this.playlist, required this.size});

  final Playlist playlist;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (playlist.coverUrl.isNotEmpty) {
      return CoverImage(url: playlist.coverUrl, seed: playlist.id, size: size);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [AppPalette.brand, AppPalette.accent],
          ),
        ),
        child: Icon(
          Icons.queue_music_rounded,
          color: Colors.white,
          size: size * 0.45,
        ),
      ),
    );
  }
}

String trackCountLabel(int n) => '${toPersianDigits(n)} آهنگ';

/// Name + description dialog, for creating ([initial] null) or editing.
/// Returns null if cancelled.
Future<({String name, String description})?> showPlaylistForm(
  BuildContext context, {
  Playlist? initial,
}) {
  return showDialog<({String name, String description})>(
    context: context,
    builder: (_) => _PlaylistFormDialog(initial: initial),
  );
}

class _PlaylistFormDialog extends StatefulWidget {
  const _PlaylistFormDialog({this.initial});

  final Playlist? initial;

  @override
  State<_PlaylistFormDialog> createState() => _PlaylistFormDialogState();
}

class _PlaylistFormDialogState extends State<_PlaylistFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _description =
      TextEditingController(text: widget.initial?.description ?? '');

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      (name: _name.text.trim(), description: _description.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    return AlertDialog(
      title: Text(editing ? 'ویرایش پلی‌لیست' : 'پلی‌لیست جدید'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              maxLength: 60,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'نام پلی‌لیست'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'نام پلی‌لیست را وارد کنید.'
                  : null,
            ),
            const SizedBox(height: Space.s8),
            TextFormField(
              controller: _description,
              maxLength: 200,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'توضیحات (اختیاری)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('انصراف'),
        ),
        TextButton(
          onPressed: _save,
          child: Text(editing ? 'ذخیره' : 'ساختن'),
        ),
      ],
    );
  }
}

/// "Delete «name»?" — returns true if confirmed.
Future<bool> confirmDeletePlaylist(BuildContext context, Playlist playlist) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('حذف پلی‌لیست'),
      content: Text('پلی‌لیست «${playlist.name}» حذف شود؟'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('انصراف'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('حذف'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Creates a playlist via the form; returns it, or null if cancelled/failed
/// (failure is shown as a message).
Future<Playlist?> createPlaylistFlow(BuildContext context, WidgetRef ref) async {
  final form = await showPlaylistForm(context);
  if (form == null || !context.mounted) return null;
  try {
    final created = await ref
        .read(playlistsProvider.notifier)
        .create(name: form.name, description: form.description);
    if (context.mounted) {
      showAppMessage(
        context,
        'پلی‌لیست «${created.name}» ساخته شد.',
        type: MessageType.success,
      );
    }
    return created;
  } on ApiException catch (e) {
    if (context.mounted) {
      showAppMessage(context, e.message, type: MessageType.error);
    }
    return null;
  }
}

/// Bottom sheet: pick a playlist (or make a new one) to add [track] to.
Future<void> showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  Track track,
) async {
  final picked = await showModalBottomSheet<Playlist>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _AddToPlaylistSheet(track: track),
  );
  if (picked == null || !context.mounted) return;
  try {
    final added =
        await ref.read(playlistsProvider.notifier).addTrack(picked, track);
    if (!context.mounted) return;
    showAppMessage(
      context,
      added
          ? '«${track.title}» به «${picked.name}» اضافه شد.'
          : 'این آهنگ از قبل در «${picked.name}» هست.',
      type: added ? MessageType.success : MessageType.info,
    );
  } on ApiException catch (e) {
    if (context.mounted) {
      showAppMessage(context, e.message, type: MessageType.error);
    }
  }
}

class _AddToPlaylistSheet extends ConsumerWidget {
  const _AddToPlaylistSheet({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider);
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s16,
                0,
                Space.s16,
                Space.s8,
              ),
              child: Text(
                'افزودن «${track.title}» به…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: const Text('پلی‌لیست جدید'),
              onTap: () async {
                final created = await createPlaylistFlow(context, ref);
                if (created != null && context.mounted) {
                  Navigator.pop(context, created);
                }
              },
            ),
            const Divider(),
            Flexible(
              child: switch (playlists) {
                AsyncValue(:final value?) when value.isEmpty => const Padding(
                    padding: EdgeInsets.all(Space.s24),
                    child: Text(
                      'هنوز پلی‌لیستی نساخته‌اید.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                AsyncValue(:final value?) => ListView.builder(
                    shrinkWrap: true,
                    itemCount: value.length,
                    itemBuilder: (context, i) => ListTile(
                      leading: PlaylistCover(playlist: value[i], size: 44),
                      title: Text(value[i].name),
                      subtitle: Text(trackCountLabel(value[i].trackCount)),
                      onTap: () => Navigator.pop(context, value[i]),
                    ),
                  ),
                AsyncValue(:final error?) => Padding(
                    padding: const EdgeInsets.all(Space.s24),
                    child: Text(
                      error is ApiException
                          ? error.message
                          : 'پلی‌لیست‌ها بارگذاری نشد.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                _ => const Padding(
                    padding: EdgeInsets.all(Space.s24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// ⋮ on a track row: "add to playlist", plus [onRemove] ("remove from this
/// playlist") on a playlist's own page.
class TrackMenuButton extends ConsumerWidget {
  const TrackMenuButton({super.key, required this.track, this.onRemove});

  final Track track;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'گزینه‌ها',
      icon: Icon(
        Icons.more_vert,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      onSelected: (action) {
        switch (action) {
          case 'add':
            showAddToPlaylistSheet(context, ref, track);
          case 'remove':
            onRemove?.call();
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'add',
          child: ListTile(
            leading: Icon(Icons.playlist_add),
            title: Text('افزودن به پلی‌لیست'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        if (onRemove != null)
          const PopupMenuItem(
            value: 'remove',
            child: ListTile(
              leading: Icon(Icons.playlist_remove),
              title: Text('حذف از این پلی‌لیست'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }
}
