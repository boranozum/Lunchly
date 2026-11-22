import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'theme.dart';

/// The Lunchly mark on a soft accent disc, for success moments such as a
/// group just created. It plays once: the disc pops in with the bowl on it,
/// then the steam dots rise out of the bowl and rest. With animations off it
/// is shown at rest straight away. Decorative: it adds nothing to semantics,
/// so put it next to a heading.
///
/// The mark's square is three quarters of [size]: as large as it gets while
/// every part of it (the tail is furthest out) keeps the guidelines' clear
/// space of two dot diameters inside the disc. It stays above the 32 px
/// minimum from a [size] of 48.
class LunchlyBadge extends StatefulWidget {
  const LunchlyBadge({super.key, this.size = 96}) : assert(size >= 48);

  /// Diameter of the disc. The glow around it paints outside this box.
  final double size;

  /// Pop, then the dots rise; the whole entrance.
  static const duration = Duration(milliseconds: 1300);

  @override
  State<LunchlyBadge> createState() => _LunchlyBadgeState();
}

class _LunchlyBadgeState extends State<LunchlyBadge>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: LunchlyBadge.duration,
  );

  // Disc: grows past full size and settles, like the design's pop (0.6 s).
  late final _pop = CurvedAnimation(
    parent: _c,
    curve: const Interval(0, 0.46, curve: Cubic(0.2, 0.8, 0.2, 1)),
  );
  late final _scale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.6, end: 1.08), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0), weight: 40),
  ]).animate(_pop);
  late final _fade = CurvedAnimation(
    parent: _c,
    curve: const Interval(0, 0.28, curve: Curves.easeOut),
  );

  // Dots: start as the disc settles and finish at the end.
  late final _rise = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.35, 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (_c.isDismissed) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    _fade.dispose();
    _pop.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final size = widget.size;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.accentSoft,
                shape: BoxShape.circle,
                // A soft halo in the accent, wider than the disc.
                boxShadow: [
                  BoxShadow(
                    color: c.accent.withValues(alpha: 0.16),
                    blurRadius: size * 0.5,
                    spreadRadius: size * 0.12,
                  ),
                ],
              ),
              child: Center(
                child: AnimatedBuilder(
                  animation: _rise,
                  builder: (context, _) => LunchlyBowl(
                    size: size * 0.75,
                    color: c.accent,
                    rise: _rise.value,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
