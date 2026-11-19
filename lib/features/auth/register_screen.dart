import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_message.dart';
import 'auth_controller.dart';
import 'otp_screen.dart';
import 'validators.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_header.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayName = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_displayName, _username, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      final email = _email.text.trim();
      final password = _password.text;
      final outcome = await ref.read(authControllerProvider.notifier).register(
            email: email,
            username: _username.text.trim(),
            password: password,
            displayName: _displayName.text.trim(),
          );
      if (!mounted) return;
      switch (outcome) {
        case RegisterOutcome.signedIn:
          // Drop the auth screens; the root shows the signed-in UI.
          Navigator.of(context).popUntil((r) => r.isFirst);
        case RegisterOutcome.verificationRequired:
          // Server emailed a code: go straight to entering it.
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => OtpScreen(
                initialEmail: email,
                verifyEmail: true,
                password: password,
              ),
            ),
          );
      }
    } on ApiException catch (e) {
      if (mounted) {
        showAppMessage(context, e.message, type: MessageType.error);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Space.s24,
            0,
            Space.s24,
            Space.s24,
          ),
          child: AutofillGroup(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthHeader(
                    title: 'ساخت حساب کاربری',
                    subtitle: 'چند ثانیه تا دنیای موسیقی فاصله دارید',
                  ),
                  const SizedBox(height: Space.s32),
                  TextFormField(
                    controller: _displayName,
                    enabled: !_loading,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(
                      labelText: 'نام نمایشی (اختیاری)',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  LtrTextField(
                    controller: _username,
                    label: 'نام کاربری',
                    icon: Icons.alternate_email,
                    autofillHints: const [AutofillHints.newUsername],
                    validator: Validators.username,
                    enabled: !_loading,
                  ),
                  const SizedBox(height: Space.s16),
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
                    validator: Validators.newPassword,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    enabled: !_loading,
                  ),
                  const SizedBox(height: Space.s16),
                  PasswordField(
                    controller: _confirm,
                    label: 'تکرار رمز عبور',
                    validator: Validators.confirmPassword(() => _password.text),
                    autofillHints: const [AutofillHints.newPassword],
                    onSubmitted: (_) => _submit(),
                    enabled: !_loading,
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    'حداقل ۸ کاراکتر، شامل حرف انگلیسی و عدد',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: Space.s24),
                  LoadingButton(
                    label: 'ثبت‌نام',
                    loading: _loading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: Space.s12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('قبلاً ثبت‌نام کرده‌اید؟'),
                      TextButton(
                        onPressed:
                            _loading ? null : () => Navigator.of(context).pop(),
                        child: const Text('ورود'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
