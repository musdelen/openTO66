/// "Araç verileri" ekranı: sunucunun gönderdiği alanlar (özel olanlar gizli).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/cloud_providers.dart';
import '../core/app_config.dart';
import '../theme/app_theme.dart';
import 'ui_providers.dart';
import 'ui_utils.dart';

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
      title: 'Araç verileri',
      onRefresh: () => ref.refresh(rawVehicleDataProvider.future),
      children: [
        CupertinoSearchTextField(
          placeholder: 'Ara (ör. data, internet, paket)',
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
