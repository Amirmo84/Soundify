import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_mode_provider.dart';

/// TEMPORARY screen to check fonts, RTL layout and light/dark themes.
/// Deleted in Step 3 when the real router and screens arrive.
class ThemePreviewScreen extends ConsumerWidget {
  const ThemePreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text(AppConfig.appNameFa)),
      body: ListView(
        padding: const EdgeInsets.all(Space.s16),
        children: [
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('سیستم')),
              ButtonSegment(value: ThemeMode.light, label: Text('روشن')),
              ButtonSegment(value: ThemeMode.dark, label: Text('تاریک')),
            ],
            selected: {mode},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).setMode(s.first),
          ),
          const SizedBox(height: Space.s24),
          Text('پخش آنلاین موسیقی', style: text.headlineSmall),
          const SizedBox(height: Space.s8),
          Text(
            'این صفحه موقت است و فقط برای بررسی فونت، راست‌چین بودن و '
            'حالت روشن/تاریک استفاده می‌شود.',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: Space.s24),
          const TextField(
            decoration: InputDecoration(
              labelText: 'ایمیل',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: Space.s16),
          FilledButton(onPressed: () {}, child: const Text('ورود')),
          const SizedBox(height: Space.s12),
          OutlinedButton(onPressed: () {}, child: const Text('ثبت‌نام')),
          const SizedBox(height: Space.s24),
          Card(
            child: ListTile(
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.sm),
                  gradient: const LinearGradient(
                    colors: [AppPalette.brand, AppPalette.accent],
                  ),
                ),
                child: const Icon(Icons.music_note, color: Colors.white),
              ),
              title: const Text('نام آهنگ'),
              subtitle: const Text('خواننده · آلبوم'),
              trailing: const Text('۳:۵۸'),
            ),
          ),
          const SizedBox(height: Space.s16),
          Slider(value: 0.35, onChanged: (_) {}),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'خانه'),
          NavigationDestination(icon: Icon(Icons.search), label: 'جست‌وجو'),
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            label: 'کتابخانه',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'پروفایل',
          ),
        ],
      ),
    );
  }
}
