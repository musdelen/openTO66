/// Araç sekmesi: 12V akü ve toplam mesafe kutuları, kaydırmalı yolculuk kartı.
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_providers.dart';
import '../cloud/models.dart';
import '../core/app_config.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import 'ui_providers.dart';
import 'ui_utils.dart';

const _turquoise = Color(0xFF16BFC4);

/// Sunucudaki `lastTripInfo` altındaki bütün yolculuk özetleri (ad → özet).
final tripPagesProvider = FutureProvider.autoDispose<Map<String, TripInfo>>((
  ref,
) async {
  final entry = ref.watch(selectedVehicleProvider);
  if (entry == null) throw StateError('Önce bir araç seçin.');
  final json = await ref
      .read(apiClientProvider)
      .getJson(
        ApiHosts.vehicle,
        ApiPaths.vehicleInfo,
        query: {'vin': entry.vin},
      );
  final raw =
      jsonAt(json, ['lastTripInfo']) ??
      jsonAt(json, ['telemetry', 'lastTripInfo']);
  final trips = <String, TripInfo>{};
  if (raw is Map) {
    for (final e in raw.entries) {
      final trip = TripInfo.fromJson(e.value);
      if (trip != null) trips['${e.key}'] = trip;
    }
  }
  return trips;
});

/// Sıcaklık rengi: 10 °C ve altı mavi, 30 °C ve üstü kırmızı, arası yumuşak.
Color tempColor(double celsius) {
  const stops = <(double, Color)>[
    (10, Color(0xFF3A9BFF)),
    (18, Color(0xFF34C759)),
    (24, Color(0xFFFF9500)),
    (30, Color(0xFFFF3B30)),
  ];
  if (celsius <= stops.first.$1) return stops.first.$2;
  for (var i = 1; i < stops.length; i++) {
    final (high, highColor) = stops[i];
    if (celsius <= high) {
      final (low, lowColor) = stops[i - 1];
      return Color.lerp(lowColor, highColor, (celsius - low) / (high - low))!;
    }
  }
  return stops.last.$2;
}

/// İki kare kutu: 12V akü ve toplam mesafe.
class StatBoxes extends StatelessWidget {
  const StatBoxes({super.key, required this.summary});

  final VehicleSummary? summary;

  @override
  Widget build(BuildContext context) {
    final odometer = summary?.odometer;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatBox(
              icon: CupertinoIcons.battery_full,
              label: '12V Akü\nSeviyesi',
              value: fmtPercent(summary?.lowVoltagePercent),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatBox(
              icon: CupertinoIcons.speedometer,
              label: 'Toplam\nMesafe',
              value: odometer == null ? '—' : fmtOdometer(odometer),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28, color: _turquoise),
          const SizedBox(height: 10),
          Text(label, style: t.body.copyWith(fontSize: 16)),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: t.rowTitle.copyWith(fontSize: 20)),
          ),
        ],
      ),
    );
  }
}

/// Sağa sola kaydırılan yolculuk verileri.
class TripCard extends ConsumerStatefulWidget {
  const TripCard({super.key});

  @override
  ConsumerState<TripCard> createState() => _TripCardState();
}

class _TripCardState extends ConsumerState<TripCard> {
  static const _titles = ['Yolculuğum', 'Son şarjdan itibaren', 'Güncel'];

  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Sayfaya karşılık gelen özeti, sunucudaki alan adından bulur.
  TripInfo? _trip(Map<String, TripInfo> trips, int page) {
    bool matches(String key) {
      final k = key.toLowerCase();
      return switch (page) {
        1 => k.contains('charge'),
        0 => k.contains('mytrip') || k.startsWith('my'),
        _ =>
          k.contains('current') ||
              k.contains('ignition') ||
              k.contains('lasttrip') ||
              k.contains('start'),
      };
    }

    for (final e in trips.entries) {
      if (matches(e.key)) return e.value;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final async = ref.watch(tripPagesProvider);
    final trips = async.valueOrNull ?? const <String, TripInfo>{};

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.location_north_line,
                size: 22,
                color: _turquoise,
              ),
              const SizedBox(width: 10),
              Text('Yolculuk Verileri', style: t.body.copyWith(fontSize: 18)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < _titles.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pages.animateToPage(
                      i,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    ),
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _titles[i],
                            style: i == _page
                                ? t.rowSub.copyWith(color: _turquoise)
                                : t.rowSub,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: 2,
                          color: i == _page ? _turquoise : t.track,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 142,
            child: PageView.builder(
              controller: _pages,
              itemCount: _titles.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final trip = _trip(trips, i);
                if (trip == null) {
                  final names = trips.keys.join(', ');
                  return Center(
                    child: Text(
                      async.isLoading
                          ? 'Yükleniyor…'
                          : 'Sunucu bu bilgiyi göndermedi.'
                                '${names.isEmpty ? '' : '\nGelen: $names'}',
                      textAlign: TextAlign.center,
                      style: t.rowSub,
                    ),
                  );
                }
                return Column(
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _value(t, 'Mesafe', trip.distanceKm, 'km'),
                          _value(t, 'Ortalama hız', trip.avgSpeedKmh, 'km/sa'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _value(
                            t,
                            'Ortalama tüketim',
                            trip.avgConsumptionRaw,
                            'kWh/100 km',
                          ),
                          _durationValue(t, trip.duration),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _value(AppTokens t, String label, double? v, String unit) => Expanded(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.topLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.body),
          const SizedBox(height: 4),
          Text(
            v == null ? '—' : fmtNum(v),
            style: t.rowTitle.copyWith(fontSize: 21),
          ),
          Text(unit, style: t.rowSub),
        ],
      ),
    ),
  );

  Widget _durationValue(AppTokens t, Duration? duration) {
    String value = '—';
    if (duration != null) {
      final hours = duration.inHours;
      final minutes = duration.inMinutes.remainder(60);
      final seconds = duration.inSeconds.remainder(60);
      value = hours > 0
          ? '$hours sa ${minutes.toString().padLeft(2, '0')} dk'
          : duration.inMinutes > 0
              ? '$minutes dk'
              : '$seconds sn';
    }
    return Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Süre', style: t.body),
            const SizedBox(height: 4),
            Text(value, style: t.rowTitle.copyWith(fontSize: 21)),
            Text('Toplam süre', style: t.rowSub),
          ],
        ),
      ),
    );
  }
}
