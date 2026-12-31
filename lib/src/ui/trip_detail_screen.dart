/// "Yolculuk detayları": açık renkli tam ekran.
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/drive_models.dart';
import '../theme/app_theme.dart';
import 'drive_format.dart';
import 'drive_log_providers.dart';
import 'drive_log_screen.dart' show DriveDetailExtras;
import 'ui_providers.dart';
import 'ui_utils.dart';

const _ink = Color(0xFF121722);
const _grey = Color(0xFF7B8290);
const _accent = Color(0xFF0070D8);

const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.journey});

  final DriveJourney journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Araç veya dönem değişirse eski detay açık kalmaz.
    void close() => Navigator.of(context).maybePop();
    ref.listen(selectedVehicleProvider, (_, _) => close());
    ref.listen(driveQueryProvider, (_, _) => close());

    final value = ref.watch(driveDetailProvider(journey));
    // Yalnızca bu ekran açık renklidir.
    return Theme(
      data: AppTheme.light(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          key: const Key('drive_detail_sheet'),
          backgroundColor: const Color(0xFFEDF1F8),
          appBar: AppBar(
            backgroundColor: const Color(0xFFFAFBFD),
            foregroundColor: _ink,
            surfaceTintColor: Colors.transparent,
            centerTitle: true,
            title: const Text(
              'Yolculuk detayları',
              style: TextStyle(fontSize: 19, color: _ink),
            ),
          ),
          body: SafeArea(
            top: false,
            child: AsyncBody<DriveDetail>(
              value: value,
              onRetry: () => ref.invalidate(driveDetailProvider(journey)),
              builder: (context, d) => _Body(journey: journey, detail: d),
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.journey, required this.detail});

  final DriveJourney journey;
  final DriveDetail detail;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final d = detail;
    final j = journey;
    final start = j.startedAt ?? d.startedAt;
    final end = j.endedAt ?? d.endedAt;
    final elapsed = start != null && end != null
        ? end.difference(start).inMinutes.toDouble()
        : d.durationMin;
    final bold = t.rowTitle.copyWith(color: _ink, fontSize: 17);
    final plain = t.body.copyWith(color: _ink, fontSize: 15);
    final muted = plain.copyWith(color: _grey);
    final big = bold.copyWith(fontSize: 26, fontWeight: FontWeight.w700);
    final score = d.economyScore;

    Widget place(DrivePlace p, DateTime? at, CrossAxisAlignment align) =>
        SizedBox(
          width: 100,
          child: Column(
            crossAxisAlignment: align,
            children: [
              Text(p.city ?? '—', style: bold),
              Text(p.district ?? '', style: muted),
              Text(at == null ? '—' : fmtClockHm(at), style: plain),
            ],
          ),
        );

    Widget stat(IconData icon, String label, double? v, String unit) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _accent, size: 26),
        const SizedBox(height: 6),
        Text(label, style: bold.copyWith(fontSize: 16)),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: v == null ? '—' : fmtNum(v, digits: 1),
                style: big,
              ),
              TextSpan(text: ' $unit', style: plain),
            ],
          ),
        ),
      ],
    );

    Widget card(String title, IconData icon, Color c, String v, String sub) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBFD),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD9DEE8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, style: plain),
                const SizedBox(height: 8),
                Icon(icon, color: c, size: 30),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(v, style: big.copyWith(fontSize: 23)),
                ),
                Text(sub, style: muted),
              ],
            ),
          ),
        );

    final driving = d.durationMin?.round();
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFD3EFFA), Color(0xFFFBFDFF)],
            ),
          ),
          padding: const EdgeInsets.only(top: 16, bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      start == null
                          ? '—'
                          : '${start.day} ${_months[start.month - 1]} '
                                '${start.year}',
                      style: big.copyWith(fontSize: 30),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        place(j.start, start, CrossAxisAlignment.start),
                        Expanded(
                          child: Column(
                            children: [
                              Text(fmtMinutesOrDash(elapsed), style: plain),
                              const SizedBox(
                                height: 14,
                                width: double.infinity,
                                child: CustomPaint(painter: _Dashed()),
                              ),
                            ],
                          ),
                        ),
                        place(j.end, end, CrossAxisAlignment.end),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 160,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                CupertinoIcons.leaf_arrow_circlepath,
                                color: _accent,
                                size: 26,
                              ),
                              const SizedBox(height: 6),
                              Text('Ekonomi Puanı', style: bold),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: ((score ?? 0) / 100).clamp(0.0, 1.0),
                                minHeight: 9,
                                borderRadius: BorderRadius.circular(5),
                                color: const Color(0xFF2FB35A),
                                backgroundColor: const Color(0xFFC3DAE2),
                              ),
                              const SizedBox(height: 8),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: fmtScoreOrDash(score),
                                      style: big,
                                    ),
                                    TextSpan(text: '  /100 puan', style: plain),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Icon(
                                CupertinoIcons.thermometer,
                                color: _ink,
                                size: 28,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Varıştaki\nsıcaklık',
                                textAlign: TextAlign.right,
                                style: bold,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                fmtTempOrDash(d.outsideTempEndC),
                                style: plain.copyWith(fontSize: 17),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Stack(
                children: [
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: MediaQuery.sizeOf(context).width * .58,
                    child: Image.asset(
                      'assets/cars/suv_on.png',
                      fit: BoxFit.contain,
                      alignment: Alignment.centerRight,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        stat(Icons.route, 'Mesafe', d.distanceKm, 'km'),
                        const SizedBox(height: 18),
                        stat(
                          CupertinoIcons.speedometer,
                          'Ortalama hız',
                          d.avgSpeedKmh,
                          'km/sa',
                        ),
                        const SizedBox(height: 18),
                        const Icon(
                          CupertinoIcons.stopwatch,
                          color: _accent,
                          size: 26,
                        ),
                        const SizedBox(height: 6),
                        Text('Sürüş süresi', style: bold),
                        const SizedBox(height: 6),
                        Text(fmtMinutesOrDash(driving?.toDouble()), style: big),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: stat(
                        CupertinoIcons.bolt,
                        'Ortalama tüketim',
                        d.avgKwhPer100Km,
                        'kWh/100 km',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: stat(
                        CupertinoIcons.bolt_circle,
                        'Toplam tüketim',
                        d.energyKwh,
                        'kWh',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              card(
                'Klima',
                CupertinoIcons.snow,
                _accent,
                acUsageLabel(d.acUsage),
                'kullanım oranı',
              ),
              const SizedBox(width: 14),
              card(
                'Tercih edilen mod',
                CupertinoIcons.gauge,
                const Color(0xFF2FB35A),
                driveModeLabel(d.driveModeProfile),
                fmtPctOrDash(d.preferredModeRatePct),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Diğer bilgiler', style: bold),
              gap12,
              DriveDetailExtras(detail: d),
            ],
          ),
        ),
      ],
    );
  }
}

class _Dashed extends CustomPainter {
  const _Dashed();

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final p = Paint()
      ..color = _accent
      ..strokeWidth = 2.5;
    for (var x = 8.0; x < size.width - 8; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(x + 5, y), p);
    }
    canvas.drawCircle(Offset(6, y), 5, p);
    canvas.drawCircle(Offset(size.width - 6, y), 5, p);
  }

  @override
  bool shouldRepaint(_Dashed old) => false;
}
