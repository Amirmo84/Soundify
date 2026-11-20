import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Full-area "nothing here" view: icon, title, optional message/action.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: scheme.onSurfaceVariant),
            const SizedBox(height: Space.s16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (message != null) ...[
              const SizedBox(height: Space.s8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: Space.s24),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Full-area error with a retry button ("خطای اتصال" + "تلاش مجدد").
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  /// Usually `ApiException.message` (Persian).
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: Icons.cloud_off_rounded,
      title: 'مشکلی پیش آمد',
      message: message,
      action: FilledButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('تلاش مجدد'),
        style: FilledButton.styleFrom(minimumSize: const Size(160, 48)),
      ),
    );
  }
}

/// Loading placeholder shaped like a list of tracks (pulsing grey rows),
/// so the layout doesn't jump when the real rows arrive.
class TrackListSkeleton extends StatefulWidget {
  const TrackListSkeleton({super.key, this.count = 8, this.shrinkWrap = false});

  final int count;

  /// For use inside another scrollable (e.g. a sliver list section).
  final bool shrinkWrap;

  @override
  State<TrackListSkeleton> createState() => _TrackListSkeletonState();
}

class _TrackListSkeletonState extends State<TrackListSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(Radii.sm / 2),
          ),
        );

    return Semantics(
      label: 'در حال بارگذاری',
      child: FadeTransition(
        opacity: Tween(begin: 0.4, end: 1.0).animate(_pulse),
        child: ListView.builder(
          shrinkWrap: widget.shrinkWrap,
          physics: widget.shrinkWrap
              ? const NeverScrollableScrollPhysics()
              : const AlwaysScrollableScrollPhysics(),
          itemCount: widget.count,
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s16,
              vertical: Space.s8,
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(i.isEven ? 160 : 120, 14),
                      const SizedBox(height: Space.s8),
                      bar(i.isEven ? 100 : 140, 10),
                    ],
                  ),
                ),
                bar(32, 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom of a paged list: spinner while the next page loads, an inline
/// retry when it failed, nothing otherwise.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.isLoading,
    required this.onRetry,
    this.errorMessage,
  });

  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.all(Space.s16),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    final error = errorMessage;
    if (error == null) return const SizedBox(height: Space.s16);
    return Padding(
      padding: const EdgeInsets.all(Space.s16),
      child: Column(
        children: [
          Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: Space.s8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('تلاش مجدد'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(140, 44)),
          ),
        ],
      ),
    );
  }
}
