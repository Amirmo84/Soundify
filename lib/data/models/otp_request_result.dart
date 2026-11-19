/// Response of `POST /auth/otp/request/`: `{message, expires_in, resend_after}`
/// (seconds).
class OtpRequestResult {
  const OtpRequestResult({required this.resendAfter});

  /// Used if the server omits `resend_after`.
  static const defaultResendAfter = Duration(seconds: 60);

  final Duration resendAfter;

  factory OtpRequestResult.fromJson(Object? json) {
    final secs = json is Map ? json['resend_after'] : null;
    return OtpRequestResult(
      resendAfter: secs is int && secs > 0
          ? Duration(seconds: secs)
          : defaultResendAfter,
    );
  }
}
