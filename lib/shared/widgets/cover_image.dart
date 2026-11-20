import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Album cover from the network, cached on disk.
///
/// Covers are hosted on Google's image servers, which can be slow or
/// blocked; while loading, on error, or with no URL it shows a gradient
/// placeholder with a music note. The gradient is picked from [seed]
/// (e.g. the track id) so different tracks look different.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.url,
    required this.size,
    this.seed = '',
    this.radius = Radii.sm,
  });

  final String url;
  final double size;
  final String seed;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(size: size, seed: seed);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: url.isEmpty
            ? placeholder
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                // Decode at display size, not the full 544 px.
                memCacheWidth:
                    (size * MediaQuery.devicePixelRatioOf(context)).round(),
                fadeInDuration: const Duration(milliseconds: 200),
                placeholder: (_, _) => placeholder,
                errorWidget: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.size, required this.seed});

  final double size;
  final String seed;

  static const _gradients = [
    [AppPalette.brand, AppPalette.accent],
    [Color(0xFF5B8DEF), AppPalette.brand],
    [AppPalette.accent, Color(0xFFFFA45C)],
    [Color(0xFF2EBD85), Color(0xFF5B8DEF)],
    [Color(0xFF8E5CFF), Color(0xFF2A2A36)],
  ];

  @override
  Widget build(BuildContext context) {
    // Stable across app runs (String.hashCode isn't guaranteed to be).
    final hash = seed.codeUnits.fold(0, (h, c) => (h * 31 + c) & 0x7fffffff);
    final colors = _gradients[hash % _gradients.length];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: colors,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          color: Colors.white.withValues(alpha: 0.85),
          size: size * 0.42,
        ),
      ),
    );
  }
}
