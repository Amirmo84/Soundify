import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/device_security_widgets.dart';
import 'auth_controller.dart';
import 'forgot_password_screen.dart';
import 'otp_screen.dart';
import 'register_screen.dart';
import 'validators.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_header.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await ref.read(authControllerProvider.notifier).login(
            email: _email.text.trim(),
            password: _password.text,
          );
      // On success the auth state flips and the app shows the signed-in UI.
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isAccountNotVerified) {
        _offerVerification();
      } else {
        showErrorSnackBar(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Account exists but its email isn't verified: offer to send a code.
  void _offerVerification() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: const Text('ایمیل این حساب هنوز تأیید نشده است.'),
          action: SnackBarAction(
            label: 'ارسال کد تأیید',
            onPressed: _openOtp,
          ),
        ),
      );
  }

  Future<void> _openOtp() => _openSideFlow(
        (email) => OtpScreen(initialEmail: email),
        // The code only verified the email (no tokens).
        doneMessage: 'ایمیل شما تأیید شد. اکنون با رمز عبور وارد شوید.',
      );

  Future<void> _openForgotPassword() => _openSideFlow(
        (email) => ForgotPasswordScreen(initialEmail: email),
        doneMessage: 'رمز عبور تغییر کرد. با رمز عبور جدید وارد شوید.',
      );

  /// Opens OTP / forgot-password with the typed email. If the flow pops back
  /// with an email (done, but not signed in), prefill it and show
  /// [doneMessage] so the user can log in with their password.
  Future<void> _openSideFlow(
    Widget Function(String email) screen, {
    required String doneMessage,
  }) async {
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => screen(_email.text.trim())),
    );
    if (email == null || !mounted) return;
    _email.text = email;
    _password.clear();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(doneMessage)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.s24),
            child: AutofillGroup(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const DeviceSecurityBanner(),
                    const AuthHeader(
                      title: 'خوش آمدید',
                      subtitle: 'برای شنیدن موسیقی وارد حساب خود شوید',
                    ),
                    const SizedBox(height: Space.s32),
                    LtrTextField(
                      controller: _email,
                      label: 'ایمیل',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: Validators.email,
                      enabled: !_loading,
                    ),
                    const SizedBox(height: Space.s16),
                    PasswordField(
                      controller: _password,
                      validator: Validators.requiredPassword,
                      onSubmitted: (_) => _submit(),
                      enabled: !_loading,
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _loading ? null : _openForgotPassword,
                        child: const Text('فراموشی رمز عبور؟'),
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    LoadingButton(
                      label: 'ورود',
                      loading: _loading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: Space.s12),
                    OutlinedButton.icon(
                      onPressed: _loading ? null : _openOtp,
                      icon: const Icon(Icons.pin_outlined),
                      label: const Text('ورود با کد یک‌بار مصرف'),
                    ),
                    const SizedBox(height: Space.s16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('حساب کاربری ندارید؟'),
                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const RegisterScreen(),
                                    ),
                                  ),
                          child: const Text('ثبت‌نام'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
