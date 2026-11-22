part of 'brand.dart';

// A part of brand.dart so the pull indicator draws the steam dots with the
// same painter and loop as [LunchlyDots], instead of copying the geometry.

enum _PullMode { drag, armed, refresh, done, canceled }

/// Pull-to-refresh with the logo's steam dots in place of the Material
/// spinner. As the list is pulled down, the three dots rise one after another
/// ("steam building up") and are fully formed once the pull would trigger a
/// refresh. While [onRefresh] runs they loop like [LunchlyDots]; when it
/// completes the indicator slides back up.
///
/// Drop-in for [RefreshIndicator]: wrap a vertical scrollable [child] that
/// can always scroll. Under reduced motion the dots hold still while
/// refreshing.
class LunchlyRefreshIndicator extends StatefulWidget {
  const LunchlyRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.semanticsLabel,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  /// Which scroll notifications drive the indicator; by default only those
  /// of the nearest scrollable.
  final ScrollNotificationPredicate notificationPredicate;

  /// Read out while refreshing; defaults to the localized "Refreshing".
  final String? semanticsLabel;

  @override
  State<LunchlyRefreshIndicator> createState() =>
      _LunchlyRefreshIndicatorState();
}

class _LunchlyRefreshIndicatorState extends State<LunchlyRefreshIndicator>
    with TickerProviderStateMixin {
  /// Pull progress: 1 is the trigger point, up to [_maxPull] past it.
  late final _pull = AnimationController(vsync: this, upperBound: _maxPull);

  /// The steam loop while refreshing.
  late final _loopC = AnimationController(vsync: this, duration: _loop);

  _PullMode? _mode;
  double _dragOffset = 0;

  static const _maxPull = 1.5;
  static const _chip = 44.0, _dotsWidth = 26.0, _restTop = 16.0;
  static const _snap = Duration(milliseconds: 150);
  static const _retract = Duration(milliseconds: 220);

  /// Point in the loop where all three dots are up and none is fading, so the
  /// loop picks up from the fully formed dots of a finished pull.
  static const _formed = 0.7 / 1.2;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_mode == _PullMode.refresh) _syncLoop(context, _loopC);
  }

  @override
  void dispose() {
    _pull.dispose();
    _loopC.dispose();
    super.dispose();
  }

  /// Finger travel needed to trigger, like Material's (a sixth of the list).
  static double _triggerDistance(ScrollMetrics m) => m.viewportDimension / 6;

  bool _shouldStart(ScrollNotification n) =>
      _mode == null &&
      n is ScrollStartNotification &&
      n.dragDetails != null &&
      n.metrics.axisDirection == AxisDirection.down &&
      n.metrics.extentBefore == 0;

  bool _onScroll(ScrollNotification n) {
    if (!widget.notificationPredicate(n)) return false;
    if (_shouldStart(n)) {
      _dragOffset = 0;
      _pull.value = 0;
      setState(() => _mode = _PullMode.drag);
      return false;
    }
    final pulling = _mode == _PullMode.drag || _mode == _PullMode.armed;
    if (n.metrics.axisDirection != AxisDirection.down) {
      if (pulling) _dismiss(_PullMode.canceled);
      return false;
    }
    switch (n) {
      case ScrollUpdateNotification():
        // With bouncing physics (iOS) the list springs back on release: no
        // drag details any more. Refresh then, if the pull got far enough.
        if (_mode == _PullMode.armed && n.dragDetails == null) {
          _refresh();
        } else if (pulling) {
          _dragOffset -= n.scrollDelta ?? 0;
          _track(n.metrics);
        }
      case OverscrollNotification():
        if (pulling) {
          _dragOffset -= n.overscroll;
          _track(n.metrics);
        }
      case ScrollEndNotification():
        if (_mode == _PullMode.armed) {
          _refresh();
        } else if (_mode == _PullMode.drag) {
          _dismiss(_PullMode.canceled);
        }
      default:
        break;
    }
    return false;
  }

  void _track(ScrollMetrics m) {
    final p = (_dragOffset / _triggerDistance(m)).clamp(0.0, _maxPull);
    _pull.value = p;
    final mode = p >= 1 ? _PullMode.armed : _PullMode.drag;
    if (mode != _mode) setState(() => _mode = mode);
  }

  /// No overscroll glow while the dots are being pulled down.
  bool _onGlow(OverscrollIndicatorNotification n) {
    if (n.depth != 0 || !n.leading) return false;
    if (_mode == _PullMode.drag || _mode == _PullMode.armed) {
      n.disallowIndicator();
      return true;
    }
    return false;
  }

  void _refresh() {
    setState(() => _mode = _PullMode.refresh);
    _pull.animateTo(1, duration: _snap, curve: Curves.easeOutCubic);
    if (!_reduceMotion) {
      _loopC
        ..value = _formed
        ..repeat();
    }
    widget.onRefresh().whenComplete(() {
      if (mounted && _mode == _PullMode.refresh) _dismiss(_PullMode.done);
    });
  }

  Future<void> _dismiss(_PullMode mode) async {
    setState(() => _mode = mode);
    if (_reduceMotion) {
      _pull.value = 0;
    } else {
      await _pull.animateTo(0, duration: _retract, curve: Curves.easeInCubic);
    }
    _loopC.stop();
    if (mounted && _mode == mode) setState(() => _mode = null);
  }

  /// Dots for the current state: rising one by one with the pull, looping
  /// while refreshing, at rest otherwise.
  List<_Dot> _dots(double p) => switch (_mode) {
    _PullMode.drag || _PullMode.canceled when p < 1 => [
      for (var i = 0; i < 3; i++) _Dot(_interval(p, i * 0.2, 0.6)),
    ],
    _PullMode.refresh ||
    _PullMode.done => _loopDots(_loopC.value, still: _reduceMotion),
    _ => const [_Dot.rest, _Dot.rest, _Dot.rest],
  };

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final refreshing = _mode == _PullMode.refresh;
    final label =
        widget.semanticsLabel ??
        Localizations.of<AppLocalizations>(
          context,
          AppLocalizations,
        )?.refreshing ??
        MaterialLocalizations.of(context).refreshIndicatorSemanticLabel;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: NotificationListener<OverscrollIndicatorNotification>(
        onNotification: _onGlow,
        child: Stack(
          children: [
            widget.child,
            if (_mode != null)
              AnimatedBuilder(
                animation: Listenable.merge([_pull, _loopC]),
                builder: (context, _) {
                  final p = _pull.value;
                  final top =
                      (_restTop + _chip) * math.min(p, 1) -
                      _chip +
                      math.max(0, p - 1) * 16;
                  return Positioned(
                    top: top,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Opacity(
                          opacity: (p * 2.5).clamp(0.0, 1.0),
                          child: Semantics(
                            container: true,
                            excludeSemantics: true,
                            label: refreshing ? label : null,
                            liveRegion: refreshing,
                            child: Container(
                              width: _chip,
                              height: _chip,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: c.surface,
                                shape: BoxShape.circle,
                                border: Border.all(color: c.border),
                                boxShadow: c.shadows,
                              ),
                              child: CustomPaint(
                                size: const Size(_dotsWidth, _dotsWidth / 2),
                                painter: _DotsPainter(
                                  color: c.accent,
                                  dots: _dots(p),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
