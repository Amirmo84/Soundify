import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/auth_tokens.dart';
import '../../shared/widgets/app_message.dart';
import '../auth/auth_controller.dart';
import '../auth/widgets/auth_fields.dart';

/// DEBUG ONLY — tests the automatic token refresh on a real device:
/// 1. "خراب کردن توکن" replaces the saved access token with an invalid one
///    (the refresh token is kept);
/// 2. "دریافت پروفایل" calls /users/me/ → expect in the log:
///    401 GET /users/me/ → 200 POST /auth/token/refresh/ → 200 GET /users/me/
class TokenRefreshDebugCard extends ConsumerWidget {
  const TokenRefreshDebugCard({super.key});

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
        showAppMessage(context, 'توکن دسترسی خراب شد.');
      }
    }

    Future<void> reloadProfile() async {
      final ok = await runWithErrorSnackBar(
        context,
        () => ref.read(authControllerProvider.notifier).reloadUser(),
      );
      if (ok && context.mounted) {
        showAppMessage(
          context,
          'پروفایل دریافت شد.',
          type: MessageType.success,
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
