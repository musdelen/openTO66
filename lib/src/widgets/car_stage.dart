/// Araç sahnesi: [CarPainter] çiziminin aracın durumuna göre hareketi.
///
/// Kapılar, bagaj, farlar ve şarj kablosu [CarPose] ile `charging` değerini
/// izler. İlk çizimde duruş hazır gelir; geçiş yalnızca değişimde oynar.
/// Sistemde "hareketi azalt" açıksa geçişler anında olur.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../ui/appearance/car_catalog.dart';
import '../ui/car_pose.dart';
import 'car_painter.dart';

class CarStage extends StatefulWidget {
  const CarStage({
    super.key,
    required this.model,
    required this.color,
    this.pose = const CarPose(),
    this.charging = false,
    this.height,
    this.bleed = 0,
    this.arrival,
    this.side = false,
  });

  /// Verilirse araç uzaktan gelir; değer her değiştiğinde baştan oynar.
  final int? arrival;

  /// Gri SUV için de yandan görseli kullan (ayarlar).
  final bool side;

  final CarModel model;
  final CarColorSpec color;

  /// Kapı, bagaj ve ışık duruşu.
  final CarPose pose;

  /// Şarj görünümü (fiş takılı, enerji akıyor).
  final bool charging;

  /// `null` → genişliğe göre tam boy sahne; verilirse bu yüksekliğe sığar.
  final double? height;

  /// Üst öğenin yatay dolgusu kadar dışarı taşma.
  final double bleed;

  @override
  State<CarStage> createState() => CarStageState();
}

@visibleForTesting
class CarStageState extends State<CarStage> with TickerProviderStateMixin {
  late final _doors = _controller(700);
  late final _trunk = _controller(900);
  late final _charge = _controller(1100);
  late final _light = _controller(420);

  /// Kilitlenip açılınca iki kez yanıp sönme; 1 → bitti.
  late final _flash = _controller(1100)..value = 1;
  late final _flow = _controller(1900);

  /// Sahneye geliş: araç uzaktan sürerek gelir, farlar yanar; 1 → bitti.
  late final _enter = _controller(_totalMs)..value = 1;
  static const _driveMs = 4200;
  static const _totalMs = 4920;
  late final Listenable _all = Listenable.merge([
    _doors,
    _trunk,
    _charge,
    _light,
    _flash,
    _flow,
    _enter,
  ]);

  bool _reduce = false;
  bool _started = false;

  /// SUV fotoğrafla, Sedan çizimle gösterilir.
  bool get _hasPhoto => widget.model == CarModel.suv;

  /// Gri SUV önden çapraz fotoğrafla, diğerleri yandan görselle.
  bool get _front => widget.color.id == 'gri' && !widget.side;

  AnimationController _controller(int ms) => AnimationController(
    vsync: this,
    duration: Duration(milliseconds: ms),
  );

