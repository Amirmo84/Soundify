import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/digits.dart';

/// The search text actually sent to the server, *debounced*: it updates
/// [SearchQuery.debounce] after the user stops typing, so typing "ebi"
/// makes one request instead of three.
///
/// Empty means "no search" (the screen shows a hint). The results for a
/// query come from `trackListProvider(TrackQuery(search: query))`, which is
/// auto-disposed — when the query changes, the previous request is
/// cancelled.
final searchQueryProvider =
    NotifierProvider<SearchQuery, String>(SearchQuery.new);

class SearchQuery extends Notifier<String> {
  static const debounce = Duration(milliseconds: 400);

  /// Shorter input doesn't search (too many meaningless matches).
  static const minLength = 2;

  Timer? _timer;

  @override
  String build() {
    ref.onDispose(() => _timer?.cancel());
    return '';
  }

  /// Every keystroke. Persian digits are converted (titles use ASCII).
  void onChanged(String text) {
    _timer?.cancel();
    final query = _normalize(text);
    if (query.length < minLength) {
      state = ''; // clearing / too short takes effect immediately
      return;
    }
    if (query == state) return;
    _timer = Timer(debounce, () => state = query);
  }

  /// Keyboard "search" button: no need to wait for the debounce.
  void submit(String text) {
    _timer?.cancel();
    final query = _normalize(text);
    state = query.length < minLength ? '' : query;
  }

  void clear() {
    _timer?.cancel();
    state = '';
  }

  static String _normalize(String text) =>
      normalizeDigits(text.trim()).replaceAll(RegExp(r'\s+'), ' ');
}
