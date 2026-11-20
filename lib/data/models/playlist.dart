import 'package:flutter/foundation.dart';

import 'track.dart';

/// A user playlist. [tracks] is only filled when loaded from the detail
/// endpoint (`GET /playlists/:id/`); lists only carry [trackCount].
@immutable
class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    this.description = '',
    this.isPublic = false,
    this.trackCount = 0,
    this.coverUrl = '',
    this.tracks,
  });

  final String id;
  final String name;
  final String description;
  final bool isPublic;
  final int trackCount;

  /// Its first track's cover (known once the detail is loaded); may be empty.
  final String coverUrl;
  final List<Track>? tracks;

  /// `Playlist` (list items, create, PATCH):
  /// `{id, name, description, is_public, track_count, created_at, updated_at}`.
  /// `PlaylistDetail` (`GET /playlists/:id/`) adds `tracks`: tracks with a
  /// 0-based `position`. The API has no cover field — the first track's
  /// cover is used.
  factory Playlist.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['tracks'];
    List<Track>? tracks;
    if (rawTracks is List) {
      final ordered = [...rawTracks.whereType<Map<String, dynamic>>()]
        ..sort(
          (a, b) => ((a['position'] as num?) ?? 0)
              .compareTo((b['position'] as num?) ?? 0),
        );
      tracks = ordered.map(Track.fromJson).toList();
    }
    final count = json['track_count'];
    return Playlist(
      id: json['id'].toString(),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      isPublic: json['is_public'] == true,
      trackCount: count is num ? count.toInt() : (tracks?.length ?? 0),
      coverUrl: (tracks?.isNotEmpty ?? false) ? tracks!.first.coverUrl : '',
      tracks: tracks,
    );
  }

  Playlist copyWith({
    String? name,
    String? description,
    int? trackCount,
    String? coverUrl,
    List<Track>? tracks,
  }) =>
      Playlist(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        isPublic: isPublic,
        trackCount: trackCount ?? this.trackCount,
        coverUrl: coverUrl ?? this.coverUrl,
        tracks: tracks ?? this.tracks,
      );

  @override
  bool operator ==(Object other) =>
      other is Playlist &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.trackCount == trackCount &&
      other.coverUrl == coverUrl &&
      listEquals(other.tracks, tracks);

  @override
  int get hashCode => Object.hash(id, name, description, trackCount, coverUrl);
}
