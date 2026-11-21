import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final deviceVolumeProvider = Provider<DeviceVolume>((ref) => DeviceVolume());

/// The phone's media volume, 0.0–1.0, live: it also follows the hardware
/// volume buttons and the system volume panel.
final mediaVolumeProvider = StreamProvider<double>(
  (ref) => ref.watch(deviceVolumeProvider).changes,
);

/// The phone's media volume — the same one the hardware buttons change —
/// through the small channel in `MainActivity.kt` (no plugin needed).
/// A player-only volume could only make the music quieter than the phone's
/// own setting, which is confusing next to the hardware buttons.
class DeviceVolume {
  static const _methods = MethodChannel('ir.soundify.soundify/volume');
  static const _events = EventChannel('ir.soundify.soundify/volume/changes');

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  /// The current level, then every change.
  Stream<double> get changes => _android
      ? _events
            .receiveBroadcastStream()
            .map((v) => (v as num).toDouble())
            .distinct()
      : Stream.value(1.0);

  /// Sets the level (rounded by the phone to its volume steps).
  Future<void> set(double value) async {
    if (!_android) return;
    try {
      await _methods.invokeMethod<double>('set', value.clamp(0.0, 1.0));
    } on PlatformException catch (e) {
      debugPrint('Setting the volume failed: $e');
    }
  }
}
