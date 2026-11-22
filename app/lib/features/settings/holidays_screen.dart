import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import 'group_settings_screen.dart';

/// Holiday exceptions (design: Settings, "holidays"; F-93): open the poll on
/// an upcoming public holiday, or add a day the office is closed.
class HolidaysPage extends StatefulWidget {
  const HolidaysPage({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.workdays,
    required this.repository,
    required this.onChanged,
    this.clock = DateTime.now,
  });

  final String groupId;
  final String groupName;
  final Set<int> workdays;
  final GroupRepository repository;

  /// Called after every change with the number of exceptions ahead.
  final ValueChanged<int> onChanged;
  final DateTime Function() clock;

  @override
  State<HolidaysPage> createState() => _HolidaysPageState();
}

class _HolidaysPageState extends State<HolidaysPage> {
  HolidayCalendar? _calendar;
  Object? _error;
  bool _busy = false;

  DateTime get _today {
    final now = widget.clock();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final cal = await widget.repository.fetchHolidayCalendar(
        widget.groupId,
        workdays: widget.workdays,
        today: _today,
      );
      if (!mounted) return;
      setState(() => _calendar = cal);
    } catch (e) {
      debugPrint('holidays: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _change(Future<void> Function() action, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
      final cal = _calendar;
      if (cal != null) {
        widget.onChanged(
          cal.closedDays.length +
              cal.holidays
                  .where((h) => h.pollOpen)
                  .fold(0, (n, h) => n + h.dates.length),
        );
      }
      if (mounted) showMessage(context, done);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggle(UpcomingHoliday h, bool open) {
    final l10n = AppLocalizations.of(context);
    _change(() async {
      for (final d in h.dates) {
        await widget.repository.setHolidayOverride(
          widget.groupId,
          d,
          skipped: open ? false : null,
        );
      }
    }, open ? l10n.holidaysOpened : l10n.holidaysSkipped);
  }

  void _remove(ClosedDay d) {
    final l10n = AppLocalizations.of(context);
    _change(
      () => widget.repository.setHolidayOverride(
        widget.groupId,
        d.date,
        skipped: null,
      ),
      l10n.holidaysRemoved,
    );
  }

  Future<void> _addClosed() async {
    final l10n = AppLocalizations.of(context);
    final today = _today;
    final closed = {for (final d in _calendar?.closedDays ?? []) d.date};
    final holidays = {
      for (final h in _calendar?.holidays ?? <UpcomingHoliday>[]) ...h.dates,
    };
    bool selectable(DateTime d) =>
        widget.workdays.contains(d.weekday) &&
        !closed.contains(d) &&
        !holidays.contains(d);
    var initial = today;
    for (var i = 0; i < 14 && !selectable(initial); i++) {
      initial = initial.add(const Duration(days: 1));
    }
    if (!selectable(initial)) return;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      selectableDayPredicate: selectable,
      helpText: l10n.holidaysPickDate,
    );
    if (date == null || !mounted) return;
    final note = await showLunchlySheet<String>(
      context,
      builder: (_) => TextEntrySheet(
        label: l10n.holidaysNoteLabel,
        hint: l10n.holidaysNoteHint,
        maxLength: 80,
        optional: true,
      ),
    );
    if (note == null || !mounted) return;
    await _change(
      () => widget.repository.setHolidayOverride(
        widget.groupId,
        date,
        skipped: true,
        note: note.isEmpty ? null : note,
      ),
      l10n.holidaysClosedAdded,
    );
  }

  String _dates(List<DateTime> dates, String lang) {
    if (dates.length == 1) {
      return DateFormat('EEEE, d MMMM', lang).format(dates.single);
    }
    final first = dates.first;
    final last = dates.last;
    return first.month == last.month
        ? '${first.day}–${DateFormat('d MMMM', lang).format(last)}'
        : '${DateFormat('d MMMM', lang).format(first)} – '
              '${DateFormat('d MMMM', lang).format(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final cal = _calendar;
    final small = TextStyle(
      color: c.ink3,
      fontSize: 11,
      fontWeight: FontWeight.w500,
      height: 1.5,
    );

    final Widget body;
    if (cal == null) {
      body = Padding(
        padding: const EdgeInsets.only(top: 64),
        child: Center(
          child: _error == null
              ? const LunchlyLoader(size: 72)
              : TextButton(onPressed: _load, child: Text(l10n.retry)),
        ),
      );
    } else {
      final rows = <Widget>[
        for (final h in cal.holidays)
          _Row(
            title: h.name(lang),
            meta: h.pollOpen
                ? l10n.holidaysMetaOpen(_dates(h.dates, lang))
                : l10n.holidaysMetaSkipped(_dates(h.dates, lang)),
            metaColor: h.pollOpen ? c.live : c.ink3,
            trailing: Switch(
              value: h.pollOpen,
              onChanged: _busy ? null : (on) => _toggle(h, on),
              activeTrackColor: c.accent,
              inactiveTrackColor: c.border2,
              thumbColor: const WidgetStatePropertyAll(Colors.white),
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
            ),
            semanticsLabel: l10n.holidaysOpenPoll(h.name(lang)),
          ),
        for (final d in cal.closedDays)
          _Row(
            title: d.note ?? l10n.holidaysClosedDefault,
            meta: l10n.holidaysMetaClosed(_dates([d.date], lang)),
            metaColor: c.warn,
            trailing: IconButton(
              tooltip: l10n.holidaysRemove(
                d.note ?? l10n.holidaysClosedDefault,
              ),
              onPressed: _busy ? null : () => _remove(d),
              icon: Icon(Icons.close, size: 18, color: c.ink3),
            ),
          ),
      ];
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.holidaysIntro,
            style: TextStyle(
              color: c.ink2,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(
              l10n.holidaysUpcoming,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.88,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            Text(l10n.holidaysNone, style: small.copyWith(fontSize: 13))
          else
            Container(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, thickness: 1, color: c.border),
                    rows[i],
                  ],
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(l10n.holidaysSwitchHint, style: small),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _addClosed,
              icon: Icon(Icons.add, size: 18, color: c.ink),
              label: Text(l10n.holidaysAddClosed),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.ink,
                side: BorderSide(color: c.border2),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return SettingsScaffold(
      title: l10n.settingsHolidaysRow,
      subtitle: widget.groupName,
      body: body,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.meta,
    required this.metaColor,
    required this.trailing,
    this.semanticsLabel,
  });

  final String title;
  final String meta;
  final Color metaColor;
  final Widget trailing;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  meta,
                  style: TextStyle(
                    color: metaColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (semanticsLabel != null)
            Semantics(label: semanticsLabel, child: trailing)
          else
            trailing,
        ],
      ),
    );
  }
}
