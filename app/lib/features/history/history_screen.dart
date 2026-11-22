import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../poll/poll_repository.dart';
import '../poll/weather_view.dart';
import '../rating/rating_sheet.dart';
import 'history_repository.dart';

enum _Filter { all, outside, cafeteria, mine }

/// Uppercase that knows Turkish dotted i ("Nisan" → "NİSAN").
String _upper(String s, String lang) =>
    lang == 'tr' ? s.replaceAll('i', 'İ').toUpperCase() : s.toUpperCase();

DateTime _monday(DateTime d) =>
    DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

/// Past days of a group, grouped by week (design: History, "Günler"; F-80).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.group,
    required this.repository,
    this.clock = DateTime.now,
  });

  final Group group;
  final HistoryRepository repository;
  final DateTime Function() clock;

  static Future<void> push(
    BuildContext context, {
    required Group group,
    required HistoryRepository repository,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => HistoryScreen(group: group, repository: repository),
    ),
  );

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final List<HistoryDay> _days = [];
  bool _loading = true;
  bool _hasMore = true;
  Object? _error;
  _Filter _filter = _Filter.all;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.repository.fetchDays(
        widget.group.id,
        before: _days.isEmpty ? null : _days.last.date,
      );
      if (!mounted) return;
      setState(() {
        _days.addAll(page);
        _hasMore = page.length == HistoryRepository.pageSize;
        _loading = false;
      });
    } catch (e) {
      debugPrint('history: $e');
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  bool _matches(HistoryDay d) => switch (_filter) {
    _Filter.all => true,
    _Filter.outside => d.kind == HistoryKind.outside,
    _Filter.cafeteria => d.isCafeteria,
    _Filter.mine => d.mySuperWon,
  };

  String _weekTitle(DateTime monday) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final thisWeek = _monday(widget.clock());
    if (monday == thisWeek) return l10n.historyThisWeek;
    final friday = monday.add(const Duration(days: 4));
    final sameYear = monday.year == thisWeek.year;
    final String range;
    if (monday.month == friday.month) {
      range =
          '${monday.day}–${DateFormat(sameYear ? 'd MMMM' : 'd MMMM y', lang).format(friday)}';
    } else {
      final f = DateFormat(sameYear ? 'd MMMM' : 'd MMMM y', lang);
      range = '${f.format(monday)} – ${f.format(friday)}';
    }
    final upper = _upper(range, lang);
    return monday == thisWeek.subtract(const Duration(days: 7))
        ? l10n.historyLastWeek(upper)
        : upper;
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);

    final shown = _days.where(_matches).toList();
    final weeks = <DateTime, List<HistoryDay>>{};
    for (final d in shown) {
      (weeks[_monday(d.date)] ??= []).add(d);
    }

    final Widget body;
    if (_days.isEmpty && _loading) {
      body = const Padding(
        padding: EdgeInsets.only(top: 64),
        child: Center(child: LunchlyLoader(size: 72)),
      );
    } else if (_days.isEmpty && _error != null) {
      body = Padding(
        padding: const EdgeInsets.only(top: 64),
        child: Center(
          child: TextButton(onPressed: _loadMore, child: Text(l10n.retry)),
        ),
      );
    } else if (_days.isEmpty) {
      body = const _Empty();
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (f, label) in [
                  (_Filter.all, l10n.historyFilterAll),
                  (_Filter.outside, l10n.choiceOutside),
                  (_Filter.cafeteria, l10n.choiceCafeteria),
                  (_Filter.mine, l10n.historyFilterMine),
                ]) ...[
                  _Chip(
                    label: label,
                    selected: _filter == f,
                    onTap: () => setState(() => _filter = f),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          for (final entry in weeks.entries) ...[
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                _weekTitle(entry.key),
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.88,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Material(
              color: c.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: c.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < entry.value.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, thickness: 1, color: c.border),
                    _DayRow(
                      day: entry.value[i],
                      onTap: entry.value[i].isSkipped
                          ? () => showMessage(context, l10n.historySkippedToast)
                          : () => _openDay(entry.value[i]),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                l10n.historyNoMatch,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          if (_hasMore) ...[
            const SizedBox(height: 16),
            Center(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: LunchlyDots(width: 32),
                    )
                  : TextButton(
                      onPressed: _loadMore,
                      child: Text(
                        _error == null ? l10n.historyLoadMore : l10n.retry,
                      ),
                    ),
            ),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 44,
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .backButtonTooltip,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.chevron_left, size: 26, color: c.ink2),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.historyTitle,
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.group.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
                children: [body],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDay(HistoryDay day) {
    showLunchlySheet<void>(
      context,
      builder: (_) => _DaySheet(
        day: day,
        detail: widget.repository.fetchDetail(widget.group.id, day),
      ),
    );
  }
}

/// "Dışarı 6–3 · eşitlik: kura" and the like.
String historyMeta(AppLocalizations l10n, HistoryDay d) {
  final parts = <String>[];
  switch (d.kind) {
    case HistoryKind.outside:
      parts.add(l10n.historyMetaOutside(d.outsideVotes, d.cafeteriaVotes));
      switch (d.tieBreak) {
        case TieBreak.lastVisit:
          parts.add(l10n.historyMetaTieLastVisit);
        case TieBreak.rating:
          parts.add(l10n.historyMetaTieRating);
        case TieBreak.superLike:
          parts.add(l10n.historyMetaTieSuper);
        case TieBreak.random:
          parts.add(l10n.historyMetaTieRandom);
        case null:
          break;
      }
    case HistoryKind.cafeteria:
      parts.add(l10n.historyMetaCafeteria(d.cafeteriaVotes, d.outsideVotes));
      if (d.isBadWeather) parts.add(l10n.historyMetaBadWeather);
    case HistoryKind.fallback:
      parts.add(l10n.historyMetaFallback);
    case HistoryKind.noDecision:
      parts.add(l10n.historyMetaNoVotes);
    case HistoryKind.holiday || HistoryKind.closed:
      final name = d.skipName(l10n.localeName);
      if (name != null && name.isNotEmpty) parts.add(name);
      parts.add(l10n.historyMetaSkipped);
  }
  if (d.closeReason == CloseReason.forced) parts.add(l10n.historyMetaForced);
  return parts.join(' · ');
}

String _title(AppLocalizations l10n, HistoryDay d) => switch (d.kind) {
  HistoryKind.outside => d.winnerName ?? l10n.choiceOutside,
  HistoryKind.cafeteria || HistoryKind.fallback => l10n.choiceCafeteria,
  HistoryKind.noDecision => l10n.historyNoDecisionTitle,
  HistoryKind.holiday => l10n.historyHolidayTitle,
  HistoryKind.closed => l10n.historyClosedTitle,
};

/// Nothing was decided or no poll was held: the logo at rest, in grey.
bool _quiet(HistoryDay d) => d.kind == HistoryKind.noDecision || d.isSkipped;

Widget _icon(HistoryDay d) => switch (d.kind) {
  HistoryKind.outside => const Text('🚶', style: TextStyle(fontSize: 16)),
  HistoryKind.cafeteria ||
  HistoryKind.fallback => const Text('🍲', style: TextStyle(fontSize: 16)),
  _ => const LunchlyBowl(),
};

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.onTap});

  final HistoryDay day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final title = _title(l10n, day);
    final meta = historyMeta(l10n, day);
    final rated = day.ratingUps + day.ratingDowns;
    final date = DateFormat('d MMMM', lang).format(day.date);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: [
        date,
        title,
        meta,
        if (day.mySuperWon) l10n.historyMySuperWon,
      ].join(', '),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                child: Column(
                  children: [
                    Text(
                      _upper(DateFormat('E', lang).format(day.date), lang),
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${day.date.day}',
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: day.kind == HistoryKind.outside
                      ? c.accentSoft
                      : c.surface2,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _icon(day),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _quiet(day) ? c.ink3 : c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (rated > 0) ...[
                const SizedBox(width: 8),
                Text(
                  '👍 ${day.ratingUps}/$rated',
                  style: TextStyle(
                    color: c.live,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              if (day.mySuperWon) ...[
                const SizedBox(width: 8),
                const Text('⭐', style: TextStyle(fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: Material(
        color: selected ? c.ink : c.surface,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? c.ink : c.border),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? c.bg : c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 64, 16, 0),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              Icons.calendar_today_outlined,
              size: 32,
              color: c.accent,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.historyEmptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.historyEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink2,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.day, required this.detail});

  final HistoryDay day;
  final Future<HistoryDetail> detail;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final eyebrow = TextStyle(
      color: c.ink3,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.88,
    );
    final small = TextStyle(
      color: c.ink3,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );
    final lunch = day.weather?.lunch;
    final rated = day.ratingUps + day.ratingDowns;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(
            DateFormat('d MMMM y, EEEE', l10n.localeName).format(day.date),
            style: small.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            _title(l10n, day),
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 4),
          Text(historyMeta(l10n, day), style: small.copyWith(color: c.ink2)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.historyStep1Heading, style: eyebrow),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _Count(
                        label: l10n.choiceOutside,
                        count: day.outsideVotes,
                        color: c.accent,
                      ),
                    ),
                    _Count(
                      label: l10n.choiceCafeteria,
                      count: day.cafeteriaVotes,
                      color: c.ink2,
                    ),
                  ],
                ),
                if (lunch != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.historyWeather(
                      lunch.temp.round(),
                      weatherCondition(l10n, lunch.code).toLowerCase(),
                    ),
                    style: small,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<HistoryDetail>(
            future: detail,
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(l10n.historyDetailError, style: small);
              }
              final d = snap.data;
              if (d == null) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: LunchlyLoader(size: 72)),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.historyStep2Heading, style: eyebrow),
                  const SizedBox(height: 8),
                  if (day.kind != HistoryKind.outside)
                    Text(l10n.historyNoStep2, style: small)
                  else
                    for (final cand in d.candidates.where(
                      (c) =>
                          c.score > 0 || c.vetoed || c.name == day.winnerName,
                    ))
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                cand.name,
                                style: TextStyle(
                                  color: cand.vetoed
                                      ? c.ink3
                                      : cand.name == day.winnerName
                                      ? c.ink
                                      : c.ink2,
                                  fontSize: 13,
                                  fontWeight: cand.name == day.winnerName
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  decoration: cand.vetoed
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                cand.vetoed
                                    ? '🚫 ${l10n.historyVetoNote(cand.vetoedBy ?? '—')}'
                                    : cand.superLikedBy.isEmpty
                                    ? ''
                                    : '⭐ ${cand.superLikedBy.join(', ')}',
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: small,
                              ),
                            ),
                            SizedBox(
                              width: 32,
                              child: Text(
                                cand.vetoed ? '—' : '${cand.score}',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: cand.vetoed ? c.ink3 : c.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  if (day.kind == HistoryKind.outside) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.border),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.historyRatingTitle,
                                  style: TextStyle(
                                    color: c.ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  rated == 0
                                      ? l10n.historyRatingNone
                                      : l10n.historyRatingCount(rated),
                                  style: small,
                                ),
                              ],
                            ),
                          ),
                          if (rated > 0)
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '👍 ${day.ratingUps}',
                                    style: TextStyle(color: c.live),
                                  ),
                                  TextSpan(
                                    text: ' · ',
                                    style: TextStyle(color: c.ink3),
                                  ),
                                  TextSpan(
                                    text: '👎 ${day.ratingDowns}',
                                    style: TextStyle(color: c.veto),
                                  ),
                                ],
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (d.reasons.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        l10n.historyReasons(
                          [
                            for (final e
                                in (d.reasons.entries.toList()
                                  ..sort((a, b) => b.value.compareTo(a.value))))
                              e.value > 1
                                  ? '${ratingReasonLabel(l10n, e.key)} ×${e.value}'
                                  : ratingReasonLabel(l10n, e.key),
                          ].join(', '),
                        ),
                        style: small,
                      ),
                    ],
                    for (final note in d.notes) ...[
                      const SizedBox(height: 4),
                      Text('“$note”', style: small.copyWith(color: c.ink2)),
                    ],
                  ],
                  if (d.menu != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      l10n.historyMenuLine(
                        d.menu!.items.map((i) => i.name(lang)).join(', '),
                      ),
                      style: small,
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.count, required this.color});

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: TextStyle(color: c.ink),
          ),
          TextSpan(
            text: '$count',
            style: TextStyle(color: color),
          ),
        ],
      ),
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}
