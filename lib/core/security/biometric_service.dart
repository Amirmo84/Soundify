import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Result of a fingerprint / face prompt.
enum BiometricResult {
  success,

  /// User dismissed the prompt — not an error, show nothing.
  cancelled,

  /// No sensor, or nothing enrolled / no screen lock set.
  notAvailable,

  /// Too many failed attempts.
  lockedOut,
  failed;

  /// Persian message for the UI; null when nothing should be shown.
  String? get message => switch (this) {
        success || cancelled => null,
        notAvailable =>
          'حسگر بیومتریک در دسترس نیست یا اثر انگشتی ثبت نشده است.',
        lockedOut => 'تلاش‌های ناموفق زیاد بود. کمی بعد دوباره امتحان کنید.',
        failed => 'احراز هویت بیومتریک انجام نشد.',
      };
}

final biometricServiceProvider = Provider<BiometricService>(
  (ref) => BiometricService(),
);

/// Thin wrapper over `local_auth` (fingerprint / face unlock).
class BiometricService {
  BiometricService([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// Hardware present AND at least one fingerprint/face enrolled.
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Exception catch (e) {
      debugPrint('Biometric availability check failed: $e');
      return false;
    }
  }

  Future<BiometricResult> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        // Keep the prompt if the app is briefly backgrounded.
        persistAcrossBackgrounding: true,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'ورود به ساندیفای',
            signInHint: 'انگشت خود را روی حسگر قرار دهید',
            cancelButton: 'انصراف',
          ),
        ],
      );
      return ok ? BiometricResult.success : BiometricResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.userRequestedFallback ||
        LocalAuthExceptionCode.timeout =>
          BiometricResult.cancelled,
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable =>
          BiometricResult.notAvailable,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout =>
          BiometricResult.lockedOut,
        _ => BiometricResult.failed,
      };
    }
  }
}
