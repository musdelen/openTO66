/// Araç sekmesindeki ek bilgiler kartı ve "Ham veri" ekranı.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_providers.dart';
import '../cloud/models.dart';
import '../core/app_config.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import 'drive_format.dart';
import 'drive_log_providers.dart';
import 'ui_providers.dart';
import 'ui_utils.dart';

/// Lastikler, yazılım sürümü, son yolculuk, skor ve son şarj.
class VehicleExtrasCard extends ConsumerWidget {
  const VehicleExtrasCard({super.key, required this.summary});

  final VehicleSummary? summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final insights = ref.watch(driveInsightsProvider).valueOrNull;
    final journey = insights?.lastJourney;
    final charge = insights?.lastCharge;
    final score = insights?.thisMonth.economyScore;

    String tire(TirePosition p) =>
        fmtUnit(summary?.tires[p]?.pressure, digits: 1);

    final currency = charge?.currency;
    final price = charge?.totalPrice;
    final money = price == null
        ? '—'
        : '${fmtNum(price, digits: 2)} '
              '${currency == null || currency == 'TRY' ? '₺' : currency}';

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(label, style: t.rowSub),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value, textAlign: TextAlign.right, style: t.rowTitle),
          ),
        ],
      ),
    );

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row('Lastik sol ön', tire(TirePosition.frontLeft)),
          row('Lastik sağ ön', tire(TirePosition.frontRight)),
          row('Lastik sol arka', tire(TirePosition.rearLeft)),
          row('Lastik sağ arka', tire(TirePosition.rearRight)),
          row('Yazılım sürümü', summary?.softwareVersion ?? '—'),
          row(
            'Son yolculuk',
            '${fmtKmOrDash(journey?.distanceKm)} · '
                '${fmtConsumptionOrDash(journey?.avgKwhPer100Km)}',
          ),
          row('Ekonomi skoru (bu ay)', score == null ? '—' : fmtNum(score)),
          row('Son şarj', '$money · ${fmtKwhOrDash(charge?.totalKwhAdded)}'),
          CupertinoButton(
            key: const Key('raw_data_button'),
            padding: const EdgeInsets.only(top: 6),
            onPressed: () => Navigator.of(context, rootNavigator: true).push(
              CupertinoPageRoute<void>(builder: (_) => const RawDataScreen()),
            ),
            child: const Text('Ham veri'),
          ),
        ],
      ),
    );
  }
}

/// Sunucunun araç için gönderdiği bütün alanlar.
final rawVehicleDataProvider =
    FutureProvider.autoDispose<List<(String, String)>>((ref) async {
      final entry = ref.watch(selectedVehicleProvider);
      if (entry == null) throw StateError('Önce bir araç seçin.');
      final json = await ref
          .read(apiClientProvider)
          .getJson(
            ApiHosts.vehicle,
            ApiPaths.vehicleInfo,
            query: {'vin': entry.vin},
          );
      final rows = <(String, String)>[];
      _flatten(json, '', rows);
      return rows;
    });

final _private = RegExp(
  r'plate|latitude|longitude|coordinate|location|address|mail|phone|msisdn|'
  r'owner|user|name|serial|imei|iccid|imsi|uuid|(^|\.)vin|vin(number)?($|\.)|'
  r'(^|\.)id($|\.)',
  caseSensitive: false,
);
final _vinValue = RegExp(r'^[A-HJ-NPR-Z0-9]{17}$');

void _flatten(Object? v, String path, List<(String, String)> out) {
  if (v is Map) {
    for (final e in v.entries) {
      _flatten(e.value, path.isEmpty ? '${e.key}' : '$path.${e.key}', out);
    }
  } else if (v is List) {
    for (var i = 0; i < v.length; i++) {
      _flatten(v[i], '$path.$i', out);
    }
  } else {
    final text = '$v';
    final hide = _private.hasMatch(path) || _vinValue.hasMatch(text);
    out.add((path, hide ? '•••' : text));
  }
}

class RawDataScreen extends ConsumerStatefulWidget {
  const RawDataScreen({super.key});

  @override
  ConsumerState<RawDataScreen> createState() => _RawDataScreenState();
}

class _RawDataScreenState extends ConsumerState<RawDataScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final data = ref.watch(rawVehicleDataProvider);
    final q = _query.toLowerCase();
    final rows = [
      for (final r in data.valueOrNull ?? const <(String, String)>[])
        if (r.$1.toLowerCase().contains(q)) r,
    ];

    return ScreenScaffold(
      title: 'Ham veri',
      onRefresh: () => ref.refresh(rawVehicleDataProvider.future),
      children: [
        CupertinoSearchTextField(
          placeholder: 'Ara (ör. signal)',
          style: t.body,
          onChanged: (s) => setState(() => _query = s),
        ),
        const SizedBox(height: 12),
        if (data.hasError)
          Text(friendlyError(data.error!), style: t.body)
        else if (data.isLoading && rows.isEmpty)
          const CupertinoActivityIndicator()
        else
          Text('${rows.length} alan', style: t.rowSub),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.$1, style: t.rowSub),
                Text(r.$2, style: t.body),
              ],
            ),
          ),
      ],
    );
  }
}
