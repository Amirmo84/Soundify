import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_logo.dart';

/// Shown while the saved session is restored (secure storage + profile).
/// Same dark background as the native launch screen, so the hand-over from
/// Android's splash to Flutter is seamless. The router leaves this screen
/// on its own once the auth state is known.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppPalette.darkBackground,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLogo(size: 120),
            SizedBox(height: Space.s24),
            Text(
              'ساندیفای',
              style: TextStyle(
                color: AppPalette.darkOnSurface,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: Space.s8),
            Text(
              'موسیقی، همیشه همراه شما',
              style: TextStyle(color: AppPalette.darkOnSurfaceVariant),
            ),
            SizedBox(height: Space.s32),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppPalette.brandLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
