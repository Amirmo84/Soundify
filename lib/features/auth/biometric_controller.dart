import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/biometric_service.dart';
import '../../core/storage/prefs.dart';
import 'auth_controller.dart';

/// Whether this device can use biometrics right now (sensor + enrolled).
final biometricAvailableProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.read(biometricServiceProvider).isAvailable(),
);

/// "Login with fingerprint" setting. Only the on/off flag is stored (in
/// SharedPreferences); the tokens it protects stay in secure storage.
final biometricEnabledProvider =
    NotifierProvider<BiometricSettings, bool>(BiometricSettings.new);

class BiometricSettings extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(sharedPreferencesProvider).getBool(PrefKeys.biometricEnabled) ??
      false;

  /// Turning it on requires a successful scan first.
  Future<BiometricResult> enable() async {
    final result = await ref
        .read(biometricServiceProvider)
        .authenticate('برای فعال‌سازی ورود با اثر انگشت، احراز هویت کنید');
    if (result == BiometricResult.success) await _save(true);
    return result;
  }

  Future<void> disable() => _save(false);

  Future<void> _save(bool value) async {
    await ref
        .read(sharedPreferencesProvider)
        .setBool(PrefKeys.biometricEnabled, value);
    state = value;
  }
}

/// True while the app is locked behind the biometric prompt.
///
/// Locked at startup when a saved session is restored with biometrics on.
/// A fresh login (password / OTP / reset) never shows the lock, and signing
/// out turns biometrics off so it doesn't carry over to the next account.
final appLockProvider = NotifierProvider<AppLock, bool>(AppLock.new);

class AppLock extends Notifier<bool> {
  @override
  bool build() {
    ref.listen(authControllerProvider, (prev, next) {
      final wasSignedIn = prev?.value?.isSignedIn;
      final isSignedIn = next.value?.isSignedIn;
      if (wasSignedIn == false && isSignedIn == true) {
        state = false; // fresh login: the user just proved who they are
      } else if (wasSignedIn == true && isSignedIn == false) {
        state = false;
        ref.read(biometricEnabledProvider.notifier).disable();
      }
    });
    return ref.read(biometricEnabledProvider);
  }

  Future<BiometricResult> unlock() async {
    final result = await ref
        .read(biometricServiceProvider)
        .authenticate('برای ورود به حساب، احراز هویت کنید');
    if (result == BiometricResult.success) state = false;
    return result;
  }
}
