import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import 'auth_controller.dart';
import 'otp_controller.dart';
import 'validators.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_header.dart';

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

  /// Runs [action]; shows its [ApiException] as a SnackBar.
  Future<bool> _run(Future<void> Function() action) async {
    FocusScope.of(context).unfocus();
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      if (mounted) showErrorSnackBar(context, e.message);
      return false;
    }
  }

  Future<void> _sendCode() async {
    if (!_emailFormKey.currentState!.validate()) return;
    await _run(() => _otp.sendCode(_email.text));
  }

  Future<void> _resend() async {
    _code.clear();
    final ok = await _run(_otp.resend);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('کد جدید ارسال شد.')),
      );
    }
  }

  Future<void> _verify() async {
    if (!_codeFormKey.currentState!.validate()) return;
    final email = ref.read(otpControllerProvider).email;
    OtpOutcome? outcome;
    final ok = await _run(() async => outcome = await _otp.verify(_code.text));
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
                  ? _CodeStep(
                      key: const ValueKey('code'),
                      formKey: _codeFormKey,
                      controller: _code,
                      state: state,
                      onVerify: _verify,
                      onResend: _resend,
                      onChangeEmail: widget.verifyEmail ? null : _changeEmail,
                      title: widget.verifyEmail
                          ? 'تأیید ایمیل'
                          : 'کد تأیید را وارد کنید',
                      subtitle: widget.verifyEmail
                          ? 'برای فعال شدن حساب، کدی که به ایمیل زیر ارسال شد را وارد کنید'
                          : 'کد ورود به ایمیل زیر ارسال شد',
                    )
                  : _EmailStep(
                      key: const ValueKey('email'),
                      formKey: _emailFormKey,
                      controller: _email,
                      loading: state.isSending,
                      onSend: _sendCode,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmailStep extends StatelessWidget {
  const _EmailStep({
    super.key,
    required this.formKey,
    required this.controller,
    required this.loading,
    required this.onSend,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final bool loading;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthHeader(
            title: 'ورود با کد یک‌بار مصرف',
            subtitle: 'ایمیل خود را وارد کنید تا کد ورود برایتان ارسال شود',
          ),
          const SizedBox(height: Space.s32),
          LtrTextField(
            controller: controller,
            label: 'ایمیل',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.done,
            validator: Validators.email,
            enabled: !loading,
          ),
          const SizedBox(height: Space.s24),
          LoadingButton(label: 'ارسال کد', loading: loading, onPressed: onSend),
        ],
      ),
    );
  }
}

class _CodeStep extends StatelessWidget {
  const _CodeStep({
    super.key,
    required this.formKey,
    required this.controller,
    required this.state,
    required this.onVerify,
    required this.onResend,
    required this.onChangeEmail,
    required this.title,
    required this.subtitle,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final OtpState state;
  final VoidCallback onVerify;
  final VoidCallback onResend;

  /// Null hides the "edit email" link.
  final VoidCallback? onChangeEmail;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(title: title, subtitle: subtitle),
          const SizedBox(height: Space.s8),
          // Email + "edit" link.
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  state.email ?? '',
                  textDirection: TextDirection.ltr,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (onChangeEmail != null)
                TextButton.icon(
                  onPressed: state.isBusy ? null : onChangeEmail,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('ویرایش'),
                ),
            ],
          ),
          const SizedBox(height: Space.s24),
          TextFormField(
            controller: controller,
            enabled: !state.isVerifying,
            autofocus: true,
            validator: Validators.otpCode,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onVerify(),
            autofillHints: const [AutofillHints.oneTimeCode],
            // ASCII, Persian and Arabic-Indic digits only.
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9۰-۹٠-٩]')),
              LengthLimitingTextInputFormatter(8),
            ],
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(
              letterSpacing: 10,
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(hintText: '------'),
          ),
          const SizedBox(height: Space.s24),
          LoadingButton(
            label: 'تأیید و ورود',
            loading: state.isVerifying,
            onPressed: onVerify,
          ),
          const SizedBox(height: Space.s16),
          // Resend: countdown while waiting, then a button.
          Center(
            child: state.resendSecondsLeft > 0
                ? Text(
                    'ارسال مجدد کد تا ${state.resendLabel}',
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                : TextButton.icon(
                    onPressed: state.canResend ? onResend : null,
                    icon: state.isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                    label: const Text('ارسال مجدد کد'),
                  ),
          ),
        ],
      ),
    );
  }
}
