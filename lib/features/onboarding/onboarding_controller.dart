import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/prefs.dart';

/// Whether the intro slider was already shown. Saved on finish/skip, so it
/// appears only on the first launch after install.
final onboardingSeenProvider =
    NotifierProvider<OnboardingSeen, bool>(OnboardingSeen.new);

class OnboardingSeen extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(PrefKeys.onboardingSeen) ??
      false;

  Future<void> markSeen() async {
    await ref
        .read(sharedPreferencesProvider)
        .setBool(PrefKeys.onboardingSeen, true);
    state = true;
  }
}
