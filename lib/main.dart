import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

Future<void> main() async {
  // Needed before any plugin call made ahead of runApp (later steps add
  // JustAudioBackground.init and reading the onboarding flag here).
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const ProviderScope(child: SoundifyApp()));
}
