import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Kind of bottom message; decides its colour and icon.
enum MessageType {
  /// Something worked: "code sent", "password changed"… (green)
  success,

  /// Something failed: server/network/validation errors. (red)
  error,

  /// Neutral notice, often with an action. (blue)
  info,
}

/// Shows a floating message at the bottom of the screen, replacing any
/// message that is currently visible. Every message in the app goes
/// through here so the three types always look the same.
void showAppMessage(
  BuildContext context,
  String message, {
  MessageType type = MessageType.info,
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 4),
}) =>
    showAppMessageOn(
      ScaffoldMessenger.of(context),
      message,
      type: type,
      action: action,
      duration: duration,
    );

/// Same, on a [messenger] captured earlier — for messages shown after an
/// `await`, when the widget that asked may already be gone (e.g. a list row
/// removed by the action itself).
void showAppMessageOn(
  ScaffoldMessengerState messenger,
  String message, {
  MessageType type = MessageType.info,
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 4),
}) {
  final (color, icon) = switch (type) {
    MessageType.success => (AppPalette.messageSuccess, Icons.check_circle),
    MessageType.error => (AppPalette.messageError, Icons.error),
    MessageType.info => (AppPalette.messageInfo, Icons.info),
  };
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: color,
        duration: duration,
        action: action,
        content: Row(
          children: [
            // Icon too, so the type isn't conveyed by colour alone.
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: Space.s12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}
