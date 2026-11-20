import 'package:flutter/foundation.dart';

/// A song from the catalog:
/// `{id, title, artist, album, cover_url, duration, stream_url, is_favorite}`.
@immutable
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.coverUrl,
    required this.duration,
    required this.streamUrl,
    this.isFavorite = false,
  });

  final String id;
  final String title;
  final String artist;
  final String album;

  /// May be empty — the UI then shows a placeholder cover.
  final String coverUrl;
  final Duration duration;

  /// Supports HTTP Range requests (206), used by the player.
  final String streamUrl;

  /// For the signed-in user (the request carries the token).
  final bool isFavorite;

  factory Track.fromJson(Map<String, dynamic> json) => Track(
        id: json['id'].toString(),
        title: json['title']?.toString() ?? '',
        artist: json['artist']?.toString() ?? '',
        album: json['album']?.toString() ?? '',
        coverUrl: json['cover_url']?.toString() ?? '',
        duration: Duration(seconds: (json['duration'] as num?)?.toInt() ?? 0),
        streamUrl: json['stream_url']?.toString() ?? '',
        isFavorite: json['is_favorite'] == true,
      );

  /// For liking / unliking (Step 7).
  Track copyWith({bool? isFavorite}) => Track(
        id: id,
        title: title,
        artist: artist,
        album: album,
        coverUrl: coverUrl,
        duration: duration,
        streamUrl: streamUrl,
        isFavorite: isFavorite ?? this.isFavorite,
      );

  /// Same track ⇔ same id (favorite state may differ between copies).
  @override
  bool operator ==(Object other) => other is Track && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Track($id, $title — $artist)';
}
