import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        CupertinoTextThemeData,
        CupertinoTheme,
        CupertinoThemeData;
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
              child: Material(
                // Read from the sheet's own context, not the captured `c`, so
                // the panel follows a theme change made inside the sheet.
                color: LunchlyColors.of(sheetContext).surface,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Builder(builder: builder),
              ),
            ),
          ],
        ),
      ),
    ),
  );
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