  @visibleForTesting
  double get doorsValue => _doors.value;
  @visibleForTesting
  double get trunkValue => _trunk.value;
  @visibleForTesting
  double get chargeValue => _charge.value;
  @visibleForTesting
  double get lightValue => _light.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _sync(animate: _started && !_reduce);
    if (_reduce) {
      _enter.value = 1;
    } else if (!_started && _hasPhoto && widget.arrival != null) {
      _enter.forward(from: 0);
    }
    _started = true;
  }

  @override
  void didUpdateWidget(CarStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final locked = widget.pose.locked;
    if (!_reduce && locked != null && locked != oldWidget.pose.locked) {
      _flash.forward(from: 0);
    }
    if (!_reduce &&
        _hasPhoto &&
        widget.arrival != null &&
        (oldWidget.arrival != widget.arrival ||
            oldWidget.color.id != widget.color.id ||
            oldWidget.model != widget.model)) {
      _enter.forward(from: 0);
    }
    _sync(animate: !_reduce);
  }

  void _sync({required bool animate}) {
    void go(AnimationController c, bool on) {
      final to = on ? 1.0 : 0.0;
      if (!animate) {
        c.value = to;
      } else if (c.value != to || c.isAnimating) {
        c.animateTo(to, curve: Curves.easeInOutCubic);
      }
    }

    go(_doors, widget.pose.doorsOpen);
    go(_trunk, widget.pose.trunkOpen);
    go(_charge, widget.charging);
    go(_light, widget.pose.started);
    if (_reduce) _flash.value = 1;
    if (widget.charging && !_reduce) {
      if (!_flow.isAnimating) _flow.repeat();
    } else {
      _flow.stop();
    }
  }

  @override
  void dispose() {
    for (final c in [_doors, _trunk, _charge, _light, _flash, _flow, _enter]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _label => [
    '${widget.color.name} ${widget.model.displayName}',
    if (widget.pose.trunkOpen) 'bagaj açık',
    if (widget.pose.doorsOpen) 'kilit açık',
    if (widget.charging) 'şarj oluyor',
  ].join(', ');

  /// Varıştan sonra geçen süreye göre far parlaklığı (yanıp söner, açık kalır).
  static double _lamp(double ms) {
    if (ms < 250) return 0;
    if (ms < 410) return 1;
    if (ms < 570) return 0;
    if (ms < 630) return .5;
    return 1;
  }

  Widget _wheel(
    String asset,
    Offset center,
    double rx,
    double ry,
    double tilt,
    double angle,
  ) => Positioned(
    left: center.dx - 50,
    top: center.dy - 50,
    width: 100,
    height: 100,
    child: Transform.rotate(
      angle: tilt,
      child: Transform.scale(
        scaleX: rx / 50,
        scaleY: ry / 50,
        child: Transform.rotate(
          angle: angle,
          child: Image.asset(asset, fit: BoxFit.fill),
        ),
      ),
    ),
  );

  Widget _photo(double w, double h, double light, Color accent) {
    final ms = _enter.value * _totalMs;
    final p = (ms / _driveMs).clamp(0.0, 1.0);
    final e = 1 - math.pow(1 - p, 2.4).toDouble();
    final lamp = p < 1 ? 0.0 : _lamp(ms - _driveMs);
    final front = _front;
    final bob = math.sin(p * 38) * w * .004 * (1 - p);
    // Burnunun baktığı yöne doğru sürer.
    final offset = front
        ? Offset(-(1 - e) * w * .40, -(1 - e) * w * .36 + bob)
        : Offset(-(1 - e) * w * .70, bob);
    final scale = front ? .082 + .918 * e : .3 + .7 * e;
    final charge =
        _charge.value *
        (widget.charging && !_reduce
            ? 0.6 + 0.4 * math.sin(_flow.value * 2 * math.pi)
            : 1.0);

    Widget photo = Image.asset(
      front
          ? carAssetPath(widget.model, widget.color)
          : 'assets/cars/yan_${widget.color.id}.png',
      width: 800,
      height: 424,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    if (front) {
      photo = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          1.23, 0, 0, 0, -10, //
          0, 1.23, 0, 0, -10, //
          0, 0, 1.23, 0, -10, //
          0, 0, 0, 1, 0, //
        ]),
        child: photo,
      );
    }

    return Opacity(
      key: const Key('car_stage_canvas'),
      opacity: (.6 + p / .5).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: offset,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.bottomCenter,
          child: CustomPaint(
            size: Size(w, h),
            painter: _GlowPainter(
              halo: true,
              charge: charge,
              accent: accent,
            ),
            foregroundPainter: _GlowPainter(light: light, side: !front),
            child: SizedBox(
              width: w,
              height: h,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 800,
                  height: 424,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      photo,
                      if (p < 1 && front) ...[
                        _wheel(
                          'assets/cars/jant_gri_1.png',
                          const Offset(323.4, 320),
                          32.6,
                          64.6,
                          -10 * math.pi / 180,
                          e * 4 * math.pi,
                        ),
                        _wheel(
                          'assets/cars/jant_gri_2.png',
                          const Offset(84, 245.1),
                          15.4,
                          44,
                          -10 * math.pi / 180,
                          e * 4 * math.pi,
                        ),
                      ],
                      if (p < 1 && !front) ...[
                        for (final x in const [154.0, 656.0])
                          _wheel(
                            'assets/cars/jant_yan.png',
                            Offset(x, 320),
                            45,
                            45,
                            0,
                            e * 6 * math.pi,
                          ),
                      ],
                      if (front && lamp < 1)
                        Opacity(
                          opacity: 1 - lamp,
                          child: Image.asset(
                            'assets/cars/suv_gri_far_sonuk.png',
                          ),
                        ),
                      if (lamp > 0)
                        Opacity(
                          opacity: lamp,
                          child: Image.asset(
                            front
                                ? 'assets/cars/suv_gri_far_isik.png'
                                : 'assets/cars/yan_far_isik.png',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, c) {
        var w = c.maxWidth + widget.bleed * 2;
        var h = w / CarPainter.aspect;
        final maxH = widget.height;
        if (maxH != null && h > maxH) {
          h = maxH;
          w = h * CarPainter.aspect;
        }
        return Semantics(
          image: true,
          label: _label,
          child: SizedBox(
            height: h,
            child: OverflowBox(
              minWidth: w,
              maxWidth: w,
              minHeight: h,
              maxHeight: h,
              child: AnimatedBuilder(
                animation: _all,
                builder: (context, _) {
                  final flash = _flash.value < 1
                      ? math
                            .pow(math.sin(_flash.value * 2 * math.pi), 2)
                            .toDouble()
                      : 0.0;
                  if (_hasPhoto) {
                    return _photo(
                      w,
                      h,
                      math.max(flash, _light.value),
                      t.blue,
                    );
                  }
                  return CustomPaint(
                    key: const Key('car_stage_canvas'),
                    size: Size(w, h),
                    painter: CarPainter(
                      model: widget.model,
                      color: widget.color.swatch,
                      accent: t.green,
                      doors: _doors.value,
                      trunk: _trunk.value,
                      charge: _charge.value,
                      light: math.max(flash, _light.value),
                      beam: _light.value,
                      flow: widget.charging && !_reduce ? _flow.value : null,
                      dark: t.isDark,
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Aracın arkasındaki mavi ışık, far parıltısı ve şarjdayken alttaki ışık.
class _GlowPainter extends CustomPainter {
  const _GlowPainter({
    this.light = 0,
    this.charge = 0,
    this.accent,
    this.halo = false,
    this.side = false,
  });

  final bool halo;
  final bool side;

  final double light;
  final double charge;
  final Color? accent;

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset center, double rx, double ry, Color color) {
      final rect = Rect.fromCircle(center: Offset.zero, radius: rx);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(1, ry / rx); // Daireyi elipse bastır.
      canvas.drawCircle(
        Offset.zero,
        rx,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(rect),
      );
      canvas.restore();
    }

    Offset at(double x, double y) => Offset(size.width * x, size.height * y);
    final w = size.width;

    if (halo) {
      glow(
        at(0.5, 0.56),
        w * 0.48,
        w * 0.27,
        const Color.fromRGBO(45, 130, 235, .62),
      );
      glow(
        at(0.5, 0.91),
        w * 0.52,
        w * 0.075,
        const Color.fromRGBO(40, 170, 255, .60),
      );
    }

    if (charge > 0 && accent != null) {
      glow(
        at(0.5, 0.86),
        w * 0.48,
        w * 0.09,
        accent!.withValues(alpha: 0.55 * charge.clamp(0.0, 1.0)),
      );
    }
    if (light > 0) {
      final c = const Color(0xFFE8F6FF).withValues(alpha: 0.95 * light);
      if (side) {
        glow(at(0.928, 0.523), w * 0.06, w * 0.035, c);
        glow(at(0.949, 0.68), w * 0.035, w * 0.055, c);
      } else {
        glow(at(0.557, 0.474), w * 0.10, w * 0.045, c);
        glow(at(0.900, 0.453), w * 0.055, w * 0.035, c);
      }
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.light != light ||
      old.charge != charge ||
      old.accent != accent ||
      old.halo != halo ||
      old.side != side;
}
