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
    final tokens = await _repo.login(email: email, password: password);
    await ref.read(tokenStorageProvider).save(tokens);
    state = AsyncData(await _sessionFromStoredTokens());
  }

  /// Registers, then signs in (directly if the server returned tokens,
  /// otherwise with a login call using the same credentials).
  Future<void> register({
    required String email,
    required String username,
    required String password,
    String? displayName,
  }) async {
    final tokens = await _repo.register(
      email: email,
      username: username,
      password: password,
      displayName: displayName,
    );
    if (tokens == null) {
      await login(email: email, password: password);
      return;
    }
    await ref.read(tokenStorageProvider).save(tokens);
    state = AsyncData(await _sessionFromStoredTokens());
  }

  Future<void> logout() async {
    await ref.read(tokenStorageProvider).clear();
    state = const AsyncData(AuthSession.signedOut());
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
