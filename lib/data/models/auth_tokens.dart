/// Access + refresh token pair.
class AuthTokens {
  const AuthTokens({required this.accessToken, this.refreshToken});

  final String accessToken;
  final String? refreshToken;

  AuthTokens copyWith({String? accessToken, String? refreshToken}) =>
      AuthTokens(
        accessToken: accessToken ?? this.accessToken,
        refreshToken: refreshToken ?? this.refreshToken,
      );

  // The course API docs don't specify the token field names, so accept the
  // common shapes: top-level or nested under `tokens` / `data`, in snake_case,
  // camelCase or short form.
  static const _accessKeys = ['access', 'access_token', 'accessToken', 'token'];
  static const _refreshKeys = ['refresh', 'refresh_token', 'refreshToken'];

  /// Parses a login / OTP-verify / refresh response, or returns null when no
  /// access token can be found.
  static AuthTokens? tryParse(Object? json) {
    if (json is! Map) return null;
    for (final candidate in [json, json['tokens'], json['data']]) {
      if (candidate is! Map) continue;
      final access = _firstString(candidate, _accessKeys);
      if (access != null) {
        return AuthTokens(
          accessToken: access,
          refreshToken: _firstString(candidate, _refreshKeys),
        );
      }
    }
    return null;
  }

  static String? _firstString(Map map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v is String && v.isNotEmpty) return v;
    }
    return null;
  }
}
