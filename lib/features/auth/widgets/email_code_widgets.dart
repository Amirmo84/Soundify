import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../email_code_flow.dart';
import '../validators.dart';
import 'auth_fields.dart';
import 'auth_header.dart';

/// Step 1 of a code flow: header + email field + send button.
class EmailRequestStep extends StatelessWidget {
  const EmailRequestStep({
    super.key,
    required this.formKey,
    required this.controller,
    required this.loading,
    required this.onSend,
    required this.title,
    required this.subtitle,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final bool loading;
  final VoidCallback onSend;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(title: title, subtitle: subtitle),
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

/// The email the code went to, with an optional "edit" link.
class SentToEmail extends StatelessWidget {
  const SentToEmail({super.key, required this.state, this.onChangeEmail});

  final EmailCodeState state;

  /// Null hides the "edit" link.
  final VoidCallback? onChangeEmail;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            state.email ?? '',
            textDirection: TextDirection.ltr,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (onChangeEmail != null)
          TextButton.icon(
            onPressed: state.isBusy ? null : onChangeEmail,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('ویرایش'),
          ),
      ],
    );
  }
}

/// Large centered digits-only field for the emailed code
/// (ASCII, Persian and Arabic-Indic digits).
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    required this.enabled,
    this.onSubmitted,
    this.textInputAction = TextInputAction.done,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      validator: Validators.otpCode,
      keyboardType: TextInputType.number,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[0-9۰-۹٠-٩]')),
        LengthLimitingTextInputFormatter(8),
      ],
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            letterSpacing: 10,
            fontWeight: FontWeight.w700,
          ),
      decoration: const InputDecoration(hintText: '------'),
    );
  }
}

/// "Resend code in 0:42" while counting down, then a resend button.
class ResendCodeButton extends StatelessWidget {
  const ResendCodeButton({
    super.key,
    required this.state,
    required this.onResend,
  });

  final EmailCodeState state;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    if (state.resendSecondsLeft > 0) {
      return Text(
        'ارسال مجدد کد تا ${state.resendLabel}',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
      );
    }
    return TextButton.icon(
      onPressed: state.canResend ? onResend : null,
      icon: state.isSending
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh),
      label: const Text('ارسال مجدد کد'),
    );
  }
}
