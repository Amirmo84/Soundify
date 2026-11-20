import 'package:flutter/material.dart';

import '../../core/utils/digits.dart';
import '../../shared/widgets/status_views.dart';
import '../tracks/paged_track_list.dart';
import '../tracks/track_list_controller.dart';

/// All tracks of one artist (`/tracks/?artist=`), opened from Home's chips.
class ArtistScreen extends StatelessWidget {
  const ArtistScreen({super.key, required this.artist});

  final String artist;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(artist)),
      body: PagedTrackList(
        query: TrackQuery(artist: artist),
        countLabel: (n) => '${toPersianDigits(n)} آهنگ',
        emptyView: const EmptyView(
          icon: Icons.person_search_outlined,
          title: 'آهنگی از این خواننده پیدا نشد',
        ),
      ),
    );
  }
}
