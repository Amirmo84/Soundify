import 'package:flutter/material.dart';

import '../../data/models/track.dart';
import '../favorites/favorite_button.dart';
import '../playlists/playlist_widgets.dart';

/// The ♡ and ⋮ ("add to playlist") buttons at the end of a track row.
class TrackRowActions extends StatelessWidget {
  const TrackRowActions({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FavoriteButton(track: track),
        TrackMenuButton(track: track),
      ],
    );
  }
}
