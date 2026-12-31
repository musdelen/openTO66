/// Seyahatname sekmesinin üstündeki "Son yaptığınız yolculuk" kartı.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../charging/charging_providers.dart' show clockProvider;
import '../cloud/cloud_providers.dart';
import '../cloud/drive_models.dart';
import '../theme/app_theme.dart';
import 'drive_format.dart';
import 'drive_log_screen.dart' show showDriveDetailSheet;
import 'ui_providers.dart';

/// En son yolculuk: bu ay, yoksa geçen ay (seçili dönemden bağımsız).
final latestJourneyProvider = FutureProvider.autoDispose<DriveJourney?>((
  ref,
) async {
  final entry = ref.watch(selectedVehicleProvider);
  if (entry == null) return null;
  final service = ref.read(driveHistoryServiceProvider);
  const period = DrivePeriod.month;
  var anchor = period.start(ref.read(clockProvider)());
  for (var i = 0; i < 2; i++) {
    final overview = await service.fetchOverview(entry.vin, period, anchor);
    if (overview.journeys.isNotEmpty) return overview.journeys.first;
    anchor = period.shift(anchor, -1);
  }
  return null;
});

class LastTripCard extends ConsumerWidget {
  const LastTripCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final j = ref.watch(latestJourneyProvider).valueOrNull;
    if (j == null) return const SizedBox.shrink();
    final t = context.tokens;
    final white = t.body.copyWith(color: Colors.white);
    final bold = white.copyWith(fontWeight: FontWeight.w700);
    final start = j.startedAt, end = j.endedAt;
    final duration = start != null && end != null
        ? end.difference(start).inMinutes.toDouble()
        : j.durationMin;

    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center, style: t.rowSub),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: bold.copyWith(fontSize: 16)),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        key: const Key('last_trip_card'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showDriveDetailSheet(context, j),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0A5BD8), Color(0xFF052A6E)],
              ),
            ),
            child: CustomPaint(
              painter: _Decoration(),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Son yaptığınız yolculuk',
                      style: bold.copyWith(fontSize: 18),
                    ),
                    if (start != null)
                      Text(fmtDayMonthYear(start), style: white),
                    Text(
                      '${start == null ? '—' : fmtClockHm(start)} - '
                      '${end == null ? '—' : fmtClockHm(end)}'
                      ' • ${fmtMinutesOrDash(duration)}',
                      style: white,
                    ),
                    const SizedBox(height: 62),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            j.start.district ?? j.start.city ?? '—',
                            style: bold,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            j.end.district ?? j.end.city ?? '—',
                            textAlign: TextAlign.right,
                            style: bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xCC06122B),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          stat('Mesafe', fmtKmOrDash(j.distanceKm)),
                          stat('Ortalama hız', fmtSpeedOrDash(j.avgSpeedKmh)),
                          stat(
                            'Ortalama tüketim',
                            fmtConsumptionOrDash(j.avgKwhPer100Km),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Süs amaçlı sokak çizgileri ve rota eğrisi (gerçek güzergâh değildir).
class _Decoration extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final grid = Paint()
      ..color = const Color(0x1FFFFFFF)
      ..strokeWidth = 1;
    for (var x = -h; x < w; x += 34) {
      canvas.drawLine(Offset(x, 0), Offset(x + h * .5, h), grid);
    }
    for (var y = 18.0; y < h; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(w, y - 22), grid);
    }
    final a = Offset(w * .08, h * .56), b = Offset(w * .92, h * .46);
    final route = Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(w * .3, h * .30, w * .6, h * .66, b.dx, b.dy);
    canvas.drawPath(
      route,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF5FE3FF),
    );
    final dot = Paint()..color = Colors.white;
    canvas.drawCircle(a, 5, dot);
    canvas.drawCircle(b, 5, dot);
  }

  @override
  bool shouldRepaint(_Decoration old) => false;
}
