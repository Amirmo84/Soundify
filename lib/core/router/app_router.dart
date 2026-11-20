import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/biometric_controller.dart';
import '../../features/auth/biometric_lock_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/home/artist_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/onboarding/onboarding_controller.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/player/player_screen.dart';
import '../../features/playlists/playlist_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/splash/splash_screen.dart';

/// All route paths in one place.
abstract final class Routes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/login/register';
  static const otp = '/login/otp';
  static const forgotPassword = '/login/forgot-password';
  static const lock = '/lock';

  /// Full-screen player (over the tabs, opened from the mini player).
  static const player = '/player';

  // Bottom-tab destinations.
  static const home = '/home';
  static const search = '/search';
  static const library = '/library';
  static const profile = '/profile';

  /// One playlist, inside the Library tab.
  static String playlistPath(String id) => '$library/playlist/$id';

  /// One artist's tracks, inside the Home tab (keeps the bottom bar).
  static String artistPath(String artist) =>
      '$home/artist/${Uri.encodeComponent(artist)}';
}

/// Arguments for [Routes.otp] (passed as `extra`).
class OtpArgs {
  const OtpArgs({this.email, this.verifyEmail = false, this.password});

  final String? email;

  /// Code already emailed (right after sign-up): open on the code step.
  final bool verifyEmail;

  /// Sign-up password, to sign in automatically once verified.
  final String? password;
}

/// Where the app should be, given its state. The single place that decides
/// splash / onboarding / login / biometric lock / main app.
///
/// Returns null to stay on [location].
@visibleForTesting
String? appRedirect({
  required String location,
  required bool onboardingSeen,
  required AsyncValue<AuthSession> auth,
  required bool locked,
}) {
  String? goTo(String target) => location == target ? null : target;

  // 1. First launch: intro slider before anything else.
  if (!onboardingSeen) return goTo(Routes.onboarding);

  // 2. Session still being restored from secure storage.
  if (auth.isLoading && !auth.hasValue) return goTo(Routes.splash);

  final signedIn = auth.value?.isSignedIn ?? false;
  final inAuthFlow = location.startsWith(Routes.login);

  // 3. Signed out: anywhere under /login is fine; everything else → login.
  if (!signedIn) return inAuthFlow ? null : Routes.login;

  // 4. Saved session + biometrics on: unlock first.
  if (locked) return goTo(Routes.lock);

  // 5. Signed in and unlocked: leave the gate screens for the app.
  const gates = [Routes.splash, Routes.onboarding, Routes.lock];
  if (inAuthFlow || gates.contains(location)) return Routes.home;
  return null;
}

/// Re-runs the router's redirect whenever auth, lock or onboarding change.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref
      ..listen(authControllerProvider, (_, _) => notifyListeners())
      ..listen(appLockProvider, (_, _) => notifyListeners())
      ..listen(onboardingSeenProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => appRedirect(
      location: state.matchedLocation,
      onboardingSeen: ref.read(onboardingSeenProvider),
      auth: ref.read(authControllerProvider),
      locked: ref.read(appLockProvider),
    ),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: Routes.player,
        // Slides up from the bottom, like opening a sheet.
        pageBuilder: (_, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          // The tabs stay painted underneath, visible while swiping down.
          opaque: false,
          child: const PlayerScreen(),
          transitionsBuilder: (_, animation, _, child) => SlideTransition(
            position: Tween(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
            child: child,
          ),
        ),
      ),
      GoRoute(
        path: Routes.lock,
        builder: (_, _) => const BiometricLockScreen(),
      ),
      GoRoute(
        path: Routes.login,
        builder: (_, _) => const LoginScreen(),
        routes: [
          GoRoute(path: 'register', builder: (_, _) => const RegisterScreen()),
          GoRoute(
            path: 'otp',
            builder: (_, state) {
              final args = state.extra as OtpArgs? ?? const OtpArgs();
              return OtpScreen(
                initialEmail: args.email,
                verifyEmail: args.verifyEmail,
                password: args.password,
              );
            },
          ),
          GoRoute(
            path: 'forgot-password',
            builder: (_, state) =>
                ForgotPasswordScreen(initialEmail: state.extra as String?),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (_, _) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'artist/:name',
                    builder: (_, state) =>
                        ArtistScreen(artist: state.pathParameters['name']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.search,
                builder: (_, _) => const SearchScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.library,
                builder: (_, _) => const LibraryScreen(),
                routes: [
                  GoRoute(
                    path: 'playlist/:id',
                    builder: (_, state) =>
                        PlaylistScreen(playlistId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          for (final (path, screen) in const [
            (Routes.profile, ProfileScreen()),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => screen)],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
