/// Aracın konumu: küçük sokak haritası, il/ilçe, güncelleme saati ve yenile.
///
/// Harita ve il/ilçe adı OpenStreetMap sunucusundan istenir; konum saklanmaz.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../charging/charge_format.dart';
import '../cloud/cloud_providers.dart';
import '../cloud/models.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import 'car_finder.dart';
import 'ui_providers.dart';

final carPointProvider = FutureProvider.autoDispose<RoutePoint?>((ref) {
  final entry = ref.watch(selectedVehicleProvider);
  if (entry == null) throw StateError('Önce bir araç seçin.');
  return ref.read(vehicleServiceProvider).fetchLocationPoint(entry);
});

/// "İl, İlçe". Konum yaklaşık 100 m'ye yuvarlanarak sorulur.
final carPlaceProvider = FutureProvider.autoDispose<String?>((ref) async {
  final point = await ref.watch(carPointProvider.future);
  if (point == null) return null;
  try {
    final response = await http
        .get(
          Uri.https('nominatim.openstreetmap.org', '/reverse', {
            'format': 'jsonv2',
            'lat': point.latitude.toStringAsFixed(3),
            'lon': point.longitude.toStringAsFixed(3),
            'zoom': '12',
            'accept-language': 'tr',
          }),
          headers: const {
            'User-Agent': 'opento66-kisisel (dev.opento66.app)',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) return null;
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Map) return null;
    final address = body['address'];
    if (address is! Map) return null;
    String? first(List<String> keys) {
      for (final k in keys) {
        final v = address[k];
        if (v is String && v.isNotEmpty) return v;
      }
      return null;
    }

    final city = first(['province', 'state', 'city']);
    final district = first([
      'town',
      'county',
      'city_district',
      'district',
      'municipality',
      'suburb',
    ]);
    final parts = [?city, if (district != city) ?district];
    return parts.isEmpty ? null : parts.join(', ');
  } on Exception {
    return null;
  }
});

class CarMapCard extends ConsumerWidget {
  const CarMapCard({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await ref.read(findCarProvider)();
    if (error != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final async = ref.watch(carPointProvider);
    final point = async.valueOrNull;
    final place = ref.watch(carPlaceProvider).valueOrNull;
    final summary = ref.watch(vehicleSummaryProvider);
    final s = summary.valueOrNull;
    final when = DateTime.tryParse(s?.lastSyncAt ?? '') ?? s?.fetchedAt;
    const blue = Color(0xFF4696FF);

    final title =
        place ??
        (point != null
            ? 'Aracımı bul'
            : async.isLoading
            ? 'Konum alınıyor…'
            : 'Konum alınamıyor');

    return GestureDetector(
      key: const Key('tile_find_car'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _open(context, ref),
      child: GlassCard(
        child: SizedBox(
          height: 112,
          child: Row(
            children: [
              SizedBox(
                width: 118,
                height: 112,
                child: point == null
                    ? const Icon(Icons.map_outlined, size: 40, color: blue)
                    : ClipRect(
                        child: _StreetMap(
                          lat: point.latitude,
                          lon: point.longitude,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const ImageIcon(
                          AssetImage('assets/cars/simge_igne.png'),
                          size: 16,
                          color: blue,
                        ),
                        const SizedBox(width: 5),
                        Text('Konum', style: t.rowSub),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.rowTitle.copyWith(fontSize: 16),
                    ),
                    if (when != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Son güncelleme: ${fmtDayTime(when, now: DateTime.now())}',
                        maxLines: 2,
                        style: t.rowSub.copyWith(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: IconButton(
                  key: const Key('location_refresh'),
                  tooltip: 'Yenile',
                  onPressed: summary.isLoading ? null : () => onRefresh(),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF0E2246),
                    side: const BorderSide(color: Color(0xFF3C6EB4)),
                  ),
                  icon: const Icon(Icons.sync, color: blue),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aracı ortada gösteren, hareketsiz sokak haritası.
class _StreetMap extends StatelessWidget {
  const _StreetMap({required this.lat, required this.lon});

  final double lat;
  final double lon;

  static const _zoom = 16;
  static const _tile = 256.0;

  /// Açık renkli haritayı koyu laciverte çevirir (parlaklık ters yüz edilir).
  static const _night = ColorFilter.matrix(<double>[
    -.170, -.572, -.058, 0, 214, //
    -.181, -.608, -.061, 0, 237, //
    -.202, -.679, -.069, 0, 284, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const n = 1 << _zoom;
      final rad = lat * math.pi / 180;
      final x = (lon + 180) / 360 * n * _tile;
      final y =
          (1 - math.log(math.tan(rad) + 1 / math.cos(rad)) / math.pi) /
          2 *
          n *
          _tile;
      final left = x - c.maxWidth / 2;
      final top = y - c.maxHeight / 2;
      return Stack(
        children: [
          Positioned.fill(child: Container(color: const Color(0xFF172238))),
          for (
            var i = (left / _tile).floor();
            i <= ((left + c.maxWidth) / _tile).floor();
            i++
          )
            for (
              var j = (top / _tile).floor();
              j <= ((top + c.maxHeight) / _tile).floor();
              j++
            )
              Positioned(
                left: i * _tile - left,
                top: j * _tile - top,
                width: _tile,
                height: _tile,
                child: ColorFiltered(
                  colorFilter: _night,
                  child: Image.network(
                    'https://tile.openstreetmap.org/$_zoom/$i/$j.png',
                    headers: const {
                      'User-Agent': 'opento66-kisisel (dev.opento66.app)',
                    },
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
          // Araç tam ortada.
          Positioned(
            left: c.maxWidth / 2 - 16,
            top: c.maxHeight / 2 - 16,
            child: const Icon(
              Icons.navigation,
              size: 32,
              color: Color(0xFF2F6BFF),
              shadows: [Shadow(color: Colors.white, blurRadius: 6)],
            ),
          ),
          const Positioned(
            right: 4,
            bottom: 2,
            child: Text(
              '© OpenStreetMap',
              style: TextStyle(fontSize: 8, color: Color(0xFFC8D4EB)),
            ),
          ),
        ],
      );
    },
  );
}
