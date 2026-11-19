import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import 'password_reset_controller.dart';
import 'validators.dart';
import '../../shared/widgets/app_message.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_header.dart';
import 'widgets/email_code_widgets.dart';

/// Forgot password, two steps:
/// 1. email → reset code is emailed;
/// 2. code + new password (+ repeat) → password changed and signed in.
///
/// If signing in afterwards fails, pops with the email (a `String` result)
/// so the login screen can prefill it.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  /// Prefilled from the login form, if the user already typed an email.
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  PasswordResetController get _reset =>
      ref.read(passwordResetControllerProvider.notifier);

  Future<void> _sendCode() async {
    if (!_emailFormKey.currentState!.validate()) return;
    await runWithErrorSnackBar(context, () => _reset.sendCode(_email.text));
  }

  Future<void> _resend() async {
    _code.clear();
    final ok = await runWithErrorSnackBar(context, _reset.resend);
    if (ok && mounted) {
      showAppMessage(context, 'کد جدید ارسال شد.', type: MessageType.success);
    }
  }

  Future<void> _submit() async {
    if (!_resetFormKey.currentState!.validate()) return;
    final email = ref.read(passwordResetControllerProvider).email;
    bool? signedIn;
    final ok = await runWithErrorSnackBar(
      context,
      () async => signedIn = await _reset.confirm(
        code: _code.text,
        newPassword: _password.text,
      ),
    );
    if (!ok || !mounted || signedIn == null) return;
    if (signedIn!) {
      // Drop the auth screens; the root shows the signed-in UI.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      // Password changed; log in manually (email filled in).
      Navigator.of(context).pop(email);
    }
  }

  void _changeEmail() {
    _code.clear();
    _reset.changeEmail();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(passwordResetControllerProvider);

    return PopScope(
      // Back from step 2 returns to step 1 instead of leaving the screen.
      canPop: !state.codeSent,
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
              child: state.codeSent
                  ? Form(
                      key: _resetFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AuthHeader(
                            title: 'تعیین رمز عبور جدید',
                            subtitle:
                                'کد بازیابی به ایمیل زیر ارسال شد. کد و رمز عبور جدید را وارد کنید',
                          ),
                          const SizedBox(height: Space.s8),
                          SentToEmail(
                            state: state,
                            onChangeEmail: _changeEmail,
                          ),
                          const SizedBox(height: Space.s24),
                          CodeField(
                            controller: _code,
                            enabled: !state.isSubmitting,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: Space.s16),
                          PasswordField(
                            controller: _password,
                            label: 'رمز عبور جدید',
                            validator: Validators.newPassword,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newPassword],
                            enabled: !state.isSubmitting,
                          ),
                          const SizedBox(height: Space.s16),
                          PasswordField(
                            controller: _confirm,
                            label: 'تکرار رمز عبور جدید',
                            validator: Validators.confirmPassword(
                              () => _password.text,
                            ),
                            autofillHints: const [AutofillHints.newPassword],
                            onSubmitted: (_) => _submit(),
                            enabled: !state.isSubmitting,
                          ),
                          const SizedBox(height: Space.s8),
                          Text(
                            'حداقل ۸ کاراکتر، شامل حرف انگلیسی و عدد',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                          ),
                          const SizedBox(height: Space.s24),
                          LoadingButton(
                            label: 'تغییر رمز عبور',
                            loading: state.isSubmitting,
                            onPressed: _submit,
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
                      title: 'فراموشی رمز عبور',
                      subtitle:
                          'ایمیل حساب خود را وارد کنید تا کد بازیابی برایتان ارسال شود',
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
