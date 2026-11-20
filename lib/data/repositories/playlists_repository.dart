import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/paged.dart';
import '../models/playlist.dart';

final playlistsRepositoryProvider = Provider<PlaylistsRepository>(
  (ref) => PlaylistsRepository(ref.watch(dioProvider)),
);

/// The signed-in user's playlists (full CRUD). Every method throws
/// [ApiException].
class PlaylistsRepository {
  PlaylistsRepository(this._dio);

  final Dio _dio;

  static const _maxPages = 20;

  /// `GET /playlists/` — all of the user's playlists (`PaginatedPlaylists`;
  /// follows pages).
  Future<List<Playlist>> list() async {
    final playlists = <Playlist>[];
    for (var page = 1; page <= _maxPages; page++) {
      final data = await _call(
        () => _dio.get<dynamic>(
          '/playlists/',
          queryParameters: {'page': page, 'page_size': 50},
        ),
      );
      if (data is! Map<String, dynamic>) break;
      final result = Paged.fromJson(data, Playlist.fromJson);
      playlists.addAll(result.items);
      if (!result.hasMore) break;
    }
    return playlists;
  }

  /// `GET /playlists/:id/` — one playlist with its tracks (`PlaylistDetail`).
  Future<Playlist> get(String id) async {
    final data = await _call(() => _dio.get<dynamic>('/playlists/$id/'));
    return _playlist(data);
  }

  /// `POST /playlists/` — `{name, description}`.
  Future<Playlist> create({
    required String name,
    String description = '',
  }) async {
    final data = await _call(
      () => _dio.post<dynamic>(
        '/playlists/',
        data: {'name': name, 'description': description, 'is_public': false},
      ),
    );
    return _playlist(data);
  }

  /// `PATCH /playlists/:id/` — rename / change the description.
  Future<Playlist> update(
    String id, {
    required String name,
    required String description,
  }) async {
    final data = await _call(
      () => _dio.patch<dynamic>(
        '/playlists/$id/',
        data: {'name': name, 'description': description},
      ),
    );
    return _playlist(data);
  }

  /// `DELETE /playlists/:id/`. Already gone (404) counts as success.
  Future<void> delete(String id) => _call(
        () => _dio.delete<dynamic>('/playlists/$id/'),
        okStatus: 404,
      );

  /// `POST /playlists/:id/tracks/` — `{track_id}`. Returns false if the
  /// track was already in the playlist (409).
  Future<bool> addTrack(String playlistId, String trackId) async {
    try {
      await _dio.post<dynamic>(
        '/playlists/$playlistId/tracks/',
        data: {'track_id': trackId},
      );
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) return false;
      throw ApiException.fromDio(e);
    }
  }

  /// `DELETE /playlists/:id/tracks/:trackId/`. Already gone (404) is fine.
  Future<void> removeTrack(String playlistId, String trackId) => _call(
        () => _dio.delete<dynamic>('/playlists/$playlistId/tracks/$trackId/'),
        okStatus: 404,
      );

  static Playlist _playlist(Object? json) {
    if (json is! Map<String, dynamic> || json['id'] == null) {
      throw const ApiException(
        code: 'bad_response',
        message: 'پاسخ سرور قابل پردازش نبود.',
      );
    }
    return Playlist.fromJson(json);
  }

  /// Runs a request; [okStatus] (e.g. 404 on delete) isn't an error.
  Future<dynamic> _call(
    Future<Response<dynamic>> Function() request, {
    int? okStatus,
  }) async {
    try {
      return (await request()).data;
    } on DioException catch (e) {
      if (okStatus != null && e.response?.statusCode == okStatus) return null;
      throw ApiException.fromDio(e);
    }
  }
}
