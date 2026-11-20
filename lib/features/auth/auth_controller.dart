import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../../data/models/user.dart';
import '../../data/repositories/auth_repository.dart';

/// Whether someone is signed in, and who.
class AuthSession {
  const AuthSession._({required this.isSignedIn, this.user});

  const AuthSession.signedOut() : this._(isSignedIn: false);

  /// [user] may be null when tokens exist but the profile couldn't be loaded
  /// (e.g. offline at startup) — the user stays signed in.
  const AuthSession.signedIn([User? user])
      : this._(isSignedIn: true, user: user);

  final bool isSignedIn;
  final User? user;
}

/// What happened after a successful `register` call.
enum RegisterOutcome {
  /// No verification needed; the user is signed in.
  signedIn,

  /// Server emailed a verification code; verify it with the OTP flow
  /// (`OtpController.startWithSentCode`, passing the password) to finish.
  verificationRequired,
}

/// What happened after a correct emailed code was verified.
enum OtpOutcome {
  /// The user is signed in.
  signedIn,

  /// Email verified, but the server gave no tokens and we don't know the
  /// password — the user has to log in with email + password.
  verifiedNeedsPassword,
}

/// App-wide auth state. The router (Step 3) decides which screens to show
/// from this.
final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession>(AuthController.new);

class AuthController extends AsyncNotifier<AuthSession> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  /// Startup: restore the session from secure storage.
  @override
  Future<AuthSession> build() async {
    final tokens = await ref.read(tokenStorageProvider).read();
    if (tokens == null) return const AuthSession.signedOut();
    return _sessionFromStoredTokens();
  }

  /// Throws [ApiException]; the screen shows its message. State only changes
  /// on success, so the UI keeps its own loading indicator meanwhile.
  Future<void> login({required String email, required String password}) async {
    final result = await _repo.login(email: email, password: password);
    await ref.read(tokenStorageProvider).save(result.tokens);
    // The login response already contains the user — no /users/me/ call.
    final user = result.user;
    state = AsyncData(
      user != null ? AuthSession.signedIn(user) : await _sessionFromStoredTokens(),
    );
  }

  /// Verifies an emailed code (`/auth/otp/verify/`), then signs in:
  /// - with the tokens, if the server returned any;
  /// - otherwise with [password], if known (right after sign-up);
  /// - otherwise returns [OtpOutcome.verifiedNeedsPassword].
  /// Throws [ApiException] (e.g. wrong / expired code).
  Future<OtpOutcome> verifyCode({
    required String email,
    required String code,
    String? password,
  }) async {
    final result = await _repo.verifyOtp(email: email, code: code);
    final tokens = result.tokens;
    if (tokens != null) {
      await ref.read(tokenStorageProvider).save(tokens);
      state = AsyncData(await _sessionFromStoredTokens());
      return OtpOutcome.signedIn;
    }
    if (!result.verified) {
      throw const ApiException(
        code: 'bad_response',
        message: 'پاسخ سرور قابل پردازش نبود.',
      );
    }
    if (password != null) {
      await login(email: email, password: password);
      return OtpOutcome.signedIn;
    }
    return OtpOutcome.verifiedNeedsPassword;
  }

  /// Forgot password, step 2: sets the new password, then signs in with it.
  /// Returns false if the password changed but signing in failed (e.g. the
  /// email isn't verified) — the user then logs in themselves.
  /// Throws [ApiException] if the reset itself fails (wrong/expired code).
  Future<bool> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _repo.confirmPasswordReset(
      email: email,
      code: code,
      newPassword: newPassword,
    );
    try {
      await login(email: email, password: newPassword);
      return true;
    } on ApiException {
      return false;
    }
  }

  /// Registers the account. Throws [ApiException].
  ///
  /// The server emails a verification code and refuses logins (403) until
  /// it's verified, so this normally returns
  /// [RegisterOutcome.verificationRequired] without signing in.
  Future<RegisterOutcome> register({
    required String email,
    required String username,
    required String password,
    String? displayName,
  }) async {
    final result = await _repo.register(
      email: email,
      username: username,
      password: password,
      displayName: displayName,
    );
    if (result.verificationRequired) return RegisterOutcome.verificationRequired;

    // No verification needed: the account is already active.
    await login(email: email, password: password);
    return RegisterOutcome.signedIn;
  }

  /// Re-fetches the profile (`/users/me/`). Throws [ApiException].
  Future<void> reloadUser() async {
    final user = await _repo.me();
    // Ignore if the session ended meanwhile (e.g. refresh was rejected).
    if (state.value?.isSignedIn ?? false) {
      state = AsyncData(AuthSession.signedIn(user));
    }
  }

  /// Signs out on the phone at once, then tells the server in the
  /// background to blacklist the refresh token (`POST /auth/logout/`).
  /// Logging out never waits on, or fails because of, the network.
  Future<void> logout() async {
    final storage = ref.read(tokenStorageProvider);
    final tokens = await storage.read();
    await storage.clear();
    state = const AsyncData(AuthSession.signedOut());
    if (tokens != null) {
      unawaited(_repo.logout(tokens).catchError((Object _) {}));
    }
  }

  /// Called by the auth interceptor when the refresh token is rejected
  /// (tokens already cleared).
  void onSessionExpired() {
    // During build(), _sessionFromStoredTokens() notices the cleared tokens.
    if (state.isLoading) return;
    state = const AsyncData(AuthSession.signedOut());
  }

  /// Loads the profile, then re-checks storage: if the session expired while
  /// loading it (refresh rejected → interceptor cleared tokens), we're out.
  Future<AuthSession> _sessionFromStoredTokens() async {
    final user = await _loadUser();
    final stillHasTokens = await ref.read(tokenStorageProvider).read() != null;
    return stillHasTokens
        ? AuthSession.signedIn(user)
        : const AuthSession.signedOut();
  }

  /// Profile is "nice to have" here: a network failure must not log the
  /// user out. A 401 that couldn't be refreshed is handled by the interceptor.
  Future<User?> _loadUser() async {
    try {
      return await _repo.me();
    } on ApiException {
      return null;
    }
  }
}
