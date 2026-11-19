/// Response of `POST /auth/register/`: `{message, user_id, verification_required}`.
///
/// No tokens: when [verificationRequired] is true the server has emailed a
/// code, and logins are refused (403) until it's verified.
class RegisterResult {
  const RegisterResult({this.verificationRequired = false});

  final bool verificationRequired;

  factory RegisterResult.fromJson(Object? json) => RegisterResult(
        verificationRequired:
            json is Map && json['verification_required'] == true,
      );
}
