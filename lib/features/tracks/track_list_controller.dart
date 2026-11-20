import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/track.dart';
import '../../data/repositories/tracks_repository.dart';

/// Which tracks a list shows: everything, a search, or one artist.
@immutable
class TrackQuery {
  const TrackQuery({this.search, this.artist});

  /// The full catalog ("همه آهنگ‌ها").
  static const all = TrackQuery();

  final String? search;
  final String? artist;

  @override
  bool operator ==(Object other) =>
      other is TrackQuery && other.search == search && other.artist == artist;

  @override
  int get hashCode => Object.hash(search, artist);

  @override
  String toString() => 'TrackQuery(search: $search, artist: $artist)';
}

/// Loaded pages of a [TrackQuery].
@immutable
class TrackListState {
  const TrackListState({
    required this.items,
    required this.page,
    required this.hasMore,
    required this.totalCount,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  final List<Track> items;

  /// Last page loaded (1-based).
  final int page;
  final bool hasMore;
  final int totalCount;

  /// The next page is being fetched (spinner at the bottom of the list).
  final bool isLoadingMore;

  /// Fetching the next page failed — the loaded items stay; the list shows
  /// a retry button at the bottom.
  final ApiException? loadMoreError;

  bool get isEmpty => items.isEmpty;

  TrackListState copyWith({
    List<Track>? items,
    int? page,
    bool? hasMore,
    int? totalCount,
    bool? isLoadingMore,
    ApiException? loadMoreError,
    bool clearLoadMoreError = false,
  }) =>
      TrackListState(
        items: items ?? this.items,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        totalCount: totalCount ?? this.totalCount,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        loadMoreError:
            clearLoadMoreError ? null : (loadMoreError ?? this.loadMoreError),
      );
}

/// A paged track list per [TrackQuery] — used by "all tracks", the artist
/// page and search.
///
/// Auto-disposed: when nothing shows a query any more (e.g. the search text
/// changed), its provider is disposed and its in-flight request cancelled,
/// so a slow old response can never overwrite newer results.
///
/// No automatic retry: the screens show an explicit "تلاش مجدد" button.
final trackListProvider = AsyncNotifierProvider.autoDispose
    .family<TrackListController, TrackListState, TrackQuery>(
  TrackListController.new,
  retry: (_, _) => null,
);

class TrackListController extends AsyncNotifier<TrackListState> {
  TrackListController(this.query);

  final TrackQuery query;

  /// Cancels this build's requests when the provider is rebuilt/disposed.
  CancelToken _cancel = CancelToken();

  /// Bumped on every (re)build; a page that arrives for an older build is
  /// dropped (e.g. "load more" finishing after a pull-to-refresh).
  int _generation = 0;

  TracksRepository get _repo => ref.read(tracksRepositoryProvider);

  @override
  Future<TrackListState> build() async {
    final token = _cancel = CancelToken();
    _generation++;
    ref.onDispose(token.cancel);

    final first = await _repo.list(
      query: query.search,
      artist: query.artist,
      cancelToken: token,
    );
    return TrackListState(
      items: first.items,
      page: 1,
      hasMore: first.hasMore,
      totalCount: first.totalCount,
    );
  }

  /// Fetches the next page (infinite scroll). Safe to call repeatedly: it
  /// does nothing while a page is loading or when there are no more pages.
  /// Also used as "retry" after a load-more error.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        state.isLoading ||
        !current.hasMore ||
        current.isLoadingMore) {
      return;
    }
    final gen = _generation;
    state = AsyncData(
      current.copyWith(isLoadingMore: true, clearLoadMoreError: true),
    );
    try {
      final next = await _repo.list(
        page: current.page + 1,
        query: query.search,
        artist: query.artist,
        cancelToken: _cancel,
      );
      if (gen != _generation) return;
      final latest = state.requireValue;
      // The catalog can shift between requests — never show a track twice.
      final seen = latest.items.map((t) => t.id).toSet();
      state = AsyncData(
        latest.copyWith(
          items: [...latest.items, ...next.items.where((t) => seen.add(t.id))],
          page: current.page + 1,
          hasMore: next.hasMore,
          totalCount: next.totalCount,
          isLoadingMore: false,
        ),
      );
    } on ApiException catch (e) {
      if (gen != _generation || e.code == 'cancelled') return;
      state = AsyncData(
        state.requireValue.copyWith(isLoadingMore: false, loadMoreError: e),
      );
    }
  }

  /// Pull-to-refresh: reloads from page 1. The current items stay visible
  /// until the new ones arrive. Never throws (errors end up in [state]).
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object {
      // Shown through state (AsyncError with the previous items).
    }
  }
}
