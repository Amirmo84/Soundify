import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/countdown.dart';
import '../../core/utils/digits.dart';
import '../../data/models/otp_request_result.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_controller.dart';

/// State of the "login with emailed code" flow.
class OtpState {
  const OtpState({
    this.email,
    this.isSending = false,
    this.isVerifying = false,
    this.resendSecondsLeft = 0,
  });

  /// Email the code was sent to; null until the first code is sent.
  final String? email;
  final bool isSending;
  final bool isVerifying;

  /// Seconds until "resend code" is allowed again (0 = allowed).
  final int resendSecondsLeft;

  bool get codeSent => email != null;
  bool get isBusy => isSending || isVerifying;
  bool get canResend => codeSent && resendSecondsLeft == 0 && !isBusy;

  /// "0:42" — for the resend countdown label.
  String get resendLabel {
    final m = resendSecondsLeft ~/ 60;
    final s = (resendSecondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  OtpState copyWith({
    String? email,
    bool? isSending,
    bool? isVerifying,
    int? resendSecondsLeft,
  }) =>
      OtpState(
        email: email ?? this.email,
        isSending: isSending ?? this.isSending,
        isVerifying: isVerifying ?? this.isVerifying,
        resendSecondsLeft: resendSecondsLeft ?? this.resendSecondsLeft,
      );
}

/// Auto-disposed: leaving the OTP screen resets the flow and stops the timer.
final otpControllerProvider =
    NotifierProvider.autoDispose<OtpController, OtpState>(OtpController.new);

/// Flow: [sendCode] → user types code → [verify] → [OtpOutcome].
/// [resend] is allowed once the countdown reaches 0.
///
/// Methods throw [ApiException]; the UI shows `e.message`.
class OtpController extends Notifier<OtpState> {
  late final Countdown _countdown;

  /// Password from the sign-up form, kept in memory only for this flow, so a
  /// verified new account can be signed in without retyping it.
  String? _password;

  @override
  OtpState build() {
    _countdown = Countdown(
      onTick: (left) => state = state.copyWith(resendSecondsLeft: left),
    );
    ref.onDispose(_countdown.dispose);
    return const OtpState();
  }

  /// Step 1: email a code to [email] and start the resend countdown.
  Future<void> sendCode(String email) async {
    if (state.isBusy) return;
    final normalized = email.trim().toLowerCase();
    state = state.copyWith(isSending: true);
    try {
      final result =
          await ref.read(authRepositoryProvider).requestOtp(normalized);
      state = state.copyWith(email: normalized, isSending: false);
      _countdown.start(result.resendAfter);
    } catch (_) {
      state = state.copyWith(isSending: false);
      rethrow;
    }
  }

  /// Jump straight to step 2 when the server has *already* emailed a code
  /// (right after sign-up). Starts the resend countdown, sends nothing.
  void startWithSentCode(
    String email, {
    String? password,
    Duration resendAfter = OtpRequestResult.defaultResendAfter,
  }) {
    _password = password;
    state = OtpState(email: email.trim().toLowerCase());
    _countdown.start(resendAfter);
  }

  /// Send a new code to the same email (only when [OtpState.canResend]).
  Future<void> resend() async {
    final email = state.email;
    if (email == null || !state.canResend) return;
    await sendCode(email);
  }

  /// Step 2: verify the code. Returns null if ignored (busy / no email).
  Future<OtpOutcome?> verify(String code) async {
    final email = state.email;
    if (email == null || state.isBusy) return null;
    state = state.copyWith(isVerifying: true);
    try {
      return await ref.read(authControllerProvider.notifier).verifyCode(
            email: email,
            code: normalizeDigits(code.trim()),
            password: _password,
          );
    } finally {
      // The provider may already be disposed if the UI navigated away.
      if (ref.mounted) state = state.copyWith(isVerifying: false);
    }
  }

  /// Back to step 1 (e.g. the user typed the wrong email).
  void changeEmail() {
    _countdown.stop();
    _password = null;
    state = const OtpState();
  }
}
