import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/digits.dart';
import '../../data/models/otp_request_result.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_controller.dart';
import 'email_code_flow.dart';

/// Auto-disposed: leaving the screen resets the flow and stops the timer.
final passwordResetControllerProvider =
    NotifierProvider.autoDispose<PasswordResetController, EmailCodeState>(
  PasswordResetController.new,
);

/// Forgot password, two steps:
/// 1. [sendCode] → `/auth/password/reset/request/` emails a code;
/// 2. [confirm] code + new password → `/auth/password/reset/confirm/`,
///    then signs in with the new password.
class PasswordResetController extends EmailCodeController {
  @override
  Future<OtpRequestResult> requestCode(String email) =>
      ref.read(authRepositoryProvider).requestPasswordReset(email);

  /// Returns true if signed in, false if the password was changed but the
  /// user must log in themselves; null if ignored (busy / no email).
  Future<bool?> confirm({required String code, required String newPassword}) =>
      submit(
        (email) => ref.read(authControllerProvider.notifier).resetPassword(
              email: email,
              code: normalizeDigits(code.trim()),
              newPassword: newPassword,
            ),
      );
}
