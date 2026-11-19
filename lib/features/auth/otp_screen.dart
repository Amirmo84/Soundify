import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import 'auth_controller.dart';
import 'otp_controller.dart';
import '../../shared/widgets/app_message.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_header.dart';
import 'widgets/email_code_widgets.dart';

/// Login with an emailed one-time code, in two steps:
/// 1. enter email → send code   2. enter code → verify (resend countdown).
///
/// With [verifyEmail] it opens directly on step 2: used right after sign-up,
/// when the server has already emailed a verification code to [initialEmail].
///
/// This server's verify endpoint returns no tokens. If the password isn't
/// known, the screen pops with the verified email (a `String` result) so the
/// login screen can prefill it and ask for the password.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({
    super.key,
    this.initialEmail,
    this.verifyEmail = false,
    this.password,
  }) : assert(!verifyEmail || initialEmail != null);

  /// Prefilled from the login form, if the user already typed an email.
  final String? initialEmail;

  /// Code already sent (sign-up verification) — skip the email step.
  final bool verifyEmail;

  /// Sign-up password, used to sign in automatically once verified.
  final String? password;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _codeFormKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.verifyEmail) {
      // Providers can't be modified during build; do it right after.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _otp.startWithSentCode(
            widget.initialEmail!,
            password: widget.password,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  OtpController get _otp => ref.read(otpControllerProvider.notifier);

  Future<void> _sendCode() async {
    if (!_emailFormKey.currentState!.validate()) return;
    await runWithErrorSnackBar(context, () => _otp.sendCode(_email.text));
  }

  Future<void> _resend() async {
    _code.clear();
    final ok = await runWithErrorSnackBar(context, _otp.resend);
    if (ok && mounted) {
      showAppMessage(context, 'کد جدید ارسال شد.', type: MessageType.success);
    }
  }

  Future<void> _verify() async {
    if (!_codeFormKey.currentState!.validate()) return;
    final email = ref.read(otpControllerProvider).email;
    OtpOutcome? outcome;
    final ok = await runWithErrorSnackBar(
      context,
      () async => outcome = await _otp.verify(_code.text),
    );
    if (!ok || !mounted) return;
    switch (outcome) {
      case OtpOutcome.signedIn:
        // Drop the auth screens; the root shows the signed-in UI.
        Navigator.of(context).popUntil((r) => r.isFirst);
      case OtpOutcome.verifiedNeedsPassword:
        // Back to login with the email filled in.
        Navigator.of(context).pop(email);
      case null:
        break;
    }
  }

  void _changeEmail() {
    _code.clear();
    _otp.changeEmail();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(otpControllerProvider);

    return PopScope(
      // Back from step 2 returns to step 1 instead of leaving the screen
      // (except in verify mode, which has no email step).
      canPop: widget.verifyEmail || !state.codeSent,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !state.isBusy) _changeEmail();
      },
      child: Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Space.s24,
              0,
              Space.s24,
              Space.s24,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: (state.codeSent || widget.verifyEmail)
                  ? Form(
                      key: _codeFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AuthHeader(
                            title: widget.verifyEmail
                                ? 'تأیید ایمیل'
                                : 'کد تأیید را وارد کنید',
                            subtitle: widget.verifyEmail
                                ? 'برای فعال شدن حساب، کدی که به ایمیل زیر ارسال شد را وارد کنید'
                                : 'کد ورود به ایمیل زیر ارسال شد',
                          ),
                          const SizedBox(height: Space.s8),
                          SentToEmail(
                            state: state,
                            onChangeEmail:
                                widget.verifyEmail ? null : _changeEmail,
                          ),
                          const SizedBox(height: Space.s24),
                          CodeField(
                            controller: _code,
                            enabled: !state.isSubmitting,
                            onSubmitted: (_) => _verify(),
                          ),
                          const SizedBox(height: Space.s24),
                          LoadingButton(
                            label: 'تأیید و ورود',
                            loading: state.isSubmitting,
                            onPressed: _verify,
                          ),
                          const SizedBox(height: Space.s16),
                          Center(
                            child: ResendCodeButton(
                              state: state,
                              onResend: _resend,
                            ),
                          ),
                        ],
                      ),
                    )
                  : EmailRequestStep(
                      formKey: _emailFormKey,
                      controller: _email,
                      loading: state.isSending,
                      onSend: _sendCode,
                      title: 'ورود با کد یک‌بار مصرف',
                      subtitle:
                          'ایمیل خود را وارد کنید تا کد ورود برایتان ارسال شود',
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
