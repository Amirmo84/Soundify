import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/digits.dart';
import 'player_controller.dart';

/// Opens the equalizer (Android's built-in audio effect on the playback
/// pipeline): on/off + one gain slider per frequency band.
Future<void> showEqualizerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (_) => _EqualizerSheet(
      equalizer: ref.read(playerEngineProvider).equalizer,
    ),
  );
}

class _EqualizerSheet extends StatelessWidget {
  const _EqualizerSheet({required this.equalizer});

  final AndroidEqualizer? equalizer;

  @override
  Widget build(BuildContext context) {
    final eq = equalizer;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.s16,
          0,
          Space.s16,
          Space.s24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'اکولایزر',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: Space.s8),
            if (eq == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s24),
                child: Text(
                  'اکولایزر در این دستگاه در دسترس نیست.',
                  textAlign: TextAlign.center,
                ),
              )
            else ...[
              StreamBuilder<bool>(
                stream: eq.enabledStream,
                initialData: eq.enabled,
                builder: (context, snap) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('فعال'),
                  value: snap.data ?? false,
                  onChanged: eq.setEnabled,
                ),
              ),
              FutureBuilder<AndroidEqualizerParameters>(
                // Available once a track has been loaded.
                future: eq.parameters,
                builder: (context, snap) {
                  final params = snap.data;
                  if (snap.hasError) {
                    return const Padding(
                      padding: EdgeInsets.all(Space.s24),
                      child: Text(
                        'برای تنظیم اکولایزر، ابتدا آهنگی را پخش کنید.',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  if (params == null) {
                    return const Padding(
                      padding: EdgeInsets.all(Space.s24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return StreamBuilder<bool>(
                    stream: eq.enabledStream,
                    initialData: eq.enabled,
                    builder: (context, enabled) => _Bands(
                      params: params,
                      enabled: enabled.data ?? false,
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One vertical slider per band, low → high frequency, left → right.
class _Bands extends StatelessWidget {
  const _Bands({required this.params, required this.enabled});

  final AndroidEqualizerParameters params;
  final bool enabled;

  static String _frequencyLabel(double hz) => hz >= 1000
      ? '${toPersianDigits((hz / 1000).toStringAsFixed(hz % 1000 == 0 ? 0 : 1))}k'
      : toPersianDigits(hz.round());

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      // Frequencies read low → high, left → right, as on any EQ.
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 220,
        child: Row(
          children: [
            for (final band in params.bands)
              Expanded(
                child: StreamBuilder<double>(
                  stream: band.gainStream,
                  initialData: band.gain,
                  builder: (context, gain) => Column(
                    children: [
                      Text(
                        toPersianDigits(
                          '${(gain.data ?? 0) >= 0 ? '+' : ''}'
                          '${(gain.data ?? 0).toStringAsFixed(0)}',
                        ),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Slider(
                            min: params.minDecibels,
                            max: params.maxDecibels,
                            value: (gain.data ?? 0).clamp(
                              params.minDecibels,
                              params.maxDecibels,
                            ),
                            onChanged: enabled ? band.setGain : null,
                          ),
                        ),
                      ),
                      Text(
                        _frequencyLabel(band.centerFrequency),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
