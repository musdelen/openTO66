/// İklim: durum, iç mekân görseli, sıcaklık ayarı ve aç/kapat.
///
/// Durum ve komut mantığı ana ekranla ortaktır (bkz. climate_control.dart).
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/models.dart';
import '../core/app_config.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_circle_button.dart';
import '../widgets/primary_button.dart';
import '../widgets/nav_bar.dart';
import '../widgets/note_card.dart';
import '../widgets/status_chip.dart';
import '../widgets/temp_dial.dart';
import 'climate_control.dart';
import 'trip_cards.dart';
import 'ui_providers.dart';
import 'ui_utils.dart';

class ClimateScreen extends ConsumerWidget {
  const ClimateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final statusAsync = ref.watch(climateStatusProvider);
    final status = statusAsync.valueOrNull;
    final summary = ref.watch(vehicleSummaryProvider).valueOrNull;
    final c = ref.watch(climateControlProvider);

    Widget chip;
    if (statusAsync.isLoading && status == null) {
      chip = const StatusChip(
        label: 'Durum alınıyor…',
        icon: CupertinoIcons.wind,
      );
    } else if (status == null || !status.available) {
      chip = const StatusChip(
        label: 'Durum alınamadı',
        icon: CupertinoIcons.exclamationmark_triangle_fill,
        warn: true,
      );
    } else if (c.pending || c.sending) {
      chip = StatusChip(
        label: c.label,
        icon: CupertinoIcons.wind,
        color: RowIconColors.climate,
      );
    } else if (status.activate == null) {
      chip = const StatusChip(
        label: 'Durum bilinmiyor',
        icon: CupertinoIcons.wind,
      );
    } else if (status.activate!) {
      chip = const StatusChip(label: 'Klima açık', icon: CupertinoIcons.wind);
    } else {
      chip = const StatusChip(
        label: 'Klima kapalı',
        icon: CupertinoIcons.thermometer_snowflake,
      );
    }

    return ScreenScaffold(
      title: 'İklim',
      navTrailing: RefreshNavButton(
        onPressed: () => ref.invalidate(climateStatusProvider),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Center(child: chip),
        ),
        if (statusAsync.hasError || (status != null && !status.available))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: NoteCard(
              icon: CupertinoIcons.exclamationmark_triangle_fill,
              iconColor: t.red,
              text: statusAsync.hasError
                  ? friendlyError(statusAsync.error!)
                  : (status?.reason ?? 'İklim durumu alınamadı.'),
              actionLabel: 'Yenile',
              onAction: () => ref.invalidate(climateStatusProvider),
            ),
          ),

        // --- İç mekân görseli ve sıcaklık ---
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 994 / 553,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/cars/ic_mekan.jpg', fit: BoxFit.cover),
                // Resmin üzerindeki ayarlanabilir sıcaklık kadranı.
                Center(
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(shadows: _shadows),
                    child: Theme(
                      data: AppTheme.dark(),
                      child: TempDial(
                        key: const Key('climate_temp_slider'),
                        size: 172,
                        value: c.target,
                        min: RouteShareConfig.minTempC,
                        max: RouteShareConfig.maxTempC,
                        label: 'Hedef',
                        onChanged: (v) => ref
                            .read(climateControlProvider.notifier)
                            .setTarget(v),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  bottom: 8,
                  child: _Temp(label: 'Kabin', temp: summary?.insideTemp),
                ),
                Positioned(
                  right: 10,
                  bottom: 8,
                  child: _Temp(label: 'Dış', temp: summary?.outsideTemp),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            GlassCircleButton(
              key: const Key('climate_minus'),
              icon: CupertinoIcons.minus,
              size: 56,
              iconSize: 24,
              semanticLabel: 'Sıcaklığı azalt',
              onPressed: c.target > RouteShareConfig.minTempC
                  ? () => ref.read(climateControlProvider.notifier).nudge(-1)
                  : null,
            ),
            GlassCircleButton(
              key: const Key('climate_plus'),
              icon: CupertinoIcons.plus,
              size: 56,
              iconSize: 24,
              semanticLabel: 'Sıcaklığı artır',
              onPressed: c.target < RouteShareConfig.maxTempC
                  ? () => ref.read(climateControlProvider.notifier).nudge(1)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          key: const Key('climate_toggle'),
          label: c.sending
              ? 'Gönderiliyor…'
              : c.on
              ? 'Klimayı Kapat'
              : 'Klimayı Aç',
          icon: CupertinoIcons.power,
          onPressed: c.sending
              ? null
              : () => ref.read(climateControlProvider.notifier).toggle(),
        ),
      ],
    );
  }
}

const _shadows = [Shadow(color: Color(0xE6000000), blurRadius: 6)];

/// Resmin üzerindeki zeminsiz sıcaklık yazısı.
class _Temp extends StatelessWidget {
  const _Temp({required this.label, required this.temp});

  final String label;
  final UnitValue? temp;

  @override
  Widget build(BuildContext context) {
    final v = temp;
    var color = const Color(0xFFFFFFFF);
    var text = '$label —';
    if (v != null) {
      final fahrenheit = v.unit.contains('F');
      color = tempColor(fahrenheit ? (v.value - 32) * 5 / 9 : v.value);
      text = '$label ${fmtNum(v.value)}°${fahrenheit ? 'F' : 'C'}';
    }
    return Text(
      text,
      style: context.tokens.rowTitle.copyWith(
        fontSize: 18,
        color: color,
        shadows: _shadows,
      ),
    );
  }
}
