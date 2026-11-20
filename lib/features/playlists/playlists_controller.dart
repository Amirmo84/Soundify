import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../data/repositories/playlists_repository.dart';
import '../auth/auth_controller.dart';

/// The signed-in user's playlists. Loaded on sign-in, emptied on sign-out.
final playlistsProvider =
    AsyncNotifierProvider<PlaylistsController, List<Playlist>>(
  PlaylistsController.new,
  retry: (_, _) => null,
);

/// One playlist with its tracks (`GET /playlists/:id/`).
final playlistDetailProvider = AsyncNotifierProvider.autoDispose
    .family<PlaylistDetailController, Playlist, String>(
  PlaylistDetailController.new,
  retry: (_, _) => null,
);

/// Create / edit / delete playlists and add tracks to them. Changes show
/// at once; failed edits/deletes are rolled back and the [ApiException]
/// rethrown for the UI to show.
class PlaylistsController extends AsyncNotifier<List<Playlist>> {
  PlaylistsRepository get _repo => ref.read(playlistsRepositoryProvider);

  @override
  Future<List<Playlist>> build() async {
    final signedIn = await ref.watch(
      authControllerProvider.selectAsync((s) => s.isSignedIn),
    );
    if (!signedIn) return const [];
    return _repo.list();
  }

  Future<Playlist> create({required String name, String description = ''}) async {
    final created = await _repo.create(name: name, description: description);
    final current = state.value;
    if (current != null) state = AsyncData([created, ...current]);
    return created;
  }

  Future<void> edit(
    Playlist playlist, {
    required String name,
    required String description,
  }) async {
    final before = state.value;
    _replace(playlist.copyWith(name: name, description: description));
    try {
      await _repo.update(playlist.id, name: name, description: description);
      ref.invalidate(playlistDetailProvider(playlist.id));
    } catch (_) {
      if (before != null) state = AsyncData(before);
      rethrow;
    }
  }

  Future<void> delete(Playlist playlist) async {
    final before = state.value;
    if (before != null) {
      state = AsyncData(before.where((p) => p.id != playlist.id).toList());
    }
    try {
      await _repo.delete(playlist.id);
    } catch (_) {
      if (before != null) state = AsyncData(before);
      rethrow;
    }
  }

  /// Returns false if [track] was already in the playlist.
  Future<bool> addTrack(Playlist playlist, Track track) async {
    final added = await _repo.addTrack(playlist.id, track.id);
    if (added) {
      final current = _find(playlist.id) ?? playlist;
      _replace(
        current.copyWith(
          trackCount: current.trackCount + 1,
          coverUrl: current.coverUrl.isEmpty ? track.coverUrl : null,
        ),
      );
      ref.invalidate(playlistDetailProvider(playlist.id));
    }
    return added;
  }

  /// Keeps a playlist's count/cover in step with its detail page.
  void syncFromDetail(Playlist detail) {
    final current = _find(detail.id);
    if (current == null) return;
    _replace(
      current.copyWith(
        name: detail.name,
        description: detail.description,
        trackCount: detail.tracks?.length ?? detail.trackCount,
        coverUrl: detail.coverUrl,
      ),
    );
  }

  /// Pull-to-refresh / retry. Never throws (errors end up in [state]).
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object {
      // Shown through state.
    }
  }

  Playlist? _find(String id) {
    for (final p in state.value ?? const <Playlist>[]) {
      if (p.id == id) return p;
    }
    return null;
  }

  void _replace(Playlist updated) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData([
      for (final p in current) p.id == updated.id ? updated : p,
    ]);
  }
}

/// A playlist's page: its tracks; removing one is instant (rolled back if
/// the server refuses).
class PlaylistDetailController extends AsyncNotifier<Playlist> {
  PlaylistDetailController(this.id);

  final String id;

  PlaylistsRepository get _repo => ref.read(playlistsRepositoryProvider);

  @override
  Future<Playlist> build() async {
    final playlist = await _repo.get(id);
    ref.read(playlistsProvider.notifier).syncFromDetail(playlist);
    return playlist;
  }

  Future<void> removeTrack(Track track) async {
    final before = state.value;
    if (before == null) return;
    final remaining = [...?before.tracks]..removeWhere((t) => t.id == track.id);
    final after = before.copyWith(
      tracks: remaining,
      trackCount: remaining.length,
      coverUrl: remaining.isEmpty ? '' : remaining.first.coverUrl,
    );
    state = AsyncData(after);
    ref.read(playlistsProvider.notifier).syncFromDetail(after);
    try {
      await _repo.removeTrack(id, track.id);
    } catch (_) {
      state = AsyncData(before);
      ref.read(playlistsProvider.notifier).syncFromDetail(before);
      rethrow;
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object {
      // Shown through state.
    }
  }
}
