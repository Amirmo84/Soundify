import 'package:flutter/material.dart';

import '../../data/models/track.dart';
import '../favorites/favorite_button.dart';
import '../playlists/playlist_widgets.dart';

/// The ♡ and ⋮ ("add to playlist") buttons at the end of a track row.
class TrackRowActions extends StatelessWidget {
  const TrackRowActions({
    super.key,
    required this.track,
    this.offerUndoOnUnlike = false,
  });

  final Track track;
  final bool offerUndoOnUnlike;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FavoriteButton(track: track, offerUndo: offerUndoOnUnlike),
        TrackMenuButton(track: track),
      ],
    );
  }
}
