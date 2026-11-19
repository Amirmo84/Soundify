import 'auth_tokens.dart';
import 'user.dart';

/// Response of `POST /auth/login/`:
/// `{access, refresh, user: {id, username, email, display_name, avatar_url}}`.
class LoginResult {
  const LoginResult({required this.tokens, this.user});

  final AuthTokens tokens;
  final User? user;

  /// Null if the response has no access token.
  static LoginResult? tryParse(Object? json) {
    final tokens = AuthTokens.tryParse(json);
    if (tokens == null) return null;
    final user = (json as Map)['user'];
    return LoginResult(
      tokens: tokens,
      user: user is Map<String, dynamic> ? User.fromJson(user) : null,
    );
  }
}
