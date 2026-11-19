import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/device_security.dart';
import '../../core/theme/app_colors.dart';

/// Red banner shown only when the device is rooted or an emulator.
/// Renders nothing otherwise (or while the check is running).
class DeviceSecurityBanner extends ConsumerWidget {
  const DeviceSecurityBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(deviceSecurityProvider).value;
    if (report == null || report.level != SecurityLevel.insecure) {
      return const SizedBox.shrink();
    }
    final reason = report.rooted == true
        ? 'این دستگاه روت شده است'
        : 'برنامه روی شبیه‌ساز اجرا می‌شود';
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: Material(
        color: AppPalette.error,
        borderRadius: BorderRadius.circular(Radii.md),
        child: Padding(
          padding: const EdgeInsets.all(Space.s12),
          child: Row(
          children: [
            const Icon(Icons.gpp_bad_outlined, color: Colors.white),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Text(
                '$reason؛ امنیت حساب و اطلاعات شما تضمین نمی‌شود.',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full status: verdict + one row per check.
/// Lives in the profile's security section (Step 10); temporarily on the
/// signed-in screen.
class DeviceSecurityCard extends ConsumerWidget {
  const DeviceSecurityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(deviceSecurityProvider);
    final text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s8),
        child: report.when(
          loading: () => const ListTile(
            leading: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            title: Text('در حال بررسی امنیت دستگاه…'),
          ),
          error: (_, _) => const ListTile(
            leading: Icon(Icons.help_outline),
            title: Text('بررسی امنیت دستگاه انجام نشد.'),
          ),
          data: (r) {
            final (icon, color, title) = switch (r.level) {
              SecurityLevel.secure => (
                  Icons.verified_user_outlined,
                  AppPalette.success,
                  'دستگاه امن است',
                ),
              SecurityLevel.warning => (
                  Icons.shield_outlined,
                  Colors.orange,
                  'دستگاه امن است، با چند هشدار',
                ),
              SecurityLevel.insecure => (
                  Icons.gpp_bad_outlined,
                  AppPalette.error,
                  'دستگاه امن نیست',
                ),
            };
            return Column(
              children: [
                ListTile(
                  leading: Icon(icon, color: color, size: 32),
                  title: Text(
                    title,
                    style: text.titleMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text('وضعیت امنیتی دستگاه'),
                ),
                const Divider(),
                _CheckRow(label: 'روت', detected: r.rooted, critical: true),
                _CheckRow(
                  label: 'شبیه‌ساز (Emulator)',
                  detected: r.emulator,
                  critical: true,
                ),
                _CheckRow(label: 'حالت توسعه‌دهنده', detected: r.developerMode),
                _CheckRow(label: 'اشکال‌زدایی USB', detected: r.usbDebugging),
                _CheckRow(
                  label: 'نصب روی حافظه خارجی',
                  detected: r.externalStorage,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.detected,
    this.critical = false,
  });

  final String label;

  /// null = couldn't check.
  final bool? detected;

  /// Critical findings are red; others are warnings (orange).
  final bool critical;

  @override
  Widget build(BuildContext context) {
    final (icon, color, status) = switch (detected) {
      false => (Icons.check_circle, AppPalette.success, 'شناسایی نشد'),
      true => (
          critical ? Icons.cancel : Icons.warning_amber_rounded,
          critical ? AppPalette.error : Colors.orange,
          'شناسایی شد',
        ),
      null => (
          Icons.help_outline,
          Theme.of(context).colorScheme.onSurfaceVariant,
          'نامشخص',
        ),
    };
    return ListTile(
      dense: true,
      leading: Icon(icon, color: color),
      title: Text(label),
      trailing: Text(status, style: TextStyle(color: color)),
    );
  }
}
