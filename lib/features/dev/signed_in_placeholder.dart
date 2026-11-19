import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/auth_tokens.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../auth/auth_controller.dart';
import '../auth/biometric_lock_screen.dart';
import '../auth/widgets/auth_fields.dart';
import '../../shared/widgets/device_security_widgets.dart';

/// TEMPORARY signed-in screen to test login/sign-up on a device.
/// Replaced by the real home / profile screens in Steps 3 and 10.
class SignedInPlaceholder extends ConsumerWidget {
  const SignedInPlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value?.user;
    final mode = ref.watch(themeModeProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ساندیفای'),
        actions: [
          IconButton(
            tooltip: 'تغییر تم',
            icon: Icon(
              mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode,
            ),
            onPressed: () => ref
                .read(themeModeProvider.notifier)
                .setMode(mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Space.s24),
        children: [
          const DeviceSecurityBanner(),
          const Icon(Icons.check_circle, size: 64, color: AppPalette.success),
          const SizedBox(height: Space.s16),
          Text(
            user == null ? 'وارد شدید' : 'سلام ${user.name}!',
            style: text.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.s24),
          if (user != null)
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.email_outlined),
                    title: const Text('ایمیل'),
                    subtitle: Text(user.email, textDirection: TextDirection.ltr),
                  ),
                  ListTile(
                    leading: const Icon(Icons.alternate_email),
                    title: const Text('نام کاربری'),
                    subtitle:
                        Text(user.username, textDirection: TextDirection.ltr),
                  ),
                ],
              ),
            )
          else
            const Text(
              'اطلاعات پروفایل دریافت نشد (ممکن است اتصال برقرار نباشد).',
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: Space.s24),
          const Card(child: BiometricSwitchTile()),
          const SizedBox(height: Space.s16),
          const DeviceSecurityCard(),
          const SizedBox(height: Space.s24),
          if (kDebugMode) ...[
            const _TokenRefreshDebugCard(),
            const SizedBox(height: Space.s24),
          ],
          OutlinedButton.icon(
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
            label: const Text('خروج از حساب'),
          ),
        ],
      ),
    );
  }
}

/// DEBUG ONLY — tests the automatic token refresh on a real device:
/// 1. "خراب کردن توکن" replaces the saved access token with an invalid one
///    (the refresh token is kept);
/// 2. "دریافت پروفایل" calls /users/me/ → expect in the log:
///    401 GET /users/me/ → 200 POST /auth/token/refresh/ → 200 GET /users/me/
class _TokenRefreshDebugCard extends ConsumerWidget {
  const _TokenRefreshDebugCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> corruptToken() async {
      final storage = ref.read(tokenStorageProvider);
      final tokens = await storage.read();
      if (tokens == null) return;
      await storage.save(
        AuthTokens(
          accessToken: 'invalid-debug-token',
          refreshToken: tokens.refreshToken,
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('توکن دسترسی خراب شد.')),
        );
      }
    }

    Future<void> reloadProfile() async {
      final ok = await runWithErrorSnackBar(
        context,
        () => ref.read(authControllerProvider.notifier).reloadUser(),
      );
      if (ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('پروفایل دریافت شد.')),
        );
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'آزمایش تمدید توکن (فقط نسخه دیباگ)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: Space.s12),
            OutlinedButton.icon(
              onPressed: corruptToken,
              icon: const Icon(Icons.bug_report_outlined),
              label: const Text('۱. خراب کردن توکن'),
            ),
            const SizedBox(height: Space.s8),
            OutlinedButton.icon(
              onPressed: reloadProfile,
              icon: const Icon(Icons.refresh),
              label: const Text('۲. دریافت پروفایل'),
            ),
          ],
        ),
      ),
    );
  }
}
