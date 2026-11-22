import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'theme.dart';

part 'brand_refresh.dart';

/// The Lunchly logo (a bowl whose steam is the "…" typing dots), its loading
/// loop and the launch splash.
///
/// Geometry matches `design/logo/build_final.py`, in a 256-unit square. The
/// native launch screens draw only the bowl on a [LunchlyMark.canvasSize]
/// square centred on screen, so the splash and the full-screen loader centre
/// the same square and the dots rise out of the native bowl without a jump.
abstract final class LunchlyMark {
  /// Logo square on the launch screen, in logical pixels. Must match
  /// `SPLASH_DP` in `design/logo/app_assets.py`.
  static const double canvasSize = 160;

  static const _cx = 128.0, _cy = 106.0, _r = 86.0;
  static const _dotR = 14.0, _dotGap = 42.0, _dotLift = 40.0;

  /// The bowl and its speech-bubble tail.
  static final Path bowl = _bowl();

  static Path _bowl() {
    Offset on(double deg) {
      final a = deg * math.pi / 180;
      return Offset(_cx + _r * math.cos(a), _cy + _r * math.sin(a));
    }

    final a1 = on(112), a2 = on(138);
    const tip = Offset(46, _cy + _r + 12);
    Offset toward(Offset from, Offset to, double d) {
      final v = to - from;
      return from + v / v.distance * d;
    }

    final t1 = toward(tip, a1, 9), t2 = toward(tip, a2, 9);
    final circle = Rect.fromCircle(center: const Offset(_cx, _cy), radius: _r);
    return Path()
      ..moveTo(_cx - _r, _cy)
      ..lineTo(_cx + _r, _cy)
      ..arcTo(circle, 0, 112 * math.pi / 180, false)
      ..lineTo(t1.dx, t1.dy)
      ..quadraticBezierTo(tip.dx, tip.dy, t2.dx, t2.dy)
      ..lineTo(a2.dx, a2.dy)
      ..arcTo(circle, 138 * math.pi / 180, 42 * math.pi / 180, false)
      ..close();
  }
}

/// One steam dot. [rise] 0 → 1 brings it from behind the rim to its place;
/// [fade] 0 → 1 lets it drift up and disappear.
@immutable
class _Dot {
  const _Dot(this.rise, [this.fade = 0, this.back = 1.4, this.nod = 0]);

  /// [back] is the overshoot of the rise; [nod] 0 → 1 dips the dot down a
  /// little and squashes it (the "decided" nod).
  final double rise, fade, back, nod;
  static const rest = _Dot(1);
}

double _outCubic(double t) => 1 - math.pow(1 - t, 3).toDouble();
double _outBack(double t, double s) {
  final u = t - 1;
  return 1 + (s + 1) * u * u * u + s * u * u;
}

double _interval(double t, double start, double length) =>
    ((t - start) / length).clamp(0.0, 1.0);

/// Loading loop length; the dots rise, hold, then fade together.
const _loop = Duration(milliseconds: 1200);

/// The three dots at [value] (0–1) through the loading loop, or at rest when
/// animations are off.
List<_Dot> _loopDots(double value, {required bool still}) {
  final t = value * _loop.inMilliseconds / 1000; // seconds into the cycle
  final fade = _interval(t, 0.78, 0.3);
  return [
    for (var i = 0; i < 3; i++)
      still ? _Dot.rest : _Dot(_interval(t, i * 0.12, 0.4), fade),
  ];
}

/// Runs [controller] on the loading loop unless animations are disabled.
void _syncLoop(BuildContext context, AnimationController controller) {
  if (MediaQuery.disableAnimationsOf(context)) {
    controller.stop();
  } else if (!controller.isAnimating) {
    controller.repeat();
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.color, required this.dots});

  final Color color;
  final List<_Dot> dots;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 256, size.height / 256);
    // Dots first: they come out from behind the bowl's rim.
    for (var i = 0; i < dots.length; i++) {
      final d = dots[i];
      if (d.rise <= 0 || d.fade >= 1) continue;
      const start = LunchlyMark._cy + LunchlyMark._dotR + 4;
      const rest = LunchlyMark._cy - LunchlyMark._dotLift;
      final y =
          start +
          (rest - start) * _outBack(d.rise, d.back) -
          8 * _outCubic(d.fade) +
          6 * d.nod;
      final sway = math.sin(d.rise * math.pi * 2.2) * 5 * (1 - d.rise);
      final x = LunchlyMark._cx + (i - 1) * LunchlyMark._dotGap + sway;
      final r =
          LunchlyMark._dotR *
          (0.75 + 0.25 * _outCubic(d.rise)) *
          (1 - 0.06 * d.nod);
      final alpha = (d.rise * 2.2).clamp(0.0, 1.0) * (1 - _outCubic(d.fade));
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = color.withValues(alpha: color.a * alpha),
      );
    }
    canvas.drawPath(LunchlyMark.bowl, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.color != color || !_sameDots(old.dots, dots);

  static bool _sameDots(List<_Dot> a, List<_Dot> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].rise != b[i].rise ||
          a[i].fade != b[i].fade ||
          a[i].back != b[i].back ||
          a[i].nod != b[i].nod) {
        return false;
      }
    }
    return true;
  }
}

