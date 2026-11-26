import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        CupertinoTextThemeData,
        CupertinoTheme,
        CupertinoThemeData;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'theme.dart';

/// Pill-shaped segmented choice from the design (language, theme).
class PillSegmented extends StatelessWidget {
  const PillSegmented({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.minOptionWidth = 72,
  });

  final String label;
  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String>? onSelected;
  final double minOptionWidth;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      label: label,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, text) in options)
              Semantics(
                button: true,
                inMutuallyExclusiveGroup: true,
                selected: value == selected,
                child: GestureDetector(
                  onTap: onSelected == null ? null : () => onSelected!(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 36,
                    constraints: BoxConstraints(minWidth: minOptionWidth),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value == selected ? c.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: value == selected
                          ? const [
                              BoxShadow(
                                color: Color(0x1F000000),
                                offset: Offset(0, 1),
                                blurRadius: 3,
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        color: value == selected ? c.ink : c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The design's bottom-sheet grab handle.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: LunchlyColors.of(context).border2,
        borderRadius: BorderRadius.circular(999),
      ),
    ),
  );
}

/// Opens a bottom sheet styled like the design: surface color, 28px top
/// corners, and the design's backdrop.
///
/// The sheet has its own toast host: toasts shown from inside it appear on
/// top of the sheet instead of behind it, on the screen underneath.
Future<T?> showLunchlySheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final c = LunchlyColors.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // The route covers the screen so its scaffold can host toasts; the
    // visible sheet is the panel at the bottom, the rest is the backdrop.
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: c.scrim,
    builder: (sheetContext) => ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                label: MaterialLocalizations.of(sheetContext)
                    .modalBarrierDismissLabel,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pop(sheetContext),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: _SheetPanel(
                onDismiss: () => Navigator.pop(sheetContext),
                child: Builder(builder: builder),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The visible panel of [showLunchlySheet].
///
/// It always leaves [_backdropGap] of backdrop above it, so a sheet with long
/// content can still be closed by tapping outside. Its top strip, where the
/// grab handle sits, drags the panel down and closes it past a threshold. The
/// strip lies above the content, so a scrolling sheet can't swallow the drag.
class _SheetPanel extends StatefulWidget {
  const _SheetPanel({required this.onDismiss, required this.child});

  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<_SheetPanel> createState() => _SheetPanelState();
}

const _backdropGap = 48.0;
const _dragStripHeight = 28.0;

class _SheetPanelState extends State<_SheetPanel>
    with SingleTickerProviderStateMixin {
  late final _offset = AnimationController.unbounded(vsync: this);
  double _height = 0;

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    _offset.value = (_offset.value + d.delta.dy).clamp(0.0, double.infinity);
  }

  void _onDragEnd(DragEndDetails d) {
    final velocity = d.primaryVelocity ?? 0;
    final farEnough = _height > 0 && _offset.value > _height * 0.25;
    if (velocity > 700 || (farEnough && velocity >= 0)) {
      widget.onDismiss();
    } else {
      _offset.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => AnimatedBuilder(
      animation: _offset,
      builder: (context, child) =>
          Transform.translate(offset: Offset(0, _offset.value), child: child),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (constraints.maxHeight - _backdropGap).clamp(
            0.0,
            double.infinity,
          ),
        ),
        child: Material(
          // Read from the sheet's own context, not the enclosing one, so the
          // panel follows a theme change made inside the sheet.
          color: LunchlyColors.of(context).surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              _MeasureHeight(onHeight: (h) => _height = h, child: widget.child),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _dragStripHeight,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: _onDragUpdate,
                  onVerticalDragEnd: _onDragEnd,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Reports its child's laid-out height after each layout.
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureHeight renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderMeasureHeight extends RenderProxyBox {
  _RenderMeasureHeight(this.onHeight);

  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}

/// Picks a 24-hour time with scrolling wheels in a bottom sheet, in
/// [minuteInterval]-minute steps. Returns null when dismissed.
Future<TimeOfDay?> showLunchlyTimePicker(
  BuildContext context, {
  required String title,
  required TimeOfDay initial,
  int minuteInterval = 5,
}) {
  // The wheel only accepts an initial minute on the interval.
  var picked = TimeOfDay(
    hour: initial.hour,
    minute: initial.minute ~/ minuteInterval * minuteInterval,
  );
  return showLunchlySheet<TimeOfDay>(
    context,
    builder: (sheetContext) {
      final c = LunchlyColors.of(sheetContext);
      final l10n = AppLocalizations.of(sheetContext);
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 200,
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: Theme.of(sheetContext).brightness,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: TextStyle(
                        fontFamily: fontFamily,
                        color: c.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: true,
                    minuteInterval: minuteInterval,
                    initialDateTime: DateTime(
                      2024,
                      1,
                      1,
                      picked.hour,
                      picked.minute,
                    ),
                    onDateTimeChanged: (d) =>
                        picked = TimeOfDay(hour: d.hour, minute: d.minute),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        foregroundColor: c.ink2,
                      ),
                      child: Text(l10n.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheetContext, picked),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: Text(l10n.done),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
