import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/digits.dart';
import '../../shared/widgets/status_views.dart';
import '../auth/auth_controller.dart';
import '../tracks/paged_track_list.dart';
import '../tracks/track_list_controller.dart';
import 'home_providers.dart';
import 'home_sections.dart';

/// Home tab: greeting, featured carousel, artist chips ("categories") and
/// the whole catalog with infinite scroll. Pull down to refresh everything.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(authControllerProvider).value?.user?.name;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('ساندیفای')),
      body: PagedTrackList(
        query: TrackQuery.all,
        onRefresh: () async {
          ref.invalidate(featuredTracksProvider);
          try {
            await ref.read(featuredTracksProvider.future);
          } on Object {
            // The featured row shows its own retry.
          }
        },
        leadingSlivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s16,
                Space.s8,
                Space.s16,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name == null ? 'سلام!' : 'سلام $name!',
                    style: text.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'امروز چه می‌خواهید گوش دهید؟',
                    style: text.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: FeaturedSection()),
          const SliverToBoxAdapter(child: ArtistChips()),
          const SliverToBoxAdapter(child: SectionHeader('همه آهنگ‌ها')),
        ],
        countLabel: (n) => '${toPersianDigits(n)} آهنگ',
        emptyView: const EmptyView(
          icon: Icons.library_music_outlined,
          title: 'هنوز آهنگی وجود ندارد',
        ),
      ),
    );
  }
}
