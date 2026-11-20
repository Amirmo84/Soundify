import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/track.dart';
import '../../shared/widgets/app_message.dart';
import 'favorites_controller.dart';

/// ❤ like / unlike. Flips instantly (optimistic) and confirms with a
/// message: liking → green "added"; unliking → "removed" with an undo
/// (بازگرداندن). If the server refuses, it flips back with an error.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.track});

  final Track track;

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool liked) async {
    final favorites = ref.read(favoritesProvider.notifier);
    // Captured now: unliking in the favorites tab removes this row (and
    // this button) before the server answers.
    final messenger = ScaffoldMessenger.of(context);
    try {
      await favorites.toggle(track);
      if (liked) {
        showAppMessageOn(
          messenger,
          '«${track.title}» از علاقه‌مندی‌ها حذف شد.',
          action: SnackBarAction(
            label: 'بازگرداندن',
            onPressed: () => favorites.toggle(track),
          ),
        );
      } else {
        showAppMessageOn(
          messenger,
          '«${track.title}» به علاقه‌مندی‌ها اضافه شد.',
          type: MessageType.success,
        );
      }
    } on ApiException catch (e) {
      showAppMessageOn(messenger, e.message, type: MessageType.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(isFavoriteProvider(track));
    return IconButton(
      tooltip: liked ? 'حذف از علاقه‌مندی‌ها' : 'افزودن به علاقه‌مندی‌ها',
      onPressed: () => _toggle(context, ref, liked),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: liked
            ? const Icon(
                Icons.favorite_rounded,
                key: ValueKey(true),
                color: AppPalette.accent,
              )
            : Icon(
                Icons.favorite_border_rounded,
                key: const ValueKey(false),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
      ),
    );
  }
}
