import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/biometric_service.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_message.dart';
import 'auth_controller.dart';
import 'biometric_controller.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_header.dart';

/// Shown on startup when a saved session is restored with biometrics on.
/// Prompts automatically; "use password instead" signs out.
class BiometricLockScreen extends ConsumerStatefulWidget {
  const BiometricLockScreen({super.key});

  @override
  ConsumerState<BiometricLockScreen> createState() =>
      _BiometricLockScreenState();
}

class _BiometricLockScreenState extends ConsumerState<BiometricLockScreen> {
  bool _prompting = false;

  @override
  void initState() {
    super.initState();
    // Prompt right away — the user opened the app to use it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_prompting || !mounted) return;
    setState(() => _prompting = true);
    final result = await ref.read(appLockProvider.notifier).unlock();
    if (!mounted) return;
    setState(() => _prompting = false);
    final message = result.message;
    if (message != null) {
      showAppMessage(context, message, type: MessageType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value?.user;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Space.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              AuthHeader(
                title: user == null ? 'خوش برگشتید' : 'سلام ${user.name}',
                subtitle: 'برای ادامه، با اثر انگشت وارد شوید',
              ),
              const SizedBox(height: Space.s32),
              Center(
                child: IconButton.filledTonal(
                  iconSize: 56,
                  padding: const EdgeInsets.all(Space.s20),
                  tooltip: 'ورود با اثر انگشت',
                  onPressed: _prompting ? null : _unlock,
                  icon: Icon(Icons.fingerprint, color: scheme.primary),
                ),
              ),
              const Spacer(),
              LoadingButton(
                label: 'ورود با اثر انگشت',
                loading: _prompting,
                onPressed: _unlock,
              ),
              const SizedBox(height: Space.s12),
              TextButton(
                onPressed: _prompting
                    ? null
                    : () => ref.read(authControllerProvider.notifier).logout(),
                child: const Text('ورود با رمز عبور'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings tile: turn "login with fingerprint" on/off.
/// Lives on the profile screen (Step 10); temporarily on the signed-in screen.
class BiometricSwitchTile extends ConsumerStatefulWidget {
  const BiometricSwitchTile({super.key});

  @override
  ConsumerState<BiometricSwitchTile> createState() =>
      _BiometricSwitchTileState();
}

class _BiometricSwitchTileState extends ConsumerState<BiometricSwitchTile> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    final settings = ref.read(biometricEnabledProvider.notifier);
    if (!on) {
      await settings.disable();
      return;
    }
    setState(() => _busy = true);
    final result = await settings.enable();
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == BiometricResult.success) {
      showAppMessage(
        context,
        'ورود با اثر انگشت فعال شد.',
        type: MessageType.success,
      );
    } else if (result.message != null) {
      showAppMessage(context, result.message!, type: MessageType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(biometricEnabledProvider);
    final available = ref.watch(biometricAvailableProvider).value ?? false;

    return SwitchListTile(
      secondary: const Icon(Icons.fingerprint),
      title: const Text('ورود با اثر انگشت'),
      subtitle: Text(
        available
            ? 'هنگام باز کردن برنامه، با اثر انگشت وارد شوید'
            : 'حسگر در دسترس نیست یا اثر انگشتی ثبت نشده است',
      ),
      value: enabled,
      onChanged: (_busy || (!available && !enabled)) ? null : _toggle,
    );
  }
}
