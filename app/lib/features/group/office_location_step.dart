import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart'
    show PermissionStatusGetters;

import '../../config/env.dart';
import '../../core/app_permissions.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'group_repository.dart';

/// The picked office point and its short label (e.g. "Kızılay, Çankaya").
typedef OfficePick = ({LatLng point, String? label});

/// "Where's the office?" (design board 29, F-90).
///
/// There is no default point. With [autoLocate], the step asks for location
/// permission as it opens and, if granted, starts the pin where the user is;
/// otherwise the map shows no pin until they search, tap the map, or use
/// "Use my location". The pin can then be dragged.
class OfficeLocationStep extends StatefulWidget {
  const OfficeLocationStep({
    super.key,
    required this.repository,
    required this.eyebrow,
    required this.initial,
    required this.autoLocate,
    required this.onChanged,
    this.enabled = true,
    this.tileProvider,
  });

  final GroupRepository repository;
  final String eyebrow;
  final OfficePick? initial;
  final bool autoLocate;
  final ValueChanged<OfficePick> onChanged;
  final bool enabled;

  /// Overrides the network tiles (tests).
  final TileProvider? tileProvider;

  @override
  State<OfficeLocationStep> createState() => _OfficeLocationStepState();
}

class _OfficeLocationStepState extends State<OfficeLocationStep> {
  /// Map view before anything is picked: all of Turkey. Not a pin.
  static const _overview = LatLng(39.0, 35.2);
  static const _overviewZoom = 5.0;
  static const _pinZoom = 16.0;
  static const _searchDelay = Duration(milliseconds: 400);
  static const _minQuery = 3;

  final _map = MapController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;

  LatLng? _pin;
  String? _label;
  bool _labelLoading = false;
  bool _locating = false;

  /// Bumped on every pin change; late label answers for older pins are
  /// dropped, and a new key replays the drop animation.
  int _pinVersion = 0;
  bool _dragging = false;
  bool _dragMoved = false;

  List<PlaceResult>? _results;
  bool _searching = false;
  bool _searchFailed = false;
  int _searchVersion = 0;

  String get _lang => Localizations.localeOf(context).languageCode;

