import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_message.dart';
import '../../shared/widgets/status_views.dart';
import '../../shared/widgets/track_tile.dart';
import '../player/mini_player.dart';
import 'track_actions.dart';
import 'track_row_actions.dart';
import 'track_list_controller.dart';

/// A scrolling, paged list of tracks for a [TrackQuery] — used by Home
/// ("همه آهنگ‌ها"), the artist page and search results.
///
/// Handles everything the spec asks of a network list: loading skeleton,
/// empty view, error view with retry, infinite scroll (with a retry footer
/// if a page fails) and pull-to-refresh.
class PagedTrackList extends ConsumerWidget {
  const PagedTrackList({
    super.key,
    required this.query,
    required this.emptyView,
    this.leadingSlivers = const [],
    this.countLabel,
    this.onRefresh,
    this.dismissKeyboardOnDrag = false,
  });

  final TrackQuery query;

  /// Shown when the query has no tracks at all.
  final Widget emptyView;

  /// Content above the list (Home's carousel, chips, section title…).
  final List<Widget> leadingSlivers;

  /// e.g. `(n) => '$n نتیجه'`; shown above the list when it has items.
  final String Function(int total)? countLabel;

  /// Extra work on pull-to-refresh (e.g. reloading Home's featured row).
  final Future<void> Function()? onRefresh;

  final bool dismissKeyboardOnDrag;

  /// Start fetching the next page this many rows before the end.
  static const _prefetchRows = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = trackListProvider(query);
    final async = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final currentId = ref.watch(currentTrackIdProvider);

    // A failed pull-to-refresh keeps the old list; just say what happened.
    ref.listen(provider, (_, next) {
      final error = next.error;
      if (next.hasValue && error is ApiException && !next.isLoading) {
        showAppMessage(context, error.message, type: MessageType.error);
      }
    });

    final List<Widget> body;
    final state = async.value;
    if (state != null) {
      body = state.isEmpty
          ? [SliverFillRemaining(hasScrollBody: false, child: emptyView)]
          : [
              if (countLabel != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.s16,
                      0,
                      Space.s16,
                      Space.s8,
                    ),
                    child: Text(
                      countLabel!(state.totalCount),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ),
              SliverList.builder(
                itemCount: state.items.length,
                itemBuilder: (context, i) {
                  // Infinite scroll: near the end, ask for the next page.
                  // (loadMore ignores repeats, and stops after an error
                  // until the user taps retry.)
                  if (i >= state.items.length - _prefetchRows &&
                      state.hasMore &&
                      !state.isLoadingMore &&
                      state.loadMoreError == null) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => controller.loadMore(),
                    );
                  }
                  return TrackTile(
                    track: state.items[i],
                    isCurrent: state.items[i].id == currentId,
                    trailing: TrackRowActions(track: state.items[i]),
                    onTap: () => playTrack(
                      context,
                      ref,
                      queue: state.items,
                      index: i,
                    ),
                  );
                },
              ),
              SliverToBoxAdapter(
                child: LoadMoreFooter(
                  isLoading: state.isLoadingMore,
                  errorMessage: state.loadMoreError?.message,
                  onRetry: controller.loadMore,
                ),
              ),
            ];
    } else if (async.hasError) {
      final error = async.error;
      body = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(
            message: error is ApiException
                ? error.message
                : 'بارگذاری آهنگ‌ها انجام نشد.',
            onRetry: controller.refresh,
          ),
        ),
      ];
    } else {
      body = const [
        SliverToBoxAdapter(child: TrackListSkeleton(shrinkWrap: true)),
      ];
    }

    return RefreshIndicator(
      onRefresh: () => Future.wait([
        controller.refresh(),
        if (onRefresh != null) onRefresh!(),
      ]),
      child: CustomScrollView(
        // Pull-to-refresh must work even when the list is short or empty.
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: dismissKeyboardOnDrag
            ? ScrollViewKeyboardDismissBehavior.onDrag
            : ScrollViewKeyboardDismissBehavior.manual,
        slivers: [...leadingSlivers, ...body],
      ),
    );
  }
}
