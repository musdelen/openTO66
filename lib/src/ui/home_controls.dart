/// Ana ekran kumandası: bağlantı hapı, tek dokunuşluk komutlar, klima kartı ve
/// küçük bilgi kutuları.
///
/// Komutlar menüye girmeden çalışır: bağlı değilse önce bağlanılır. Eşleştirme
/// gerekirse kod, kurulum gerekirse yönlendirme alt sayfada açılır.
library;

import 'dart:async';

import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cloud/models.dart';
import '../core/app_config.dart';
import '../router/app_router.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import '../widgets/glass_circle_button.dart';
import '../widgets/grouped_list.dart';
import '../widgets/hold_bar.dart';
import '../widgets/pairing_code_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/symbol_icons.dart';
import 'car_finder.dart';
import 'car_pose.dart';
import 'climate_control.dart';
import 'quick_command.dart';
import 'ui_providers.dart';
import 'ui_utils.dart';
import 'vehicle_link.dart';

/// Sağ üstteki bağlantı hapı. Bağlı değilken bağlanır, bağlıyken Dijital
/// anahtar ekranını açar.
class LinkPill extends ConsumerWidget {
  const LinkPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final link = ref.watch(vehicleLinkProvider);
    final (String text, Color color) = link.connected
        ? ('Bağlı', t.green)
        : link.busy
        ? ('Bağlanıyor', t.orange)
        : ('Bağlan', t.blue);
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('link_pill'),
        behavior: HitTestBehavior.opaque,
        onTap: link.busy
            ? null
            : () {
                if (link.connected) {
                  context.push(AppRoutes.smartAccess);
                } else {
                  HapticFeedback.selectionClick();
                  ref.read(quickCommandProvider.notifier).connect();
                }
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (link.busy)
                CupertinoActivityIndicator(radius: 7, color: color)
              else
                Icon(CupertinoIcons.bluetooth, size: 14, color: color),
              const SizedBox(width: 6),
              Text(text, style: t.pillLabel.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kilit · Bagaj · Klima (basılı tutunca çalışır). Bağlıyken "Aracı çalıştır".
class ControlPanel extends ConsumerWidget {
  const ControlPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final quick = ref.watch(quickCommandProvider);
    final pose = ref.watch(carPoseProvider);
    final climate = ref.watch(climateControlProvider);
    final phase = ref.watch(vehicleLinkProvider.select((l) => l.phase));
    final connected = phase == VehicleLinkPhase.connected;
    final visible = TickerMode.valuesOf(context).enabled;

    ref.listen(quickCommandProvider, (a, b) {
      if ((a?.setupId ?? 0) < b.setupId) unawaited(_showSetupSheet(context));
    });
    ref.listen(vehicleLinkProvider.select((l) => l.phase), (_, p) {
      // Yalnızca ana ekran üstteyken; diğer ekranlar kodu kendisi gösterir.
      if (p == VehicleLinkPhase.pairing && visible) {
        unawaited(_showPairingSheet(context));
      }
    });

    void send(int command) {
      HapticFeedback.mediumImpact();
      ref.read(quickCommandProvider.notifier).send(command);
    }

    final trunk = pose.trunkOpen ? CarCommand.etgClose : CarCommand.etgOpen;
    final progress = switch (phase) {
      _ when !quick.busy => null,
      VehicleLinkPhase.searching => 'Araç aranıyor…',
      VehicleLinkPhase.pairing => 'Eşleştirme bekleniyor…',
      VehicleLinkPhase.connecting => 'Araca bağlanılıyor…',
      _ => quick.command == null ? null : 'Araca iletiliyor…',
    };

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ControlButton(
                key: const Key('control_lock'),
                symbol: (c) => Icon(CupertinoIcons.lock, size: 32, color: c),
                label: 'Kilitle',
                subtitle: 'Basılı tut',
                active: pose.locked == true,
                activeColor: _cyan,
                busy: quick.running(CarCommand.doorClose),
                onLongPress: quick.busy ? null : () => send(CarCommand.doorClose),
              ),
              const SizedBox(width: 8),
              _ControlButton(
                key: const Key('control_unlock'),
                symbol: (c) => Icon(CupertinoIcons.lock_open, size: 32, color: c),
                label: 'Kilidi Aç',
                subtitle: 'Basılı tut',
                active: pose.locked == false,
                activeColor: _amber,
                faded: pose.locked != true,
                busy: quick.running(CarCommand.doorOpen),
                onLongPress: quick.busy || pose.locked != true
                    ? null
                    : () => send(CarCommand.doorOpen),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _ControlButton(
                key: const Key('control_trunk'),
                symbol: (c) => CarSideSymbol(open: pose.trunkOpen, color: c),
                label: 'Bagaj',
                subtitle: pose.trunkOpen ? 'Açık · basılı tut' : 'Kapalı · basılı tut',
                active: pose.trunkOpen,
                activeColor: _amber,
                busy: quick.running(trunk),
                onLongPress: quick.busy ? null : () => send(trunk),
              ),
              const SizedBox(width: 8),
              _ControlButton(
                key: const Key('control_climate'),
                symbol: (c) => FanSymbol(on: climate.on, color: c),
                label: 'Klima',
                subtitle: climate.on
                    ? 'Açık · ${climate.target.round()}°'
                    : '${climate.target.round()}° · sıcaklık ayarı',
                faded: climate.reported == null && climate.requested == null,
                active: climate.on,
                activeColor: _cyan,
                busy: climate.sending,
                onTap: () => context.push(AppRoutes.climate),
                onLongPress: climate.sending
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        ref.read(climateControlProvider.notifier).toggle();
                      },
              ),
            ],
          ),
          if (progress != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
              child: Row(
                key: const Key('control_progress'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      progress,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.rowSub,
                    ),
                  ),
                  if (!connected) ...[
                    const SizedBox(width: 10),
                    GestureDetector(
                      key: const Key('control_cancel'),
                      behavior: HitTestBehavior.opaque,
                      onTap: ref.read(vehicleLinkProvider.notifier).disconnect,
                      child: Text(
                        'Vazgeç',
                        style: t.rowSub.copyWith(
                          color: t.blue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            )
          else if (quick.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
              child: Text(
                quick.error!,
                key: const Key('control_error'),
                textAlign: TextAlign.center,
                style: t.note.copyWith(color: t.red),
              ),
            ),
          if (connected) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: HoldBar(
                key: const Key('control_start'),
                running: quick.running(CarCommand.carStart),
                started: pose.started,
                onHeld: quick.busy ? null : () => send(CarCommand.carStart),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _amber = Color(0xFFFF8A00);
const _cyan = Color(0xFF00BCE8);const _amber = Color(0xFFFF8A00);
const _cyan = Color(0xFF00BCE8);

class _ControlButton extends StatefulWidget {
  const _ControlButton({
    super.key,
    required this.symbol,
    required this.label,
    required this.subtitle,
    required this.active,
    required this.activeColor,
    required this.busy,
    required this.onLongPress,
    this.onTap,
    this.faded = false,
  });

  final Widget Function(Color color) symbol;
  final String label;
  final String subtitle;
  final bool active;
  final Color activeColor;
  final bool busy;
  final bool faded;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<_ControlButton> createState() => _ControlButtonState();
}

class _ControlButtonState extends State<_ControlButton> {
  bool _down = false;

  void _press(bool down) {
    if (mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final w = widget;
    final fg = w.active ? Colors.white : t.label;
    return Expanded(
      child: Semantics(
        button: true,
        label: '${w.label}, ${w.subtitle}',
        onTap: w.onTap,
        onLongPress: w.onLongPress,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onLongPressEnd: (_) => _press(false),
          onTap: w.onTap,
          onLongPress: w.onLongPress,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: w.faded && !w.busy ? .62 : 1,
            child: AnimatedScale(
              scale: _down ? .98 : 1,
              duration: const Duration(milliseconds: 120),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 112,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: w.active
                        ? [
                            w.activeColor.withValues(alpha: .28),
                            const Color(0xFF101D35),
                          ]
                        : const [
                            Color(0xFF172943),
                            Color(0xFF0D192D),
                          ],
                  ),
                  border: Border.all(
                    color: w.active
                        ? w.activeColor.withValues(alpha: .8)
                        : t.buttonStroke,
                    width: 1,
                  ),
                  boxShadow: w.active
                      ? [
                          BoxShadow(
                            color: w.activeColor.withValues(alpha: .22),
                            blurRadius: 16,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: w.active
                            ? w.activeColor.withValues(alpha: .18)
                            : const Color(0xFF0B1930),
                        border: Border.all(
                          color: w.active
                              ? w.activeColor.withValues(alpha: .75)
                              : t.buttonStroke,
                          width: 1.4,
                        ),
                      ),
                      child: w.busy
                          ? CupertinoActivityIndicator(radius: 13, color: fg)
                          : w.symbol(fg),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            w.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.rowTitle.copyWith(
                              color: t.label,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            w.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.rowSub.copyWith(fontSize: 12),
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

/// İç/dış sıcaklık ve hedef ayarı. Klima açıkken değişiklik kendiliğinden
/// uygulanır; kapalıyken yalnızca bir sonraki açılışın hedefidir.
class ClimateCard extends ConsumerWidget {
  const ClimateCard({super.key, required this.inside, required this.outside});

  final UnitValue? inside;
  final UnitValue? outside;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final c = ref.watch(climateControlProvider);
    final ctrl = ref.read(climateControlProvider.notifier);
    String deg(UnitValue? v) => v == null ? '—' : '${fmtNum(v.value)}°';
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              key: const Key('climate_card'),
              behavior: HitTestBehavior.opaque,
              onTap: () => context.push(AppRoutes.climate),
              child: Row(
                children: [
                  const RowIconBox(
                    icon: CupertinoIcons.wind,
                    color: RowIconColors.climate,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Klima · ${c.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.rowTitle,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'İç ${deg(inside)} · Dış ${deg(outside)}',
                          maxLines: 1,
                          style: t.rowSub,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          GlassCircleButton(
            key: const Key('home_temp_minus'),
            icon: CupertinoIcons.minus,
            size: 38,
            iconSize: 16,
            semanticLabel: 'Sıcaklığı azalt',
            onPressed: c.target > RouteShareConfig.minTempC
                ? () => ctrl.nudge(-1)
                : null,
          ),
          SizedBox(
            width: 50,
            child: Text(
              '${c.target.round()}°',
              key: const Key('home_temp_target'),
              textAlign: TextAlign.center,
              style: t.inOutValue,
            ),
          ),
          GlassCircleButton(
            key: const Key('home_temp_plus'),
            icon: CupertinoIcons.plus,
            size: 38,
            iconSize: 16,
            semanticLabel: 'Sıcaklığı artır',
            onPressed: c.target < RouteShareConfig.maxTempC
                ? () => ctrl.nudge(1)
                : null,
          ),
        ],
      ),
    );
  }
}

/// Dokunulabilir küçük bilgi kutusu.
class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.loading = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: loading ? null : onTap,
        child: GlassCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              if (loading)
                const SizedBox(
                  width: 30,
                  height: 30,
                  child: Center(child: CupertinoActivityIndicator(radius: 10)),
                )
              else
                RowIconBox(icon: icon, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.rowTitle,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.rowSub,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Aracımı bul": telefonun harita uygulamasını aracın son konumunda açar.
class FindCarTile extends ConsumerStatefulWidget {
  const FindCarTile({super.key});

  @override
  ConsumerState<FindCarTile> createState() => _FindCarTileState();
}

class _FindCarTileState extends ConsumerState<FindCarTile> {
  bool _loading = false;

  Future<void> _open() async {
    setState(() => _loading = true);
    final error = await ref.read(findCarProvider)();
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) => InfoTile(
    key: const Key('tile_find_car'),
    icon: CupertinoIcons.location_fill,
    color: RowIconColors.location,
    title: 'Aracımı bul',
    subtitle: 'Haritada aç',
    loading: _loading,
    onTap: _open,
  );
}

// ---- alt sayfalar -----------------------------------------------------------

Future<void> _sheet(
  BuildContext context,
  Widget child, {
  bool dismissible = true,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isDismissible: dismissible,
  enableDrag: dismissible,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  barrierColor: const Color(0x61000000),
  builder: (ctx) => DecoratedBox(
    decoration: BoxDecoration(
      color: ctx.tokens.sheet.withValues(alpha: 1),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
        child: child,
      ),
    ),
  ),
);

Future<void> _showPairingSheet(BuildContext context) =>
    _sheet(context, const _PairingSheet(), dismissible: false);

/// Eşleştirme sürerken kodu gösterir; aşama bitince kendisi kapanır.
class _PairingSheet extends ConsumerWidget {
  const _PairingSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void closeUnlessPairing(VehicleLinkPhase p) {
      // Kapanma animasyonu sürerken gelen ikinci değişiklik alttaki ekranı
      // kapatmasın diye yalnızca hâlâ üstteyken kapanır.
      if (p != VehicleLinkPhase.pairing &&
          (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pop();
      }
    }

    final phase = vehicleLinkProvider.select((l) => l.phase);
    ref.listen(phase, (_, p) => closeUnlessPairing(p));
    // Bağlantı, sayfa açılırken tamamlanmış olabilir.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) closeUnlessPairing(ref.read(phase));
    });
    final code = pairingCodeOf(ref.watch(selectedVehicleProvider)?.vin);
    return Column(
      key: const Key('pairing_sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (code != null) PairingCodeCard(code: code, active: true),
        const SizedBox(height: 14),
        Center(
          child: PillButton(
            label: 'Vazgeç',
            filled: false,
            onPressed: ref.read(vehicleLinkProvider.notifier).disconnect,
          ),
        ),
      ],
    );
  }
}

Future<void> _showSetupSheet(BuildContext context) => _sheet(
  context,
  Builder(
    builder: (ctx) {
      final t = ctx.tokens;
      return Column(
        key: const Key('setup_sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Telefonunuz anahtarınız olsun',
            textAlign: TextAlign.center,
            style: t.h3,
          ),
          const SizedBox(height: 6),
          Text(
            'Kilit ve bagajı buradan kullanmak için dijital anahtarı bir kez '
            'kurmanız gerekiyor.',
            textAlign: TextAlign.center,
            style: t.bodySecondary,
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Anahtarı kur',
            icon: CupertinoIcons.lock_shield_fill,
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push(AppRoutes.digitalKey);
            },
          ),
        ],
      );
    },
  ),
);
