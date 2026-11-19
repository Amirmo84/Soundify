import 'auth_tokens.dart';

/// Response of `POST /auth/register/`.
///
/// Observed shape: `{message, user_id, verification_required}` — no tokens.
/// When [verificationRequired] is true the server has emailed a code; the
/// account can't log in until that code is verified (`/auth/otp/verify/`).
class RegisterResult {
  const RegisterResult({
    this.tokens,
    this.verificationRequired = false,
    this.message,
  });

  /// Present only if a server version signs the user in right away.
  final AuthTokens? tokens;
  final bool verificationRequired;
  final String? message;

  factory RegisterResult.fromJson(Object? json) {
    if (json is! Map) return const RegisterResult();
    return RegisterResult(
      tokens: AuthTokens.tryParse(json),
      verificationRequired: json['verification_required'] == true,
      message: json['message']?.toString(),
    );
  }
}
