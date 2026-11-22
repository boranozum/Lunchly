import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The app icon as people see it on their home screen and next to every
/// notification: the logo, white, on a Lunchly Orange tile. For previews
/// such as the sample notifications on the permission step.
///
/// Below 32 px the master symbol's dots close up, so this draws the logo's
/// small cut (bigger, wider-spaced dots), as `design/logo/GUIDELINES.md`
/// asks. The colours are the real icon's and stay the same in dark mode.
class LunchlyAppIcon extends StatelessWidget {
  const LunchlyAppIcon({super.key, this.size = 40, this.radius = 12});

  final double size;
  final double radius;

  /// Lunchly Orange, the launcher icon's tile (`ORANGE` in build_final.py).
  static const tile = Color(0xFFC2410C);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tile,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: CustomPaint(painter: _SmallCutPainter()),
    ),
  );
}

/// The small cut from `build_final.py` (`SMALL`), in its 256-unit square.
abstract final class _SmallCut {
  static const _cx = 128.0, _cy = 122.0, _r = 96.0;
  static const _dotR = 21.0, _dotGap = 60.0, _dotLift = 58.0;
  static const _tail = Offset(40, _cy + _r + 10), _tipRound = 6.0;

  /// Visual box: x 32–224, y 43–228.
  static const box = Rect.fromLTRB(32, 43, 224, 228);

  static final Path path = _build();

  static Path _build() {
    Offset on(double deg) {
      final a = deg * math.pi / 180;
      return Offset(_cx + _r * math.cos(a), _cy + _r * math.sin(a));
    }

    Offset toward(Offset from, Offset to, double d) {
      final v = to - from;
      return from + v / v.distance * d;
    }

    final a1 = on(112), a2 = on(138);
    final t1 = toward(_tail, a1, _tipRound), t2 = toward(_tail, a2, _tipRound);
    final circle = Rect.fromCircle(center: const Offset(_cx, _cy), radius: _r);
    final p = Path()
      ..moveTo(_cx - _r, _cy)
      ..lineTo(_cx + _r, _cy)
      ..arcTo(circle, 0, 112 * math.pi / 180, false)
      ..lineTo(t1.dx, t1.dy)
      ..quadraticBezierTo(_tail.dx, _tail.dy, t2.dx, t2.dy)
      ..lineTo(a2.dx, a2.dy)
      ..arcTo(circle, 138 * math.pi / 180, 42 * math.pi / 180, false)
      ..close();
    for (var i = -1; i <= 1; i++) {
      p.addOval(
        Rect.fromCircle(
          center: Offset(_cx + i * _dotGap, _cy - _dotLift),
          radius: _dotR,
        ),
      );
    }
    return p;
  }
}

class _SmallCutPainter extends CustomPainter {
  /// Mark width as a share of the tile, as on the launcher icon
  /// (`ICON_MARK` in app_assets.py).
  static const _share = 0.56;

  @override
  void paint(Canvas canvas, Size size) {
    const box = _SmallCut.box;
    final k = size.width * _share / box.width;
    canvas
      ..save()
      // Centred, nudged up 2 % like the launcher icon.
      ..translate(size.width / 2, size.height / 2 - size.height * 0.02)
      ..scale(k)
      ..translate(-box.center.dx, -box.center.dy)
      ..drawPath(_SmallCut.path, Paint()..color = const Color(0xFFFFFFFF))
      ..restore();
  }

  @override
  bool shouldRepaint(_SmallCutPainter old) => false;
}
