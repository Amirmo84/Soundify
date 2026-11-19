import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safe_device/safe_device.dart';
import 'package:safe_device/safe_device_config.dart';

/// Overall verdict for the device.
enum SecurityLevel {
  /// Nothing found.
  secure,

  /// Developer options / USB debugging / external storage — normal on a
  /// developer's phone, but worth telling the user.
  warning,

  /// Rooted or running on an emulator — tokens and the app can be tampered
  /// with.
  insecure,
}

/// Result of [DeviceSecurityService.check]. A null field means that check
/// couldn't run (plugin error) and is shown as "unknown".
@immutable
class DeviceSecurityReport {
  const DeviceSecurityReport({
    this.rooted,
    this.emulator,
    this.developerMode,
    this.usbDebugging,
    this.externalStorage,
  });

  final bool? rooted;
  final bool? emulator;
  final bool? developerMode;
  final bool? usbDebugging;
  final bool? externalStorage;

  SecurityLevel get level {
    if (rooted == true || emulator == true) return SecurityLevel.insecure;
    if (developerMode == true ||
        usbDebugging == true ||
        externalStorage == true) {
      return SecurityLevel.warning;
    }
    return SecurityLevel.secure;
  }
}

final deviceSecurityServiceProvider = Provider<DeviceSecurityService>(
  (ref) => DeviceSecurityService(),
);

/// Checked once per app run; the result is cached.
final deviceSecurityProvider = FutureProvider<DeviceSecurityReport>(
  (ref) => ref.read(deviceSecurityServiceProvider).check(),
);

/// Root / emulator / developer-mode detection via `safe_device`.
class DeviceSecurityService {
  static bool _configured = false;

  Future<DeviceSecurityReport> check() async {
    if (!_configured) {
      // The mock-location check needs location permission, which the app
      // doesn't request (removed from the manifest) — keep it off.
      SafeDevice.init(SafeDeviceConfig(mockLocationCheckEnabled: false));
      _configured = true;
    }
    final results = await Future.wait([
      _safe(() => SafeDevice.isJailBroken),
      _safe(() async => !await SafeDevice.isRealDevice),
      _safe(() => SafeDevice.isDevelopmentModeEnable),
      _safe(() => SafeDevice.isUsbDebuggingEnabled),
      _safe(() => SafeDevice.isOnExternalStorage),
    ]);
    return DeviceSecurityReport(
      rooted: results[0],
      emulator: results[1],
      developerMode: results[2],
      usbDebugging: results[3],
      externalStorage: results[4],
    );
  }

  /// One failing check must not hide the others.
  static Future<bool?> _safe(Future<bool> Function() check) async {
    try {
      return await check();
    } on Exception catch (e) {
      debugPrint('Device security check failed: $e');
      return null;
    }
  }
}