  @override
  void initState() {
    super.initState();
    _pin = widget.initial?.point;
    _label = widget.initial?.label;
    if (widget.autoLocate && _pin == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _locate(fromButton: false);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _map.dispose();
    super.dispose();
  }

  /// Moves the pin to [point]. With a [label] (from a search result) no
  /// reverse lookup is needed.
  void _place(LatLng point, {String? label, bool moveMap = true}) {
    final version = ++_pinVersion;
    setState(() {
      _pin = point;
      _label = label;
      _labelLoading = label == null;
    });
    if (moveMap) {
      _map.move(point, _pinZoom);
    }
    widget.onChanged((point: point, label: label));
    if (label == null) _lookUpLabel(point, version);
  }

  Future<void> _lookUpLabel(LatLng point, int version) async {
    String? label;
    try {
      label = await widget.repository.placeLabel(point, lang: _lang);
    } catch (_) {
      // Without a label the row says "Picked location"; the point is enough.
    }
    if (!mounted || version != _pinVersion) return;
    setState(() {
      _label = label;
      _labelLoading = false;
    });
    widget.onChanged((point: point, label: label));
  }

  /// Asks for location permission and moves the pin to the user.
  ///
  /// When the step opens ([fromButton] false) it shows the system prompt
  /// directly and stays quiet if the answer is no. The button explains first
  /// and points to Settings when the permission was turned off.
  Future<void> _locate({required bool fromButton}) async {
    if (_locating) return;
    final l10n = AppLocalizations.of(context);
    bool granted;
    try {
      if (fromButton) {
        granted = await ensurePermission(context, AppPermission.location);
      } else {
        var status = await AppPermission.location.status();
        if (status.isDenied) status = await AppPermission.location.request();
        granted = status.isUsable;
      }
    } catch (_) {
      return; // No permission plugin (e.g. tests).
    }
    if (!granted || !mounted) return;

    setState(() => _locating = true);
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (mounted) _place(LatLng(position.latitude, position.longitude));
    } catch (_) {
      if (mounted && fromButton) showMessage(context, l10n.locationUnavailable);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _onQueryChanged(String text) {
    _debounce?.cancel();
    final query = text.trim();
    if (query.length < _minQuery) {
      _searchVersion++;
      setState(() {
        _results = null;
        _searching = false;
        _searchFailed = false;
      });
      return;
    }
    _debounce = Timer(_searchDelay, () => _runSearch(query));
  }

  Future<void> _runSearch(String query) async {
    final version = ++_searchVersion;
    setState(() {
      _searching = true;
      _searchFailed = false;
    });
    List<PlaceResult>? results;
    var failed = false;
    try {
      results = await widget.repository.searchPlaces(
        query,
        lang: _lang,
        near: _pin,
      );
    } catch (_) {
      failed = true;
    }
    if (!mounted || version != _searchVersion) return;
    setState(() {
      _searching = false;
      _searchFailed = failed;
      _results = results;
    });
  }

  void _pick(PlaceResult result) {
    _debounce?.cancel();
    _searchVersion++;
    _searchFocus.unfocus();
    _search.text = result.name;
    setState(() {
      _results = null;
      _searching = false;
      _searchFailed = false;
    });
    _place(result.point, label: result.name);
  }

  void _dragBy(Offset delta) {
    final pin = _pin;
    if (pin == null) return;
    _dragMoved = true;
    final camera = _map.camera;
    final moved = camera.screenOffsetToLatLng(
      camera.latLngToScreenOffset(pin) + delta,
    );
    setState(() => _pin = moved);
  }

  void _endDrag() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    final pin = _pin;
    if (pin != null && _dragMoved) _place(pin, moveMap: false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnboardingHeading(
          eyebrow: widget.eyebrow,
          title: l10n.locationTitle,
          subtitle: Text(l10n.locationSubtitle),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _search,
          focusNode: _searchFocus,
          enabled: widget.enabled,
          textInputAction: TextInputAction.search,
          style: TextStyle(
            color: c.ink,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: l10n.locationSearchHint,
            prefixIcon: Icon(Icons.search, size: 20, color: c.ink3),
            suffixIcon: _searching
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.ink3,
                      ),
                    ),
                  )
                : null,
          ),
          onChanged: _onQueryChanged,
          onSubmitted: (text) {
            _debounce?.cancel();
            if (text.trim().length >= _minQuery) _runSearch(text.trim());
          },
        ),
        if (_searchFailed || _results != null) ...[
          const SizedBox(height: 8),
          _SearchResults(
            results: _results ?? const [],
            failed: _searchFailed,
            onPick: _pick,
          ),
        ],
        const SizedBox(height: 12),
        _buildMap(c, l10n),
        const SizedBox(height: 12),
        _buildPinRow(c, l10n),
      ],
    );
  }

  Widget _buildMap(LunchlyColors c, AppLocalizations l10n) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final pin = _pin;
    final radius = BorderRadius.circular(24);

    return Semantics(
      label: l10n.locationMapLabel,
      value: pin == null ? l10n.locationNoPin : (_label ?? l10n.locationPinned),
      container: true,
      child: Container(
        height: 280,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: c.border),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: pin ?? _overview,
                  initialZoom: pin == null ? _overviewZoom : _pinZoom,
                  backgroundColor: c.surface2,
                  interactionOptions: InteractionOptions(
                    flags: widget.enabled
                        ? InteractiveFlag.all & ~InteractiveFlag.rotate
                        : InteractiveFlag.none,
                  ),
                  onTap: widget.enabled
                      ? (_, point) => _place(point, moveMap: false)
                      : null,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://basemaps.cartocdn.com/rastertiles/'
                        '${dark ? 'dark_all' : 'light_all'}/{z}/{x}/{y}{r}.png'
                        '?key={key}',
                    additionalOptions: const {'key': Env.cartoBasemapsKey},
                    maxNativeZoom: 18,
                    retinaMode: RetinaMode.isHighDensity(context),
                    userAgentPackageName: 'com.boranozum.lunchly',
                    tileProvider: widget.tileProvider,
                  ),
                  if (pin != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: pin,
                          width: 96,
                          height: 96,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.accent.withValues(alpha: 0.14),
                              ),
                            ),
                          ),
                        ),
                        Marker(
                          point: pin,
                          width: 48,
                          height: 56,
                          alignment: Alignment.topCenter,
                          child: _DraggablePin(
                            key: ValueKey(_pinVersion),
                            color: c.accent,
                            lifted: _dragging,
                            animate: !reduceMotion && !_dragging,
                            enabled: widget.enabled,
                            onStart: () => setState(() {
                              _dragging = true;
                              _dragMoved = false;
                            }),
                            onMove: _dragBy,
                            onEnd: _endDrag,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              // Tile attribution (OpenStreetMap data, CARTO basemap).
              Positioned(
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    color: c.surface.withValues(alpha: 0.8),
                    child: Text(
                      '© OpenStreetMap © CARTO',
                      style: TextStyle(color: c.ink3, fontSize: 9),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                top: 12,
                child: Tooltip(
                  message: l10n.locationUseMine,
                  child: Material(
                    color: c.surface,
                    shape: const CircleBorder(),
                    elevation: 2,
                    shadowColor: Colors.black26,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.enabled && !_locating
                          ? () => _locate(fromButton: true)
                          : null,
                      child: SizedBox.square(
                        dimension: 44,
                        child: Center(
                          child: _locating
                              ? SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: c.accent,
                                  ),
                                )
                              : Icon(
                                  Icons.near_me_outlined,
                                  size: 20,
                                  color: c.accent,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPinRow(LunchlyColors c, AppLocalizations l10n) {
    final hasPin = _pin != null;
    final title = !hasPin
        ? l10n.locationNoPin
        : (_labelLoading ? null : (_label ?? l10n.locationPinned));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Icon(
            hasPin ? Icons.location_on_outlined : Icons.location_off_outlined,
            size: 20,
            color: hasPin ? c.accent : c.ink3,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null)
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else
                    Container(
                      width: 120,
                      height: 14,
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    hasPin ? l10n.locationDragHint : l10n.locationNoPinHint,
                    style: TextStyle(
                      color: c.ink3,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The map pin. Grabbing it wins the gesture from the map at once, so a drag
/// moves the pin rather than the map.
class _DraggablePin extends StatelessWidget {
  const _DraggablePin({
    super.key,
    required this.color,
    required this.lifted,
    required this.animate,
    required this.enabled,
    required this.onStart,
    required this.onMove,
    required this.onEnd,
  });

  final Color color;
  final bool lifted;
  final bool animate;
  final bool enabled;
  final VoidCallback onStart;
  final ValueChanged<Offset> onMove;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final pin = AnimatedScale(
      scale: lifted ? 1.15 : 1,
      alignment: Alignment.bottomCenter,
      duration: const Duration(milliseconds: 120),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: CustomPaint(
          size: const Size(40, 48),
          painter: _PinPainter(color),
        ),
      ),
    );
    final dropped = animate
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: -24, end: 0),
            duration: const Duration(milliseconds: 420),
            curve: Curves.elasticOut,
            builder: (context, dy, child) =>
                Transform.translate(offset: Offset(0, dy), child: child),
            child: pin,
          )
        : pin;
    if (!enabled) return ExcludeSemantics(child: dropped);

    return ExcludeSemantics(
      child: RawGestureDetector(
        gestures: {
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (_) {},
              ),
        },
        child: Listener(
          onPointerDown: (_) => onStart(),
          onPointerMove: (e) => onMove(e.delta),
          onPointerUp: (_) => onEnd(),
          onPointerCancel: (_) => onEnd(),
          child: dropped,
        ),
      ),
    );
  }
}

/// Teardrop pin with a white ring and dot, as in the design.
class _PinPainter extends CustomPainter {
  const _PinPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24×28 grid, scaled to [size].
    canvas.scale(size.width / 24, size.height / 28);
    final path = Path()
      ..moveTo(12, 27)
      ..cubicTo(12, 27, 21, 18.6, 21, 12)
      ..arcToPoint(const Offset(3, 12), radius: const Radius.circular(9))
      ..cubicTo(3, 18.6, 12, 27, 12, 27)
      ..close();
    canvas.drawShadow(path, Colors.black, 2, false);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(const Offset(12, 12), 3.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.color != color;
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.results,
    required this.failed,
    required this.onPick,
  });

  final List<PlaceResult> results;
  final bool failed;
  final ValueChanged<PlaceResult> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final note = failed
        ? l10n.locationSearchFailed
        : (results.isEmpty ? l10n.locationNoResults : null);

    return Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.border),
      ),
      child: note != null
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  note,
                  style: TextStyle(
                    color: failed ? c.veto : c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < results.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
                  InkWell(
                    onTap: () => onPick(results[i]),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 18,
                              color: c.ink3,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    results[i].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.ink,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (results[i].address.isNotEmpty &&
                                      results[i].address != results[i].name)
                                    Text(
                                      results[i].address,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.ink3,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
