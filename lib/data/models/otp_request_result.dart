/// Response of a "send me a code" request (OTP login or password reset).
class OtpRequestResult {
  const OtpRequestResult({required this.resendAfter, this.message});

  /// Fallback when the server doesn't say how long to wait before resending.
  static const defaultResendAfter = Duration(seconds: 60);

  final Duration resendAfter;
  final String? message;

  /// The docs don't specify this response, so look for the usual
  /// "wait N seconds" fields and fall back to [defaultResendAfter].
  factory OtpRequestResult.fromJson(Object? json) {
    if (json is! Map) {
      return const OtpRequestResult(resendAfter: defaultResendAfter);
    }
    const keys = ['resend_after', 'retry_after', 'resend_in', 'cooldown'];
    Duration? wait;
    for (final k in keys) {
      final v = json[k];
      final secs = v is num ? v.toInt() : int.tryParse('$v');
      if (secs != null && secs > 0) {
        wait = Duration(seconds: secs);
        break;
      }
    }
    return OtpRequestResult(
      resendAfter: wait ?? defaultResendAfter,
      message: json['message']?.toString() ?? json['detail']?.toString(),
    );
  }
}
