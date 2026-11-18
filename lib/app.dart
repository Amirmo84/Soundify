import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/dev/theme_preview_screen.dart';

/// Root widget: themes, Persian locale (→ RTL) and, from Step 3, the router.
class SoundifyApp extends ConsumerWidget {
  const SoundifyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),

      // Persian only. A right-to-left locale makes MaterialApp wrap the whole
      // app in Directionality(rtl): rows, paddings, icons, back arrows, text
      // fields and the navigation bar all flip automatically.
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,

      // Temporary — replaced by MaterialApp.router (go_router) in Step 3.
      home: const ThemePreviewScreen(),
    );
  }
}
