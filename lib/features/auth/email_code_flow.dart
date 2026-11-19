import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/countdown.dart';
import '../../data/models/otp_request_result.dart';

/// State shared by the "we email you a code" flows (OTP login, email
/// verification, forgot password).
class EmailCodeState {
  const EmailCodeState({
    this.email,
    this.isSending = false,
    this.isSubmitting = false,
    this.resendSecondsLeft = 0,
  });

  /// Email the code was sent to; null until the first code is sent.
  final String? email;
  final bool isSending;

  /// Verifying the code / confirming the new password.
  final bool isSubmitting;

  /// Seconds until "resend code" is allowed again (0 = allowed).
  final int resendSecondsLeft;

  bool get codeSent => email != null;
  bool get isBusy => isSending || isSubmitting;
  bool get canResend => codeSent && resendSecondsLeft == 0 && !isBusy;

  /// "0:42" — for the resend countdown label.
  String get resendLabel {
    final m = resendSecondsLeft ~/ 60;
    final s = (resendSecondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  EmailCodeState copyWith({
    String? email,
    bool? isSending,
    bool? isSubmitting,
    int? resendSecondsLeft,
  }) =>
      EmailCodeState(
        email: email ?? this.email,
        isSending: isSending ?? this.isSending,
        isSubmitting: isSubmitting ?? this.isSubmitting,
        resendSecondsLeft: resendSecondsLeft ?? this.resendSecondsLeft,
      );
}

/// Base for the code flows: [sendCode] → user types code → subclass submits
/// via [submit]. Handles the resend countdown and busy flags.
///
/// Methods throw [ApiException]; the UI shows `e.message`.
abstract class EmailCodeController extends Notifier<EmailCodeState> {
  late final Countdown _countdown;

  /// The endpoint that emails the code.
  Future<OtpRequestResult> requestCode(String email);

  @override
  EmailCodeState build() {
    _countdown = Countdown(
      onTick: (left) => state = state.copyWith(resendSecondsLeft: left),
    );
    ref.onDispose(_countdown.dispose);
    return const EmailCodeState();
  }

  /// Step 1: email a code to [email] and start the resend countdown.
  Future<void> sendCode(String email) async {
    if (state.isBusy) return;
    final normalized = email.trim().toLowerCase();
    state = state.copyWith(isSending: true);
    try {
      final result = await requestCode(normalized);
      state = state.copyWith(email: normalized, isSending: false);
      _countdown.start(result.resendAfter);
    } catch (_) {
      state = state.copyWith(isSending: false);
      rethrow;
    }
  }

  /// Jump to step 2 when the server has *already* emailed a code
  /// (e.g. right after sign-up). Starts the countdown, sends nothing.
  void startWithSentCode(
    String email, {
    Duration resendAfter = OtpRequestResult.defaultResendAfter,
  }) {
    state = EmailCodeState(email: email.trim().toLowerCase());
    _countdown.start(resendAfter);
  }

  /// Send a new code to the same email (only when [EmailCodeState.canResend]).
  Future<void> resend() async {
    final email = state.email;
    if (email == null || !state.canResend) return;
    await sendCode(email);
  }

  /// Back to step 1 (e.g. the user typed the wrong email).
  void changeEmail() {
    _countdown.stop();
    state = const EmailCodeState();
  }

  /// Runs the step-2 action with [EmailCodeState.isSubmitting] set.
  /// Returns null if ignored (busy / no code sent yet).
  Future<T?> submit<T>(Future<T> Function(String email) action) async {
    final email = state.email;
    if (email == null || state.isBusy) return null;
    state = state.copyWith(isSubmitting: true);
    try {
      return await action(email);
    } finally {
      // The provider may already be disposed if the UI navigated away.
      if (ref.mounted) state = state.copyWith(isSubmitting: false);
    }
  }
}
