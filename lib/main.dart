import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/storage/prefs.dart';
import 'core/theme/app_colors.dart';

Future<void> main() async {
  // Needed before any plugin call made ahead of runApp.
  WidgetsFlutterBinding.ensureInitialized();

  // Background playback + media notification / lock-screen controls.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'ir.soundify.soundify.playback',
    androidNotificationChannelName: 'پخش موسیقی',
    // Can't be swiped away while playing; becomes dismissable when paused.
    androidNotificationOngoing: true,
    // White status-bar silhouette of the logo (a colour icon shows as a
    // white square there), tinted with the brand violet.
    androidNotificationIcon: 'drawable/ic_stat_soundify',
    notificationColor: AppPalette.brand,
  );

  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const SoundifyApp(),
    ),
  );
}
