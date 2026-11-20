import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/notification_permission.dart';
import '../../data/models/track.dart';
import '../../shared/widgets/app_message.dart';
import '../player/player_controller.dart';
import '../player/player_engine.dart';

/// What happens when a track is tapped anywhere in the app: play
/// `queue[index]`, with the rest of [queue] as up next.
Future<void> playTrack(
  BuildContext context,
  WidgetRef ref, {
  required List<Track> queue,
  required int index,
}) async {
  try {
    await ref.read(playerControllerProvider.notifier).playQueue(queue, index);
    // First playback: ask (once) to show the media notification (Android 13+).
    await ref.read(notificationPromptProvider).askOnceIfNeeded();
  } on PlayerFailure catch (e) {
    if (context.mounted) {
      showAppMessage(context, e.message, type: MessageType.error);
    }
  }
}