/// The logo at rest, in grey by default: for days when nothing was decided
/// or no poll was held. The guidelines' minimum for this cut is 32 px; use it
/// at that size or larger.
class LunchlyBowl extends StatelessWidget {
  const LunchlyBowl({super.key, this.size = 32, this.color, this.rise = 1});

  final double size;

  /// Defaults to the muted ink.
  final Color? color;

  /// 0 → 1 brings the dots up out of the bowl one after another, once, like
  /// the splash; 1 (the default) is at rest. For one-time entrances.
  final double rise;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _MarkPainter(
        color: color ?? LunchlyColors.of(context).ink3,
        dots: rise >= 1
            ? const [_Dot.rest, _Dot.rest, _Dot.rest]
            : [for (var i = 0; i < 3; i++) _Dot(_interval(rise, i * 0.2, 0.6))],
      ),
    ),
  );
}

/// Loading indicator: the bowl with its dots rising, holding and fading on a
/// 1.2 s loop. Centred at the default [size], it lines up with the launch
/// screen and the splash.
class LunchlyLoader extends StatefulWidget {
  const LunchlyLoader({super.key, this.size = LunchlyMark.canvasSize});

  final double size;

  @override
  State<LunchlyLoader> createState() => _LunchlyLoaderState();
}

class _LunchlyLoaderState extends State<LunchlyLoader>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: _loop);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop(context, _c);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = LunchlyColors.of(context).accent;
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _MarkPainter(
            color: color,
            dots: _loopDots(_c.value, still: still),
          ),
        ),
      ),
    );
  }
}

/// Small loading indicator: just the three steam dots on the same loop as
/// [LunchlyLoader], for buttons and inline rows. [width] sets the size (the
/// height is half of it); [color] defaults to the accent.
class LunchlyDots extends StatefulWidget {
  const LunchlyDots({super.key, this.width = 26, this.color});

  final double width;
  final Color? color;

  @override
  State<LunchlyDots> createState() => _LunchlyDotsState();
}

class _LunchlyDotsState extends State<LunchlyDots>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: _loop);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop(context, _c);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? LunchlyColors.of(context).accent;
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: widget.width,
      height: widget.width / 2,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _DotsPainter(
            color: color,
            dots: _loopDots(_c.value, still: still),
          ),
        ),
      ),
    );
  }
}

/// The dots alone, in a 112 × 56 box: with no rim to hide behind, each one
/// fades in while it rises a little.
class _DotsPainter extends CustomPainter {
  _DotsPainter({required this.color, required this.dots});

