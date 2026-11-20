import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/digits.dart';
import '../../data/models/track.dart';
import 'cover_image.dart';

/// One track in a list: cover, title, "artist · album", duration
/// (Persian digits). [trailing] goes after the duration — the like button
/// and "more" menu in Step 7. [isCurrent] highlights the playing track.
class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    this.onTap,
    this.trailing,
    this.isCurrent = false,
  });

  final Track track;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final subtitle = [track.artist, track.album]
        .where((s) => s.trim().isNotEmpty)
        .join(' · ');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s8,
        ),
        child: Row(
          children: [
            CoverImage(url: track.coverUrl, seed: track.id, size: 52),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isCurrent) ...[
                        Icon(
                          Icons.graphic_eq_rounded,
                          size: 16,
                          color: scheme.primary,
                          semanticLabel: 'در حال پخش',
                        ),
                        const SizedBox(width: Space.s4),
                      ],
                      Expanded(
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: isCurrent ? scheme.primary : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: Space.s8),
            Text(
              formatDuration(track.duration),
              style: text.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
