import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../../data/repositories/tracks_repository.dart';
import '../tracks/track_list_controller.dart';

/// The featured tracks ("منتخب‌ها"). Refresh with `ref.invalidate`.
/// No automatic retry — the home screen shows a retry button.
final featuredTracksProvider = FutureProvider<List<Track>>(
  (ref) => ref.read(tracksRepositoryProvider).featured(),
  retry: (_, _) => null,
);

/// Artists for the home screen's chips ("categories"): the API has no genre
/// field, so they are the most frequent artists among the featured tracks
/// and the tracks loaded so far. Grows as more of the catalog is loaded.
final homeArtistsProvider = Provider<List<String>>((ref) {
  final featured = ref.watch(featuredTracksProvider).value ?? const [];
  final all = ref.watch(trackListProvider(TrackQuery.all)).value?.items ??
      const <Track>[];
  return topArtists([...featured, ...all]);
});

/// Distinct non-empty artists of [tracks], most frequent first (ties keep
/// first-seen order), at most [limit].
List<String> topArtists(Iterable<Track> tracks, {int limit = 12}) {
  final counts = <String, int>{};
  for (final t in tracks) {
    final artist = t.artist.trim();
    if (artist.isNotEmpty) counts[artist] = (counts[artist] ?? 0) + 1;
  }
  final order = counts.keys.toList();
  final ranked = [...order]
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : order.indexOf(a).compareTo(order.indexOf(b));
    });
  return ranked.take(limit).toList();
}
