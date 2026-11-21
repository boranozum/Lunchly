import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'group_repository.dart';

/// Work days and the three daily times of a group's poll, with the error when
/// they don't fit together. Used when creating a group (frame 30) and in
/// group settings (frame 71).
class ScheduleEditor extends StatefulWidget {
  const ScheduleEditor({
    super.key,
    required this.schedule,
    required this.onChanged,
    this.enabled = true,
  });

  final GroupSchedule schedule;
  final ValueChanged<GroupSchedule> onChanged;
  final bool enabled;

  @override
  State<ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<ScheduleEditor> {
  // The latest value sent out. Several taps can land before the parent
  // rebuilds with it, and each must build on the previous one.
  late GroupSchedule _latest = widget.schedule;

  @override
  void didUpdateWidget(ScheduleEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.schedule != oldWidget.schedule) _latest = widget.schedule;
  }

  void _change(GroupSchedule next) {
    _latest = next;
    widget.onChanged(next);
  }

  Future<void> _pickTime(
    BuildContext context,
    String title,
    TimeOfDay current,
    GroupSchedule Function(TimeOfDay) apply,
  ) async {
    final picked = await showLunchlyTimePicker(
      context,
      title: title,
      initial: current,
    );
    if (picked != null && mounted) _change(apply(picked));
  }

  void _toggleWorkday(int day) {
    final days = {..._latest.workdays};
    if (!days.remove(day)) days.add(day);
    _change(_latest.copyWith(workdays: days));
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    // 2024-01-01 was a Monday: day d (1 = Monday) is January d.
    DateTime weekday(int d) => DateTime(2024, 1, d);
    final s = _latest;
    final enabled = widget.enabled;
    final timesInOrder = s.copyWith(workdays: const {1}).isValid;
    final error = s.workdays.isEmpty
        ? l10n.scheduleNoWorkdays
        : (timesInOrder ? null : l10n.errorInvalidSchedule);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(l10n.workdaysLabel),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var d = 1; d <= 7; d++) ...[
              if (d > 1) const SizedBox(width: 4),
              Expanded(
                child: _DayToggle(
                  label: DateFormat.E(locale).format(weekday(d)),
                  semanticLabel: DateFormat.EEEE(locale).format(weekday(d)),
                  selected: s.workdays.contains(d),
                  onTap: enabled ? () => _toggleWorkday(d) : null,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),
        Material(
          color: c.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: c.border),
          ),
          child: Column(
            children: [
              _TimeRow(
                label: l10n.pollOpenLabel,
                hint: l10n.pollOpenHint,
                value: _formatTime(s.pollOpen),
                onTap: !enabled
                    ? null
                    : () => _pickTime(
                        context,
                        l10n.pollOpenLabel,
                        s.pollOpen,
                        (t) => _latest.copyWith(pollOpen: t),
                      ),
              ),
              Divider(height: 1, thickness: 1, color: c.border),
              _TimeRow(
                label: l10n.menuReminderLabel,
                hint: l10n.menuReminderHint,
                value: _formatTime(s.menuReminder),
                onTap: !enabled
                    ? null
                    : () => _pickTime(
                        context,
                        l10n.menuReminderLabel,
                        s.menuReminder,
                        (t) => _latest.copyWith(menuReminder: t),
                      ),
              ),
              Divider(height: 1, thickness: 1, color: c.border),
              _TimeRow(
                label: l10n.pollCloseLabel,
                hint: l10n.pollCloseHint,
                value: _formatTime(s.pollClose),
                onTap: !enabled
                    ? null
                    : () => _pickTime(
                        context,
                        l10n.pollCloseLabel,
                        s.pollClose,
                        (t) => _latest.copyWith(pollClose: t),
                      ),
              ),
            ],
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: TextStyle(
                color: c.veto,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 24-hour "HH:mm", as everywhere in the app.
String _formatTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// One work-day toggle in the 7-column row (frame 30).
class _DayToggle extends StatelessWidget {
  const _DayToggle({
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: selected ? c.accent : c.border, width: 1.5),
    );
    return Semantics(
      button: true,
      toggled: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.accent : c.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected ? c.onAccent : c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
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

/// A tappable schedule row: label, hint, and the time in a chip.
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.hint,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String hint;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hint,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  value,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
