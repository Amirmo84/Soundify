import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../../data/repositories/favorites_repository.dart';
import '../auth/auth_controller.dart';

/// The signed-in user's liked tracks, newest first. Loaded on sign-in,
/// emptied on sign-out. No automatic retry (the screen has a retry button).
final favoritesProvider =
    AsyncNotifierProvider<FavoritesController, List<Track>>(
  FavoritesController.new,
  retry: (_, _) => null,
);

/// Whether [track] is liked: from the favorites list once it's loaded,
/// otherwise the catalog's own `is_favorite`.
final isFavoriteProvider = Provider.family<bool, Track>((ref, track) {
  final favorites = ref.watch(favoritesProvider).value;
  if (favorites == null) return track.isFavorite;
  return favorites.any((t) => t.id == track.id);
});

class FavoritesController extends AsyncNotifier<List<Track>> {
  /// Track ids with a like/unlike request in flight.
  final _pending = <String>{};

  FavoritesRepository get _repo => ref.read(favoritesRepositoryProvider);

  @override
  Future<List<Track>> build() async {
    // Waits for the session to be restored, then reloads only when the
    // signed-in status changes (login / logout), not on every auth update.
    final signedIn = await ref.watch(
      authControllerProvider.selectAsync((s) => s.isSignedIn),
    );
    if (!signedIn) return const [];
    return _repo.list();
  }

  /// Like ↔ unlike, **optimistically**: the UI updates at once, the server
  /// right after. If the request fails, the change is rolled back and the
  /// [ApiException] rethrown for the UI to show. Taps on a track whose
  /// request is still running are ignored.
  Future<void> toggle(Track track) async {
    if (!_pending.add(track.id)) return;
    final before = state.value;
    // (Not via isFavoriteProvider — it depends on this provider.)
    final liked =
        before?.any((t) => t.id == track.id) ?? track.isFavorite;
    try {
      if (before != null) {
        state = AsyncData(
          liked
              ? before.where((t) => t.id != track.id).toList()
              : [track.copyWith(isFavorite: true), ...before],
        );
      }
      if (liked) {
        await _repo.remove(track.id);
      } else {
        await _repo.add(track.id);
      }
      // List wasn't loaded (e.g. it had failed): load it now.
      if (before == null) ref.invalidateSelf();
    } catch (_) {
      if (before != null) state = AsyncData(before);
      rethrow;
    } finally {
      _pending.remove(track.id);
    }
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
}
