/// One page of a list endpoint: `{count, next, previous, results}`.
class Paged<T> {
  const Paged({
    required this.items,
    required this.totalCount,
    required this.hasMore,
  });

  final List<T> items;

  /// Total across all pages (`count`).
  final int totalCount;

  /// A following page exists (`next` isn't null). Pages are requested by
  /// number — the server's `next` URL drops the trailing slash.
  final bool hasMore;

  factory Paged.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    final results = json['results'] as List? ?? const [];
    return Paged(
      items: [
        for (final r in results)
          if (r is Map<String, dynamic>) itemFromJson(r),
      ],
      totalCount: (json['count'] as num?)?.toInt() ?? results.length,
      hasMore: json['next'] != null,
    );
  }
}
