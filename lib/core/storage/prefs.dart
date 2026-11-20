import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Non-secret app settings (biometric on/off, onboarding seen, theme).
/// Tokens never go here — see `SecureTokenStorage`.
///
/// Loaded once in `main()` and injected with `overrideWithValue`, so reads
/// are synchronous everywhere else.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override in main() / tests'),
);

abstract final class PrefKeys {
  static const biometricEnabled = 'biometric_enabled';
  static const onboardingSeen = 'onboarding_seen';
  static const themeMode = 'theme_mode';
  static const notificationPermissionAsked = 'notification_permission_asked';
}
