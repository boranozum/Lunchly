import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../poll/poll_repository.dart';
import '../poll/today_controller.dart';
import '../poll/today_view.dart';

/// "Poll times" sheet (design boards 86/87), opened from the header's time
/// pill: today's open → close window with how far along it is, and the next
/// poll days.
class ScheduleSheet extends StatelessWidget {
  const ScheduleSheet({
    super.key,
    required this.controller,
    required this.clock,
    this.onEditTimes,
  });

  final TodayController controller;
  final DateTime Function() clock;

  /// Opens group settings; admins only, so the button is hidden without it.
  final VoidCallback? onEditTimes;

  static Future<void> show(
    BuildContext context, {
    required TodayController controller,
    required DateTime Function() clock,
    VoidCallback? onEditTimes,
  }) => showLunchlySheet<void>(
    context,
    builder: (_) => ListenableBuilder(
      listenable: controller,
      builder: (_, _) => ScheduleSheet(
        controller: controller,
        clock: clock,
        onEditTimes: onEditTimes,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final group = controller.group;
    final now = clock();
    final phase = controller.phase;
    final poll = controller.snapshot?.poll;
    final opensAt =
        poll?.opensAt ??
        DateTime(
          now.year,
          now.month,
          now.day,
          group.pollOpen.hour,
          group.pollOpen.minute,
        );
    final closesAt =
        poll?.closedAt ??
        poll?.closesAt ??
        DateTime(
          now.year,
          now.month,
          now.day,
          group.pollClose.hour,
          group.pollClose.minute,
        );
    final skip = controller.todaySkip;

    final (chip, chipBg, chipFg) = switch (phase) {
      TodayPhase.loading => ('…', c.surface2, c.ink2),
      TodayPhase.noPoll => (
        skip != null ? l10n.pillHoliday : l10n.pillNoPoll,
        c.goldSoft,
        c.gold,
      ),
      TodayPhase.before || TodayPhase.scheduled => (
        l10n.scheduleChipOpensIn(
          formatDuration(l10n, minutesUntil(now, opensAt)),
        ),
        c.surface2,
        c.ink2,
      ),
      TodayPhase.opening => (
        l10n.scheduleChipOpening,
        c.accentSoft,
        c.accentInk,
      ),
      TodayPhase.open => (
        l10n.scheduleChipOpen(
          formatDuration(l10n, minutesUntil(now, closesAt)),
        ),
        c.accentSoft,
        c.accentInk,
      ),
      TodayPhase.closed => (l10n.scheduleChipClosed, c.surface2, c.ink2),
    };

    final hasWindow = phase != TodayPhase.loading && phase != TodayPhase.noPoll;
    final upcoming = controller.upcoming();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 20),
          // The chip moves under the date when both don't fit on one line.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Eyebrow(l10n.scheduleHeading),
                  const SizedBox(height: 4),
                  Semantics(
                    header: true,
                    child: Text(
                      DateFormat(
                        'EEEE, d MMMM',
                        locale.toLanguageTag(),
                      ).format(now),
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.48,
                      ),
                    ),
                  ),
                ],
              ),
              _Chip(text: chip, bg: chipBg, fg: chipFg),
            ],
          ),
          const SizedBox(height: 20),
          if (hasWindow)
            _TodayWindow(
              opensAt: opensAt,
              closesAt: closesAt,
              now: now,
              phase: phase,
              line: switch (phase) {
                TodayPhase.open when controller.isAbsent =>
                  l10n.scheduleLineAbsent,
                TodayPhase.open when controller.isWatching =>
                  l10n.scheduleLineWatching,
                TodayPhase.open when controller.myVote != null =>
                  l10n.scheduleLineVoted,
                TodayPhase.open => l10n.scheduleLineNotVoted,
                TodayPhase.closed => l10n.scheduleLineClosed,
                _ => l10n.scheduleLineBefore,
              },
            ),
          if (phase == TodayPhase.noPoll)
            _NoPollToday(
              holiday:
                  skip?.name(locale.languageCode) ??
                  (skip != null ? l10n.holidayFallbackTitle : null),
            ),
          if (hasWindow || phase == TodayPhase.noPoll)
            const SizedBox(height: 20),
          if (upcoming.isNotEmpty) ...[
            _Eyebrow(l10n.scheduleUpcomingHeading),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: c.border),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  for (final (i, day) in upcoming.indexed) ...[
                    if (i > 0) Divider(height: 1, color: c.border),
                    _UpcomingRow(
                      day: day,
                      today: DateTime(now.year, now.month, now.day),
                      open: hhmm(group.pollOpen),
                      close: hhmm(group.pollClose),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.scheduleFootnote,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
              ),
              if (onEditTimes != null) ...[
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: onEditTimes,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                    side: BorderSide(color: c.border),
                    foregroundColor: c.ink,
                    textStyle: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(l10n.scheduleEdit),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: LunchlyColors.of(context).ink3,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.88,
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    height: 28,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Today's open and close times with a bar filled up to now.
class _TodayWindow extends StatelessWidget {
  const _TodayWindow({
    required this.opensAt,
    required this.closesAt,
    required this.now,
    required this.phase,
    required this.line,
  });

  final DateTime opensAt;
  final DateTime closesAt;
  final DateTime now;
  final TodayPhase phase;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final started = phase == TodayPhase.open || phase == TodayPhase.closed;
    final total = closesAt.difference(opensAt).inSeconds;
    final progress = phase == TodayPhase.closed
        ? 1.0
        : total <= 0
        ? 0.0
        : (now.difference(opensAt).inSeconds / total).clamp(0.0, 1.0);
    final open = hhmmOf(opensAt);
    final close = hhmmOf(closesAt);

    Widget end(String label, String time, CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label,
          style: TextStyle(
            color: c.ink3,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.66,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          time,
          style: TextStyle(
            color: c.ink,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              end(
                started ? l10n.scheduleOpenedLabel : l10n.scheduleOpensLabel,
                open,
                CrossAxisAlignment.start,
              ),
              end(
                phase == TodayPhase.closed
                    ? l10n.scheduleClosedLabel
                    : l10n.scheduleClosesLabel,
                close,
                CrossAxisAlignment.end,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: l10n.scheduleProgressLabel(open, close),
            value: '${(progress * 100).round()}%',
            excludeSemantics: true,
            child: SizedBox(
              height: 28,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final x = constraints.maxWidth * progress;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 10,
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: c.border,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 10,
                        width: x,
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Positioned(
                        left: (x - 10).clamp(-10.0, constraints.maxWidth - 10),
                        top: 4,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: c.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: started ? c.accent : c.border2,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            line,
            style: TextStyle(
              color: c.ink2,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoPollToday extends StatelessWidget {
  const _NoPollToday({this.holiday});

  /// The holiday's name, when that's why there's no poll.
  final String? holiday;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.goldSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.flag_outlined, size: 20, color: c.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: l10n.scheduleNoPoll,
                    style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                  if (holiday != null)
                    TextSpan(text: ' ${l10n.scheduleNoPollHoliday(holiday!)}'),
                ],
              ),
              style: TextStyle(
                color: c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({
    required this.day,
    required this.today,
    required this.open,
    required this.close,
  });

  final ScheduleDay day;
  final DateTime today;
  final String open;
  final String close;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final tag = locale.toLanguageTag();
    final off = day.isDayOff;
    final until = day.until;

    final String label;
    if (until != null && dateOnly(until) != dateOnly(day.from)) {
      // A run of days off: weekday names within a week, else dates.
      final span = until.difference(day.from).inDays;
      final f = DateFormat(span < 7 ? 'EEEE' : 'd MMMM', tag);
      label = '${f.format(day.from)}–${f.format(until)}';
    } else {
      label = DateFormat('EEEE, d MMMM', tag).format(day.from);
    }
    // Rounded, so a day shortened by a clock change still counts as one.
    final isTomorrow =
        !off &&
        (dateOnly(day.from).difference(today).inHours / 24).round() == 1;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: off ? c.ink3 : c.ink,
                        fontSize: 16,
                        fontWeight: off ? FontWeight.w500 : FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isTomorrow) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.scheduleTomorrow,
                        style: TextStyle(
                          color: c.accentInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              off
                  ? (day.holiday?.name(locale.languageCode) ?? l10n.pillNoPoll)
                  : '$open–$close',
              style: TextStyle(
                color: off ? c.ink3 : c.ink2,
                fontSize: 13,
                fontWeight: off ? FontWeight.w500 : FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
