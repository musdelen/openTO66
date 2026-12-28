/// İklim: durum, iç/dış sıcaklık ve iç mekân görseli (yalnızca gösterim).
///
/// Durum ve komut mantığı ana ekranla ortaktır (bkz. climate_control.dart).
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/models.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import '../widgets/nav_bar.dart';
import '../widgets/note_card.dart';
import '../widgets/status_chip.dart';
import 'climate_control.dart';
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
            aspectRatio: 934 / 466,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/cars/ic_mekan.jpg', fit: BoxFit.cover),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xB3000000),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      summary?.insideTemp == null
                          ? 'İç —'
                          : 'İç ${fmtNum(summary!.insideTemp!.value)}°',
                      style: t.inOutValue.copyWith(
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (status?.temperatureC case final target?) ...[
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Ayarlı sıcaklık: ${fmtNum(target)}°C',
              style: t.rowTitle,
            ),
          ),
        ],
        const SizedBox(height: 12),

        // --- İç / Dış ---
        const SizedBox(height: 8),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              _InOut(label: 'İç', temp: summary?.insideTemp),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF5AC8FA),
                          Color(0xFF34C759),
                          Color(0xFFFF9500),
                        ],
                        stops: [0, .45, 1],
                      ),
                    ),
                  ),
                ),
              ),
              _InOut(label: 'Dış', temp: summary?.outsideTemp, end: true),
            ],
          ),
        ),

      ],
    );
  }
}

class _InOut extends StatelessWidget {
  const _InOut({required this.label, required this.temp, this.end = false});

  final String label;
  final UnitValue? temp;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          temp == null ? '—' : '${fmtNum(temp!.value)}°',
          style: t.inOutValue,
        ),
        Text(label, style: t.statLabel),
      ],
    );
  }
}
