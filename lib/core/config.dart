/// App-wide constants.
abstract final class AppConfig {
  static const appName = 'Soundify';

  /// Persian display name, used in titles and the splash screen.
  static const appNameFa = 'ساندیفای';

  /// Course API server. All endpoint paths end with a trailing `/`.
  static const apiBaseUrl = 'https://soundify.easyfound.ir/api/v1';

  static const connectTimeout = Duration(seconds: 15);
  static const receiveTimeout = Duration(seconds: 20);
}
