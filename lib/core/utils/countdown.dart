import 'dart:async';

/// One-second ticking countdown, e.g. "resend code in 0:42".
///
/// Reused by the OTP login and the forgot-password flows.
class Countdown {
  Countdown({required this.onTick});

  /// Called with the seconds left: once on [start], then every second down
  /// to and including 0.
  final void Function(int secondsLeft) onTick;

  Timer? _timer;
  int _left = 0;

  int get secondsLeft => _left;
  bool get isRunning => _timer?.isActive ?? false;

  void start(Duration duration) {
    stop();
    _left = duration.inSeconds;
    onTick(_left);
    if (_left <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      _left--;
      onTick(_left);
      if (_left <= 0) t.cancel();
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => stop();
}
