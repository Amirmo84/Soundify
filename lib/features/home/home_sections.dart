import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/track.dart';
import '../../shared/widgets/cover_image.dart';
import '../tracks/track_actions.dart';
import 'home_providers.dart';

/// Bold section title with an optional trailing widget.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s24,
        Space.s16,
        Space.s12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// "منتخب‌ها": horizontal carousel of large cover cards.
class FeaturedSection extends ConsumerWidget {
  const FeaturedSection({super.key});

  static const _cardSize = 148.0;
  static const _height = _cardSize + 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featured = ref.watch(featuredTracksProvider);
    final scheme = Theme.of(context).colorScheme;

    final Widget content;
    if (featured.value case final tracks?) {
      if (tracks.isEmpty) return const SizedBox.shrink();
      content = ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Space.s16),
        itemCount: tracks.length,
        separatorBuilder: (_, _) => const SizedBox(width: Space.s12),
        itemBuilder: (context, i) => _FeaturedCard(
          track: tracks[i],
          size: _cardSize,
          onTap: () => playTrack(context, ref, queue: tracks, index: i),
        ),
      );
    } else if (featured.hasError) {
      content = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'منتخب‌ها بارگذاری نشد.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            TextButton.icon(
              onPressed: () => ref.invalidate(featuredTracksProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('تلاش مجدد'),
            ),
          ],
        ),
      );
    } else {
      // Loading: grey cards in the same shape.
      content = ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Space.s16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 4,
        separatorBuilder: (_, _) => const SizedBox(width: Space.s12),
        itemBuilder: (_, _) => Container(
          width: _cardSize,
          height: _cardSize,
          margin: const EdgeInsets.only(bottom: 56),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Radii.lg),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('منتخب‌ها'),
        SizedBox(height: _height, child: content),
      ],
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.track,
    required this.size,
    required this.onTap,
  });

  final Track track;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.lg),
      child: SizedBox(
        width: size,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CoverImage(
              url: track.coverUrl,
              seed: track.id,
              size: size,
              radius: Radii.lg,
            ),
            const SizedBox(height: Space.s8),
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "خواننده‌ها": artist chips (the catalog's categories). Tapping one opens
/// that artist's tracks.
class ArtistChips extends ConsumerWidget {
  const ArtistChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artists = ref.watch(homeArtistsProvider);
    if (artists.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('خواننده‌ها'),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            itemCount: artists.length,
            separatorBuilder: (_, _) => const SizedBox(width: Space.s8),
            itemBuilder: (context, i) => ActionChip(
              avatar: const Icon(Icons.person_outline, size: 18),
              label: Text(artists[i]),
              onPressed: () => context.push(Routes.artistPath(artists[i])),
            ),
          ),
        ),
      ],
    );
  }
}
