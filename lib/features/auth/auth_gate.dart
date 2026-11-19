import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dev/signed_in_placeholder.dart';
import 'auth_controller.dart';
import 'biometric_controller.dart';
import 'biometric_lock_screen.dart';
import 'login_screen.dart';

/// TEMPORARY root: picks login vs. signed-in UI from the auth state.
/// Step 3 replaces this with go_router redirects (splash, onboarding, …).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final locked = ref.watch(appLockProvider);
    return auth.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      // Reading secure storage failed — treat as signed out.
      error: (_, _) => const LoginScreen(),
      data: (session) => !session.isSignedIn
          ? const LoginScreen()
          : locked
              ? const BiometricLockScreen()
              : const SignedInPlaceholder(),
    );
  }
}
