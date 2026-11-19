import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/digits.dart';
import '../../data/models/otp_request_result.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_controller.dart';
import 'email_code_flow.dart';

/// Auto-disposed: leaving the screen resets the flow and stops the timer.
final otpControllerProvider =
    NotifierProvider.autoDispose<OtpController, EmailCodeState>(
  OtpController.new,
);

/// OTP login / email verification: send code → [verify] → [OtpOutcome].
class OtpController extends EmailCodeController {
  /// Password from the sign-up form, kept in memory only for this flow, so a
  /// verified new account can be signed in without retyping it.
  String? _password;

  @override
  Future<OtpRequestResult> requestCode(String email) =>
      ref.read(authRepositoryProvider).requestOtp(email);

  /// After sign-up: the code is already sent; remember the password.
  @override
  void startWithSentCode(
    String email, {
    String? password,
    Duration resendAfter = OtpRequestResult.defaultResendAfter,
  }) {
    _password = password;
    super.startWithSentCode(email, resendAfter: resendAfter);
  }

  /// Step 2: verify the code. Returns null if ignored (busy / no email).
  Future<OtpOutcome?> verify(String code) => submit(
        (email) => ref.read(authControllerProvider.notifier).verifyCode(
              email: email,
              code: normalizeDigits(code.trim()),
              password: _password,
            ),
      );

  @override
  void changeEmail() {
    _password = null;
    super.changeEmail();
  }
}
