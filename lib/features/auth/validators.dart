import '../../core/utils/digits.dart';

/// Form validators for the auth screens. Return a Persian error, or null if
/// the value is valid (the `FormFieldValidator` contract).
abstract final class Validators {
  static final _email = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)*\.[A-Za-z]{2,}$');
  static final _username = RegExp(r'^[A-Za-z0-9_.]{3,30}$');

  static const minPasswordLength = 8;

  static String? email(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'ایمیل را وارد کنید.';
    if (!_email.hasMatch(value)) return 'ایمیل معتبر نیست.';
    return null;
  }

  static String? username(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'نام کاربری را وارد کنید.';
    if (value.length < 3) return 'نام کاربری حداقل ۳ کاراکتر باشد.';
    if (!_username.hasMatch(value)) {
      return 'فقط حروف انگلیسی، عدد، نقطه و _ مجاز است.';
    }
    return null;
  }

  /// For login: only checks it isn't empty (old accounts may predate rules).
  static String? requiredPassword(String? v) =>
      (v == null || v.isEmpty) ? 'رمز عبور را وارد کنید.' : null;

  /// For sign-up / new password: server requires 8+ characters; we also ask
  /// for at least one letter and one digit.
  static String? newPassword(String? v) {
    final value = v ?? '';
    if (value.isEmpty) return 'رمز عبور را وارد کنید.';
    if (value.length < minPasswordLength) {
      return 'رمز عبور حداقل ۸ کاراکتر باشد.';
    }
    if (!RegExp('[A-Za-z]').hasMatch(value) || !RegExp(r'\d').hasMatch(value)) {
      return 'رمز عبور باید شامل حرف انگلیسی و عدد باشد.';
    }
    return null;
  }

  /// Emailed verification code: digits only (Persian digits accepted).
  /// Length isn't documented, so allow 4–8 digits.
  static String? otpCode(String? v) {
    final value = normalizeDigits(v?.trim() ?? '');
    if (value.isEmpty) return 'کد تأیید را وارد کنید.';
    if (!RegExp(r'^\d{4,8}$').hasMatch(value)) return 'کد تأیید معتبر نیست.';
    return null;
  }

  static String? Function(String?) confirmPassword(String Function() original) =>
      (v) {
        if (v == null || v.isEmpty) return 'تکرار رمز عبور را وارد کنید.';
        if (v != original()) return 'رمز عبور و تکرار آن یکسان نیستند.';
        return null;
      };
}
