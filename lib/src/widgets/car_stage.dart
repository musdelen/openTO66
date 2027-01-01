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
  });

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

  /// Sahneye giriş: araç kayarak gelir, farlar iki kez yanar; 1 → bitti.
  late final _enter = _controller(1800)..value = 1;
  late final _arrivalDoors = _controller(1500)..value = 1;
  late final Listenable _all = Listenable.merge([
    _doors,
    _trunk,
    _charge,
    _light,
    _flash,
    _flow,
    _enter,
    _arrivalDoors,
  ]);

  bool _reduce = false;
  bool _started = false;
  bool _arrivalActive = false;

  double get _arrivalDoorValue {
    final v = _arrivalDoors.value;
    if (v < .35) {
      return Curves.easeOutBack.transform(v / .35).clamp(0.0, 1.0).toDouble();
    }
    if (v < .60) return 1;
    return 1 - Curves.easeInOut.transform((v - .60) / .40);
  }

  void _playArrival() {
    if (_reduce || !mounted) return;
    _enter.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _arrivalActive = true);
      _arrivalDoors.forward(from: 0).whenComplete(() {
        if (!mounted) return;
        setState(() => _arrivalActive = false);
      });
    });
  }

  /// Fotoğrafı olan tek seçim: gri SUV. Diğerleri çizimle gösterilir.
  bool get _hasPhoto =>
      widget.model == CarModel.suv && widget.color.id == 'gri';

  AnimationController _controller(int ms) => AnimationController(
    vsync: this,
    duration: Duration(milliseconds: ms),
  );

  /// Pull-to-refresh sırasında farları iki kez yakıp söndürür.
  void flashHeadlights() {
    if (!mounted || _reduce) return;
    _flash.forward(from: 0);
  }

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
    } else if (!_started) {
      _playArrival();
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
        (oldWidget.color.id != widget.color.id ||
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
    for (final c in [
      _doors,
      _trunk,
      _charge,
      _light,
      _flash,
      _flow,
      _enter,
      _arrivalDoors,
    ]) {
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

  Widget _photo(double w, double h, double light, Color accent) {
    final v = _enter.value;
    final drive = Curves.easeOutCubic.transform((v / 0.65).clamp(0.0, 1.0));
    final fade = (v / 0.25).clamp(0.0, 1.0);
    final blink = v > 0.65 && v < 1
        ? math.pow(math.sin((v - 0.65) / 0.35 * 2 * math.pi), 2).toDouble()
        : 0.0;
    final charge = _charge.value *
        (widget.charging && !_reduce
            ? 0.6 + 0.4 * math.sin(_flow.value * 2 * math.pi)
            : 1.0);
    return Opacity(
      key: const Key('car_stage_canvas'),
      opacity: fade,
      child: Transform.translate(
        offset: Offset(-(1 - drive) * w * 0.7, 0),
        child: Transform.scale(
          scale: 0.8 + 0.2 * drive,
          alignment: Alignment.bottomCenter,
          child: CustomPaint(
            size: Size(w, h),
            painter: _GlowPainter(charge: charge, accent: accent),
            foregroundPainter: _GlowPainter(light: math.max(blink, light)),
            child: Image.asset(
              carAssetPath(widget.model, widget.color),
              width: w,
              height: h,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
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
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.055)),
              gradient: const RadialGradient(
                center: Alignment(0, 0.55),
                radius: 0.82,
                colors: [Color(0x3025C6DA), Color(0x00101828)],
              ),
            ),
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
                    final arrivalBlink =
                        _enter.value > .65 && _enter.value < 1
                        ? math
                              .pow(
                                math.sin(
                                  (_enter.value - .65) / .35 * 2 * math.pi,
                                ),
                                2,
                              )
                              .toDouble()
                        : 0.0;
                    if (_hasPhoto && !_arrivalActive) {
                      return _photo(
                        w,
                        h,
                        math.max(flash, _light.value),
                        t.green,
                      );
                    }
                    final drive = Curves.easeOutCubic.transform(
                      _enter.value.clamp(0.0, 1.0).toDouble(),
                    );
                    return Transform.translate(
                      offset: Offset(-(1 - drive) * w * .7, 0),
                      child: Transform.scale(
                        scale: .8 + .2 * drive,
                        alignment: Alignment.bottomCenter,
                        child: CustomPaint(
                          key: const Key('car_stage_canvas'),
                          size: Size(w, h),
                          painter: CarPainter(
                            model: widget.model,
                            color: widget.color.swatch,
                            accent: t.green,
                            doors: math.max(
                              _doors.value,
                              _arrivalActive ? _arrivalDoorValue : 0,
                            ),
                            trunk: _trunk.value,
                            charge: _charge.value,
                            light: math.max(
                              math.max(flash, arrivalBlink),
                              _light.value,
                            ),
                            beam: _light.value,
                            flow: widget.charging && !_reduce
                                ? _flow.value
                                : null,
                            dark: t.isDark,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Fotoğrafın farlarındaki parıltı ve şarjdayken alttaki yeşil ışık.
class _GlowPainter extends CustomPainter {
  const _GlowPainter({this.light = 0, this.charge = 0, this.accent});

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
      glow(at(0.557, 0.474), w * 0.10, w * 0.045, c);
      glow(at(0.900, 0.453), w * 0.055, w * 0.035, c);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.light != light || old.charge != charge || old.accent != accent;
}
