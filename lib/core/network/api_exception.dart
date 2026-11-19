import 'package:dio/dio.dart';

/// Single error type the UI deals with. Built from any [DioException]:
/// server error envelope `{"error": {"code", "message", "details"}}`,
/// timeouts, or no connection. [message] is always user-facing Persian.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  /// Server error code (e.g. `invalid_credentials`) or a local one
  /// (`timeout`, `no_connection`, `unknown`).
  final String code;

  /// Persian message, ready to show in a SnackBar.
  final String message;

  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  /// Login refused because the account's email isn't verified yet (the
  /// server answers 403 to `/auth/login/` until the emailed code is verified).
  bool get isAccountNotVerified => statusCode == 403;
  bool get isNetworkError => code == 'timeout' || code == 'no_connection';

  factory ApiException.fromDio(DioException e) {
    // Already converted further down the chain (e.g. by the auth interceptor).
    if (e.error is ApiException) return e.error! as ApiException;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
          code: 'timeout',
          message: 'پاسخی از سرور دریافت نشد. دوباره تلاش کنید.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          code: 'no_connection',
          message: 'اتصال به اینترنت برقرار نیست.',
        );
      case DioExceptionType.cancel:
        return const ApiException(code: 'cancelled', message: 'درخواست لغو شد.');
      default:
        break;
    }

    final status = e.response?.statusCode;
    var code = 'unknown';
    String? serverMessage;
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      code = err['code']?.toString() ?? code;
      serverMessage = err['message']?.toString();
    }

    return ApiException(
      code: code,
      statusCode: status,
      message: _persianMessage(code, status, serverMessage),
    );
  }

  static String _persianMessage(String code, int? status, String? server) {
    const byCode = {
      'invalid_credentials': 'ایمیل یا رمز عبور اشتباه است.',
      'authentication_required': 'لطفاً دوباره وارد حساب خود شوید.',
      'missing_email': 'ایمیل را وارد کنید.',
      'missing_fields': 'همه فیلدهای لازم را پر کنید.',
      'missing_token': 'نشست شما منقضی شده است. دوباره وارد شوید.',
    };
    final known = byCode[code];
    if (known != null) return known;

    switch (status) {
      case 400:
        // Validation errors: the server's own text is the most specific.
        return server ?? 'اطلاعات واردشده معتبر نیست.';
      case 401:
        return 'لطفاً دوباره وارد حساب خود شوید.';
      case 403:
        return server ?? 'اجازه دسترسی ندارید.';
      case 404:
        return 'مورد درخواستی پیدا نشد.';
      case 409:
        return 'این ایمیل یا نام کاربری قبلاً ثبت شده است.';
      case 429:
        return 'تعداد درخواست‌ها زیاد است. کمی بعد دوباره تلاش کنید.';
    }
    if (status != null && status >= 500) {
      return 'خطای سرور. کمی بعد دوباره تلاش کنید.';
    }
    return server ?? 'خطای ناشناخته‌ای رخ داد.';
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}