  final Color color;
  final List<_Dot> dots;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 112, size.height / 56);
    for (var i = 0; i < dots.length; i++) {
      final d = dots[i];
      if (d.rise <= 0 || d.fade >= 1) continue;
      final y = 44 - 16 * _outBack(d.rise, 1.4) - 6 * _outCubic(d.fade);
      final r = LunchlyMark._dotR * (0.75 + 0.25 * _outCubic(d.rise));
      final alpha = (d.rise * 2.2).clamp(0.0, 1.0) * (1 - _outCubic(d.fade));
      canvas.drawCircle(
        Offset(14.0 + i * LunchlyMark._dotGap, y),
        r,
        Paint()..color = color.withValues(alpha: color.a * alpha),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.color != color || !_MarkPainter._sameDots(old.dots, dots);
}

/// Launch splash shown over [child] on a cold start. It takes over from the
/// native launch screen's bowl, lets the dots rise and the wordmark arrive,
/// then fades out, revealing [child], which has been building underneath.
class LunchlySplash extends StatefulWidget {
  const LunchlySplash({super.key, required this.child});

  final Widget child;

  /// Total length, including the fade-out.
  static const duration = Duration(milliseconds: 1400);

  /// When the overlay starts fading out, in seconds into [duration].
  static const _fadeStart = 1.1;

  /// Whether the splash above [context] has started revealing the app (or
  /// there is none). Entrances in the first screen wait for it, or they
  /// would play out unseen under the overlay. Read once; it doesn't rebuild.
  static ValueListenable<bool> revealedOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SplashScope>()?.revealed ??
      _alwaysRevealed;

  static final _alwaysRevealed = ValueNotifier(true);

  @override
  State<LunchlySplash> createState() => _LunchlySplashState();
}

class _SplashScope extends InheritedWidget {
  const _SplashScope({required this.revealed, required super.child});

  final ValueListenable<bool> revealed;

  @override
  bool updateShouldNotify(_SplashScope old) => old.revealed != revealed;
}

class _LunchlySplashState extends State<LunchlySplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: LunchlySplash.duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) setState(() => _done = true);
        })
        ..addListener(() {
          final t = _c.value * LunchlySplash.duration.inMilliseconds / 1000;
          if (t >= LunchlySplash._fadeStart) _revealed.value = true;
        });
  final _revealed = ValueNotifier(false);
  var _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_done || _c.status != AnimationStatus.dismissed) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _done = true;
      _revealed.value = true;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _revealed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _SplashScope(revealed: _revealed, child: widget.child),
        if (!_done) AbsorbPointer(child: _overlay(context)),
      ],
    );
  }

  Widget _overlay(BuildContext context) {
    final c = LunchlyColors.of(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * LunchlySplash.duration.inMilliseconds / 1000;
        final word = _outCubic(_interval(t, 0.45, 0.45));
        final out = _interval(t, LunchlySplash._fadeStart, 0.3);
        return Opacity(
          opacity: 1 - out,
          // Material: the overlay sits above the app's Scaffold, so the
          // wordmark needs its own text defaults.
          child: Material(
            color: c.bg,
            child: LayoutBuilder(
              builder: (context, box) {
                final mid = box.maxHeight / 2;
                return Stack(
                  children: [
                    Center(
                      child: SizedBox.square(
                        dimension: LunchlyMark.canvasSize,
                        child: CustomPaint(
                          painter: _MarkPainter(
                            color: c.accent,
                            dots: [
                              for (var i = 0; i < 3; i++)
                                _Dot(_interval(t, 0.05 + i * 0.12, 0.5)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      // Below the bowl's tail (y 204 of 256), one dot-gap down.
                      top: mid + 64 + (1 - word) * 16,
                      child: Opacity(
                        opacity: word,
                        child: Text(
                          'Lunchly',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: fontFamily,
                            fontWeight: FontWeight.w700,
                            fontSize: 56,
                            height: 1,
                            letterSpacing: -0.84,
                            color: c.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Result badge (logo placement 10): when a poll has decided, the steam dots
/// rise one last time with a firm overshoot, land, nod once together, then
/// the mark hands over to [icon]. Plays once; shows [icon] straight away
/// when animations are off.
class LunchlyDecided extends StatefulWidget {
  const LunchlyDecided({
    super.key,
    required this.icon,
    required this.color,
    this.iconSize = 28,
    this.markSize = 40,
  });

  final IconData icon;
  final Color color;
  final double iconSize, markSize;

  static const duration = Duration(milliseconds: 2300);

  @override
  State<LunchlyDecided> createState() => _LunchlyDecidedState();
}

class _LunchlyDecidedState extends State<LunchlyDecided>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: LunchlyDecided.duration,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      final t = _c.value * LunchlyDecided.duration.inMilliseconds / 1000;
      final k = _interval(t, 0.95, 0.42);
      final nod = k > 0 && k < 1 ? math.sin(k * math.pi) * (1 - k * 0.35) : 0.0;
      final hand = _interval(t, 1.75, 0.4);
      return Stack(
        alignment: Alignment.center,
        children: [
          if (hand < 1)
            ExcludeSemantics(
              child: Opacity(
                opacity: 1 - _outCubic(hand),
                child: Transform.scale(
                  scale: 1 - 0.25 * _outCubic(hand),
                  child: SizedBox.square(
                    dimension: widget.markSize,
                    child: CustomPaint(
                      painter: _MarkPainter(
                        color: widget.color,
                        dots: [
                          for (var i = 0; i < 3; i++)
                            _Dot(_interval(t, i * 0.14, 0.55), 0, 2.2, nod),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (hand > 0)
            Opacity(
              opacity: _outCubic(hand),
              child: Transform.scale(
                scale: 0.6 + 0.4 * _outBack(hand, 1.8),
                child: Icon(
                  widget.icon,
                  size: widget.iconSize,
                  color: widget.color,
                ),
              ),
            ),
        ],
      );
    },
  );
}
