import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../auth/auth_controller.dart';
import '../auth/biometric_lock_screen.dart';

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
          const SizedBox(height: Space.s24),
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
