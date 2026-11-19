import 'auth_tokens.dart';

/// Response of `POST /auth/otp/verify/`.
///
/// The server currently returns `{message, verified}`: it marks the email as
/// verified but gives NO tokens, although the exam's API table says "verify
/// code and get token". [tokens] is kept so OTP-only login works as soon as
/// the server sends `access` / `refresh` here.
class OtpVerifyResult {
  const OtpVerifyResult({this.tokens, this.verified = false});

  final AuthTokens? tokens;
  final bool verified;

  factory OtpVerifyResult.fromJson(Object? json) => OtpVerifyResult(
        tokens: AuthTokens.tryParse(json),
        verified: json is Map && json['verified'] == true,
      );
}
