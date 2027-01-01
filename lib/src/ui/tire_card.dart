/// Araç sekmesindeki lastik basıncı kartı (psi). Dokununca ayrıntı açılır.
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../cloud/models.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import 'ui_utils.dart';
import 'vehicle_info.dart';

/// Bu değerin altı "Düşük" sayılır. Uygulamanın eşiğidir, aracın uyarısı değil.
const double _lowPsi = 32;

double? _psi(UnitValue? v) {
  if (v == null) return null;
  final unit = v.unit.toLowerCase();
  if (unit.contains('bar')) return v.value * 14.5038;
  if (unit.contains('kpa')) return v.value * 0.145038;
  if (unit.contains('psi')) return v.value;
  return null;
}

class TireCard extends StatelessWidget {
  const TireCard({super.key, required this.summary});

  final VehicleSummary? summary;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = summary;
    final values = [
      for (final p in TirePosition.values) _psi(s?.tires[p]?.pressure),
    ];
    final low = values.any((v) => v != null && v < _lowPsi);
    final complete = values.every((v) => v != null);
    final (status, color) = low
        ? ('Düşük', t.orange)
        : complete
        ? ('Uygun', t.blue)
        : ('—', t.label2);
    final line = BorderSide(color: t.label3, width: 1.5);

    Widget cell(int i, String name, {required bool top, required bool left}) {
      final v = values[i];
      final label = Text(name, style: t.rowSub);
      final value = Text(
        v == null ? '—' : fmtNum(v, digits: 1),
        style: t.rowTitle.copyWith(
          fontSize: 23,
          color: v != null && v < _lowPsi ? t.orange : t.label,
        ),
      );
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            border: Border(
              right: left ? line : BorderSide.none,
              bottom: top ? line : BorderSide.none,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(children: top ? [label, value] : [value, label]),
          ),
        ),
      );
    }

    return GestureDetector(
      key: const Key('tile_tires'),
      behavior: HitTestBehavior.opaque,
      onTap: s == null ? null : () => showTiresSheet(context, s),
      child: GlassCard(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(CupertinoIcons.asterisk_circle, size: 28, color: t.blue),
                  const SizedBox(height: 8),
                  Text(
                    'Lastik\nBasıncı (psi)',
                    style: t.body.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    status,
                    style: t.rowTitle.copyWith(fontSize: 21, color: color),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 5,
              child: Column(
                children: [
                  Row(
                    children: [
                      cell(0, 'Sol Ön', top: true, left: true),
                      cell(1, 'Sağ Ön', top: true, left: false),
                    ],
                  ),
                  Row(
                    children: [
                      cell(2, 'Sol Arka', top: false, left: true),
                      cell(3, 'Sağ Arka', top: false, left: false),
                    ],
                  ),
                ],
              ),
            ),
            Icon(CupertinoIcons.chevron_right, size: 16, color: t.label2),
          ],
        ),
      ),
    );
  }
}
