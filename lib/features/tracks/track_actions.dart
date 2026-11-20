import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../../shared/widgets/app_message.dart';

/// What happens when a track is tapped anywhere in the app: play
/// `queue[index]`, with the rest of [queue] as up next.
///
/// The single entry point the player (Step 8) plugs into; until then it
/// only says playback is coming.
void playTrack(
  BuildContext context,
  WidgetRef ref, {
  required List<Track> queue,
  required int index,
}) {
  showAppMessage(context, 'پخش «${queue[index].title}» به‌زودی فعال می‌شود.');
}
