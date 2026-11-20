import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/prefs.dart';

final notificationPermissionProvider = Provider<NotificationPermission>(
  (ref) => NotificationPermission(),
);

/// Android 13+ `POST_NOTIFICATIONS` runtime permission, needed to show the
/// media notification (playback itself works without it). Talks to the
/// small channel in `MainActivity.kt`; always "granted" below Android 13.
class NotificationPermission {
  static const _channel =
      MethodChannel('ir.soundify.soundify/notifications');

  Future<bool> isGranted() => _call('isGranted');

  /// Shows the system dialog; true if the user allowed it.
  Future<bool> request() => _call('request');

  Future<bool> _call(String method) async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on PlatformException catch (e) {
      debugPrint('Notification permission $method failed: $e');
      return false;
    } on MissingPluginException {
      return true; // not running on a device (tests)
    }
  }
}

/// Asks for the notification permission once per install — at the first
/// playback, when the reason is obvious. Not again after that (Android
/// itself stops showing the dialog after two refusals, and the user can
/// still enable it in the system settings).
final notificationPromptProvider = Provider<NotificationPrompt>(
  (ref) => NotificationPrompt(ref),
);

class NotificationPrompt {
  NotificationPrompt(this._ref);

  final Ref _ref;

  Future<void> askOnceIfNeeded() async {
    final prefs = _ref.read(sharedPreferencesProvider);
    if (prefs.getBool(PrefKeys.notificationPermissionAsked) ?? false) return;
    final permission = _ref.read(notificationPermissionProvider);
    if (await permission.isGranted()) return;
    await prefs.setBool(PrefKeys.notificationPermissionAsked, true);
    await permission.request();
  }
}
