import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/paged.dart';
import '../models/track.dart';

final tracksRepositoryProvider = Provider<TracksRepository>(
  (ref) => TracksRepository(ref.watch(dioProvider)),
);

/// Catalog endpoints. Every method throws [ApiException]; a request
/// cancelled through its [CancelToken] throws one with code `cancelled`.
class TracksRepository {
  TracksRepository(this._dio);

  final Dio _dio;

  /// Items per page. The server caps `page_size` at 50.
  static const pageSize = 30;

  /// `GET /tracks/featured/` — the editors' picks (a single short page).
  Future<List<Track>> featured() async {
    final page = await _getPage('/tracks/featured/');
    return page.items;
  }

  /// `GET /tracks/` — all tracks, optionally searched by title/artist
  /// ([query] → `q`) or limited to one [artist]. [page] starts at 1.
  Future<Paged<Track>> list({
    int page = 1,
    String? query,
    String? artist,
    CancelToken? cancelToken,
  }) {
    final q = query?.trim();
    return _getPage(
      '/tracks/',
      params: {
        'page': page,
        'page_size': pageSize,
        if (q != null && q.isNotEmpty) 'q': q,
        if (artist != null && artist.isNotEmpty) 'artist': artist,
      },
      cancelToken: cancelToken,
    );
  }

  Future<Paged<Track>> _getPage(
    String path, {
    Map<String, dynamic>? params,
    CancelToken? cancelToken,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: params,
        cancelToken: cancelToken,
      );
      return Paged.fromJson(res.data ?? const {}, Track.fromJson);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
