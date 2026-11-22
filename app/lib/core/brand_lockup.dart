import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'theme.dart';

/// The horizontal logo: the mark followed by the "Lunchly" wordmark, sized by
/// the wordmark's [fontSize]. Proportions follow `horizontal()` in
/// `design/logo/build_final.py`: the symbol is 1.6× the cap height, centred
/// on the cap midline (nudged up 2 %), and sits 2.2 dot diameters from the
/// "L". The wordmark is Plus Jakarta Sans Bold at −1.5 % tracking, the font
/// the masters were outlined from.
///
/// On first build the steam dots rise once, after any [LunchlySplash] above
/// it has started revealing the app; with animations off it is at rest. Read
/// as one image, "Lunchly".
///
/// The guidelines want the horizontal logo at least 96 px wide, so
/// [fontSize] is at least 18 (width ≈ 5.4 × [fontSize]). Where it stands
/// alone as the brand, as on sign-in, keep the symbol at 32 px or more
/// ([fontSize] 27+, symbol ≈ 1.19 × [fontSize]).
///
/// [color] draws the whole logo in one colour (an approved one-colour use),
/// for quiet places such as the profile footer; by default the mark is the
/// accent and the wordmark the ink.
class LunchlyLockup extends StatefulWidget {
  const LunchlyLockup({
    super.key,
    this.fontSize = 28,
    this.animate = true,
    this.color,
  }) : assert(fontSize >= 18);

  final double fontSize;

  /// One colour for mark and wordmark; null for the two-colour logo.
  final Color? color;

  /// Whether the dots rise on first build.
  final bool animate;

  /// Length of the dot rise.
  static const duration = Duration(milliseconds: 900);

  // In units of fontSize, from build_final.py: cap height 745/1000 em.
  static const _cap = 0.745;
  static const _symbol = _cap * 1.6; // symbol height
  // Bounds of the mark inside LunchlyBowl's 256-unit square.
  static const _left = 42.0, _top = 52.0, _w = 172.0, _h = 152.0;
  // Symbol top above the baseline: centred on the cap midline, nudged up.
  static const _baseline = _cap / 2 + _symbol / 2 + _symbol * 0.02;
  // 2.2 dot diameters (28 units), less the "L"'s left side bearing (72/1000
  // em), which the text already brings.
  static const _gap = 2.2 * 28 * _symbol / _h - 0.072;

  @override
  State<LunchlyLockup> createState() => _LunchlyLockupState();
}

class _LunchlyLockupState extends State<LunchlyLockup>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: LunchlyLockup.duration,
  );
  ValueListenable<bool>? _revealed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      _stopWaiting();
      _c.value = 1;
    } else if (_c.isDismissed && _revealed == null) {
      _revealed = LunchlySplash.revealedOf(context)..addListener(_maybeStart);
      _maybeStart();
    }
  }

  void _maybeStart() {
    if (_revealed?.value != true) return;
    _stopWaiting();
    if (_c.isDismissed) _c.forward();
  }

  void _stopWaiting() {
    _revealed?.removeListener(_maybeStart);
    _revealed = null;
  }

  @override
  void dispose() {
    _stopWaiting();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final f = widget.fontSize;
    final s = LunchlyLockup._symbol * f / LunchlyLockup._h; // px per unit
    return Semantics(
      label: 'Lunchly',
      image: true,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            _WithBaseline(
              baseline: LunchlyLockup._baseline * f,
              child: SizedBox(
                width: LunchlyLockup._w * s,
                height: LunchlyLockup._h * s,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: -LunchlyLockup._left * s,
                      top: -LunchlyLockup._top * s,
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (context, _) => LunchlyBowl(
                          size: 256 * s,
                          color: widget.color ?? c.accent,
                          rise: _c.value,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: LunchlyLockup._gap * f),
            Text(
              'Lunchly',
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: fontFamily,
                fontWeight: FontWeight.w700,
                fontSize: f,
                height: 1.2,
                letterSpacing: -0.015 * f,
                color: widget.color ?? c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gives [child] an alphabetic baseline [baseline] px from its top, so a
/// [Row] can line the mark up with the wordmark's baseline.
class _WithBaseline extends SingleChildRenderObjectWidget {
  const _WithBaseline({required this.baseline, required super.child});

  final double baseline;

  @override
  _RenderWithBaseline createRenderObject(BuildContext context) =>
      _RenderWithBaseline(baseline);

  @override
  void updateRenderObject(BuildContext context, _RenderWithBaseline r) =>
      r.baseline = baseline;
}

class _RenderWithBaseline extends RenderProxyBox {
  _RenderWithBaseline(this._baseline);

  double _baseline;
  set baseline(double value) {
    if (value == _baseline) return;
    _baseline = value;
    markNeedsLayout();
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _baseline;

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline b) =>
      _baseline;
}
