import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/digits.dart';
import '../../shared/widgets/status_views.dart';
import '../tracks/paged_track_list.dart';
import '../tracks/track_list_controller.dart';
import 'search_controller.dart';

/// Search tab: live search by title or artist. Results update 400 ms after
/// typing stops (see [SearchQuery]); older requests are cancelled.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  SearchQuery get _search => ref.read(searchQueryProvider.notifier);

  void _clear() {
    _text.clear();
    _search.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final typed = _text.text.trim();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: Space.s16,
        title: TextField(
          controller: _text,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          onChanged: (value) {
            _search.onChanged(value);
            setState(() {}); // clear button / hints
          },
          onSubmitted: _search.submit,
          decoration: InputDecoration(
            hintText: 'نام آهنگ یا خواننده…',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: typed.isEmpty
                ? null
                : IconButton(
                    tooltip: 'پاک کردن',
                    icon: const Icon(Icons.close),
                    onPressed: _clear,
                  ),
            contentPadding: const EdgeInsets.symmetric(vertical: Space.s12),
          ),
        ),
      ),
      body: query.isEmpty
          ? EmptyView(
              icon: Icons.manage_search_rounded,
              title: 'جست‌وجوی آهنگ',
              message: typed.isNotEmpty && typed.length < SearchQuery.minLength
                  ? 'حداقل ${toPersianDigits(SearchQuery.minLength)} حرف وارد کنید.'
                  : 'نام اثر یا نام خواننده را بنویسید.',
            )
          : PagedTrackList(
              // A new query → a new list (the old request is cancelled).
              key: ValueKey(query),
              query: TrackQuery(search: query),
              dismissKeyboardOnDrag: true,
              leadingSlivers: const [
                SliverToBoxAdapter(child: SizedBox(height: Space.s8)),
              ],
              countLabel: (n) => '${toPersianDigits(n)} نتیجه',
              emptyView: EmptyView(
                icon: Icons.search_off_rounded,
                title: 'نتیجه‌ای یافت نشد',
                message: 'برای «$query» آهنگی پیدا نشد. عبارت دیگری را امتحان کنید.',
              ),
            ),
    );
  }
}
