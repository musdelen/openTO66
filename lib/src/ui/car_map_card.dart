/// Aracın son konumunu sokak haritasında gösteren büyük "Aracımı bul" kartı.
///
/// Harita parçaları OpenStreetMap sunucusundan istenir; konum saklanmaz.
library;

import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

class CarMapCard extends ConsumerWidget {
  const CarMapCard({super.key});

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

    return GestureDetector(
      key: const Key('tile_find_car'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _open(context, ref),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  CupertinoIcons.location_fill,
                  size: 20,
                  color: Color(0xFF16BFC4),
                ),
                const SizedBox(width: 8),
                Text('Aracımı bul', style: t.body.copyWith(fontSize: 18)),
                const Spacer(),
                Text('Haritada aç', style: t.rowSub),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 120,
                child: point == null
                    ? Center(
                        child: Text(
                          async.isLoading
                              ? 'Konum alınıyor…'
                              : 'Aracın konumu alınamıyor.',
                          style: t.rowSub,
                        ),
                      )
                    : _StreetMap(lat: point.latitude, lon: point.longitude),
              ),
            ),
          ],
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
          Positioned.fill(child: Container(color: const Color(0xFFE8E6E1))),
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
                child: Image.network(
                  'https://tile.openstreetmap.org/$_zoom/$i/$j.png',
                  headers: const {
                    'User-Agent': 'opento66-kisisel (dev.opento66.app)',
                  },
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
          // İğnenin ucu tam ortaya gelir.
          Positioned(
            left: c.maxWidth / 2 - 22,
            top: c.maxHeight / 2 - 42,
            child: const Icon(
              Icons.location_on,
              size: 44,
              color: Color(0xFFE5342B),
            ),
          ),
          const Positioned(
            right: 4,
            bottom: 2,
            child: Text(
              '© OpenStreetMap',
              style: TextStyle(fontSize: 10, color: Color(0xFF333333)),
            ),
          ),
        ],
      );
    },
  );
}
