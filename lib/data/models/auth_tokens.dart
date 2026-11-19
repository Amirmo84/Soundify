/// Access + refresh token pair (`{"access": ..., "refresh": ...}`).
class AuthTokens {
  const AuthTokens({required this.accessToken, this.refreshToken});

  final String accessToken;
  final String? refreshToken;

  AuthTokens copyWith({String? refreshToken}) => AuthTokens(
        accessToken: accessToken,
        refreshToken: refreshToken ?? this.refreshToken,
      );

  /// Reads `access` / `refresh` from a login or refresh response; null if
  /// there's no access token.
  static AuthTokens? tryParse(Object? json) {
    if (json is! Map) return null;
    final access = json['access'];
    if (access is! String || access.isEmpty) return null;
    final refresh = json['refresh'];
    return AuthTokens(
      accessToken: access,
      refreshToken: refresh is String && refresh.isNotEmpty ? refresh : null,
    );
  }
}
