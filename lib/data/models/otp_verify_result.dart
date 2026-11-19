import 'auth_tokens.dart';

/// Response of `POST /auth/otp/verify/`.
///
/// Observed shape: `{message, verified}` — it marks the email as verified but
/// returns NO tokens (despite the docs saying "verify code and get token").
/// [tokens] is still parsed in case the server sends them in some cases.
class OtpVerifyResult {
  const OtpVerifyResult({this.tokens, this.verified = false, this.message});

  final AuthTokens? tokens;
  final bool verified;
  final String? message;

  factory OtpVerifyResult.fromJson(Object? json) {
    if (json is! Map) return const OtpVerifyResult();
    return OtpVerifyResult(
      tokens: AuthTokens.tryParse(json),
      verified: json['verified'] == true,
      message: json['message']?.toString(),
    );
  }
}
