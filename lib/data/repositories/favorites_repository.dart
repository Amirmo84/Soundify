import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/paged.dart';
import '../models/track.dart';

final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => FavoritesRepository(ref.watch(dioProvider)),
);

/// The signed-in user's liked tracks. Every method throws [ApiException].
class FavoritesRepository {
  FavoritesRepository(this._dio);

  final Dio _dio;

  /// Safety cap when following pages.
  static const _maxPages = 20;

  /// `GET /favorites/` — all liked tracks (follows pages if paged).
  Future<List<Track>> list() async {
    final tracks = <Track>[];
    for (var page = 1; page <= _maxPages; page++) {
      final data = await _get('/favorites/', {'page': page, 'page_size': 50});
      tracks.addAll(parseFavorites(data));
      final hasNext = data is Map && data['next'] != null;
      if (!hasNext) break;
    }
    return tracks;
  }

  /// `POST /favorites/` — like. Already liked (409) counts as success.
  Future<void> add(String trackId) async {
    try {
      await _dio.post<dynamic>('/favorites/', data: {'track_id': trackId});
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) return;
      throw ApiException.fromDio(e);
    }
  }

  /// `DELETE /favorites/:trackId/` — unlike. Already gone (404) counts as
  /// success.
  Future<void> remove(String trackId) async {
    try {
      await _dio.delete<dynamic>('/favorites/$trackId/');
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return;
      throw ApiException.fromDio(e);
    }
  }

  Future<dynamic> _get(String path, Map<String, dynamic> params) async {
    try {
      final res = await _dio.get<dynamic>(path, queryParameters: params);
      return res.data;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Confirmed response: `{count, next, previous, results: [track, …]}`,
  /// where each item is a plain track (without `is_favorite` — they're all
  /// liked).
  @visibleForTesting
  static List<Track> parseFavorites(Object? data) {
    if (data is! Map) return const [];
    return Paged.fromJson(
      Map<String, dynamic>.from(data),
      (json) => Track.fromJson(json).copyWith(isFavorite: true),
    ).items;
  }
}
