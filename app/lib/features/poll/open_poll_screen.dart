import 'dart:async';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/error_messages.dart';
import '../../core/result_route.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../menu/menu_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import '../places/place_widgets.dart';
import '../places/places_repository.dart';
import 'poll_repository.dart';
import 'step2_view.dart' show candidateMeta;
import 'today_view.dart' show hhmmOf;

/// What happened after [OpenPollScreen]: opened now, or scheduled for
/// [opensAt].
class OpenPollResult {
  const OpenPollResult({this.opensAt});

  /// Null when the poll opened right away.
  final DateTime? opensAt;
}

/// Opens today's poll by hand (admins; design boards 110–114): the menu
/// (skippable), the places (the usual shortlist or the admin's picks), then
/// when it opens and closes. Pops with an [OpenPollResult] once the poll is
/// there, or null when closed.
class OpenPollScreen extends StatefulWidget {
  const OpenPollScreen({
    super.key,
    required this.group,
    required this.polls,
    required this.places,
    required this.menus,
    required this.onAddMenu,
    this.clock = DateTime.now,
  });

  final Group group;
  final PollRepository polls;
  final PlacesRepository places;
  final MenuRepository menus;

  /// Runs the menu upload flow for today; the screen re-reads the menu after.
  final Future<void> Function() onAddMenu;
  final DateTime Function() clock;

  /// Fewest and most places the admin can pick (mirrors `open_poll`).
  static const minPicks = 2;
  static const maxPicks = 20;

  /// Shortest poll, and the latest it can close (before midnight).
  static const minMinutes = 5;
  static const lastClose = 23 * 60 + 55;

  static Future<OpenPollResult?> push(
    BuildContext context, {
    required Group group,
    required PollRepository polls,
    required PlacesRepository places,
    required MenuRepository menus,
    required Future<void> Function() onAddMenu,
    DateTime Function() clock = DateTime.now,
  }) => Navigator.of(context).push<OpenPollResult>(
    ResultPageRoute(
      builder: (_) => OpenPollScreen(
        group: group,
        polls: polls,
        places: places,
        menus: menus,
        onAddMenu: onAddMenu,
        clock: clock,
      ),
    ),
  );

  @override
  State<OpenPollScreen> createState() => _OpenPollScreenState();
}

/// Asks before opening a poll on a day the schedule skips (design board
/// 109): a holiday, or not one of the group's poll days. True to go on.
class OffDayWarningSheet extends StatelessWidget {
  const OffDayWarningSheet({super.key, required this.groupName, this.holiday});

  final String groupName;

  /// The holiday's name; null when today just isn't a poll day.
  final String? holiday;

  static Future<bool> show(
    BuildContext context, {
    required String groupName,
    String? holiday,
  }) async =>
      await showLunchlySheet<bool>(
        context,
        builder: (_) =>
            OffDayWarningSheet(groupName: groupName, holiday: holiday),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final holiday = this.holiday;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: c.goldSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.warning_amber_rounded, color: c.gold),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              holiday != null
                  ? l10n.offDayHolidayTitle
                  : l10n.offDayNotPollDayTitle,
              style: TextStyle(
                color: c.ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.48,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            holiday != null
                ? l10n.offDayHolidayBody(holiday)
                : l10n.offDayNotPollDayBody(groupName),
            style: TextStyle(
              color: c.ink2,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          PrimaryCtaButton(
            label: l10n.offDayGo,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 4),
          QuietTextButton(
            label: l10n.cancel,
            prominent: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}

enum _Step { menu, places, times }

class _OpenPollScreenState extends State<OpenPollScreen> {
  _Step _step = _Step.menu;
  Menu? _menu;
  bool _menuLoaded = false;

  bool _pick = false;
  List<Place>? _placeList;
  Object? _placesError;
  Set<int> _picked = {};

  bool _later = false;

  /// Minutes after midnight; only used with [_later].
  int? _startMin;

  /// How long the poll stays open, in minutes.
  int _length = 10;
  bool _busy = false;

  DateTime get _now => widget.clock();
  int get _nowMin => _now.hour * 60 + _now.minute;

  /// Earliest later start: the next 5-minute mark at least 5 minutes away.
  int get _earliestLater => ((_nowMin + 5 + 4) ~/ 5) * 5;

  int get _start => _later ? (_startMin ?? _earliestLater) : _nowMin;
  int get _end => _start + _length;

  @override
  void initState() {
    super.initState();
    unawaited(_loadMenu());
    unawaited(_loadPlaces());
  }

  Future<void> _loadMenu() async {
    try {
      final menus = await widget.menus.fetchMenus([widget.group.id], _now);
      if (!mounted) return;
      setState(() {
        _menu = menus[widget.group.id];
        _menuLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _menuLoaded = true);
    }
  }

  Future<void> _loadPlaces() async {
    try {
      final list = await widget.places.fetchPlaces(widget.group.id);
      if (!mounted) return;
      setState(() {
        _placeList = [
          for (final p in list)
            if (!p.isArchived) p,
        ];
        _placesError = null;
      });
    } catch (e) {
      if (mounted) setState(() => _placesError = e);
    }
  }

  Future<void> _addMenu() async {
    await widget.onAddMenu();
    if (mounted) await _loadMenu();
  }

  void _back() {
    switch (_step) {
      case _Step.menu:
        Navigator.of(context).maybePop();
      case _Step.places:
        setState(() => _step = _Step.menu);
      case _Step.times:
        setState(() => _step = _Step.places);
    }
  }

  void _next() {
    final l10n = AppLocalizations.of(context);
    switch (_step) {
      case _Step.menu:
        if (_menu == null) {
          unawaited(_addMenu());
        } else {
          setState(() => _step = _Step.places);
        }
      case _Step.places:
        if (_pick && _picked.length < OpenPollScreen.minPicks) {
          showMessage(context, l10n.openPollPickAtLeast);
          return;
        }
        setState(() => _step = _Step.times);
      case _Step.times:
        unawaited(_open());
    }
  }

  DateTime _at(int minutes) {
    final d = _now;
    return DateTime(d.year, d.month, d.day, minutes ~/ 60, minutes % 60);
  }

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    final now = _now;
    final opensAt = _later ? _at(_start) : null;
    // "Now" counts from this moment, to the second.
    final closesAt = _later
        ? _at(_end)
        : now.add(Duration(minutes: _length));
    try {
      await widget.polls.openPoll(
        widget.group.id,
        opensAt: opensAt,
        closesAt: closesAt,
        placeIds: _pick ? (_picked.toList()..sort()) : null,
      );
      if (mounted) Navigator.of(context).pop(OpenPollResult(opensAt: opensAt));
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e, st);
    }
  }

  void _togglePlace(int id) {
    final l10n = AppLocalizations.of(context);
    setState(() {
      if (_picked.contains(id)) {
        _picked = {..._picked}..remove(id);
      } else if (_picked.length >= OpenPollScreen.maxPicks) {
        showMessage(context, l10n.openPollPickAtMost(OpenPollScreen.maxPicks));
      } else {
        _picked = {..._picked, id};
      }
    });
  }

  void _setStart(int minutes) {
    final l10n = AppLocalizations.of(context);
    final earliest = _earliestLater;
    final latest = OpenPollScreen.lastClose - OpenPollScreen.minMinutes;
    if (minutes < earliest) {
      showMessage(context, l10n.openPollStartTooEarly);
      return;
    }
    if (minutes > latest) {
      showMessage(context, l10n.openPollCloseBeforeMidnight);
      return;
    }
    setState(() {
      _startMin = minutes;
      // Keep the length, but not past midnight.
      _length = math.min(_length, OpenPollScreen.lastClose - minutes);
    });
  }

  void _setLength(int minutes) {
    final l10n = AppLocalizations.of(context);
    if (minutes < OpenPollScreen.minMinutes) {
      showMessage(context, l10n.openPollMinLength);
      return;
    }
    if (_start + minutes > OpenPollScreen.lastClose) {
      showMessage(context, l10n.openPollCloseBeforeMidnight);
      return;
    }
    setState(() => _length = minutes);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final day = DateFormat('EEEE d MMMM', locale).format(_now);

    final (Widget body, Widget footer) = switch (_step) {
      _Step.menu => _menuStep(context),
      _Step.places => _placesStep(context),
      _Step.times => _timesStep(context),
    };

    return PopScope(
      canPop: _step == _Step.menu && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _back();
      },
      child: OnboardingScaffold(
        topBar: _Header(
          title: l10n.openPollTitle,
          subtitle: '${widget.group.name} · $day',
          step: _step.index,
          labels: [
            l10n.openPollStepMenu,
            l10n.openPollStepPlaces,
            l10n.openPollStepTime,
          ],
          onBack: _busy ? null : _back,
          onClose: _busy ? null : () => Navigator.of(context).pop(),
        ),
        body: body,
        footer: footer,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Step 1: menu
  // ---------------------------------------------------------------------------

  (Widget, Widget) _menuStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final menu = _menu;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepTitle(title: l10n.openPollMenuTitle, body: l10n.openPollMenuBody),
        const SizedBox(height: 16),
        if (!_menuLoaded)
          const Center(child: CircularProgressIndicator())
        else if (menu == null)
          _DashedAction(
            icon: Icons.image_outlined,
            title: l10n.openPollAddMenu,
            body: l10n.openPollAddMenuHint,
            onTap: _addMenu,
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.check, size: 20, color: c.live),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.openPollMenuAdded,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _addMenu,
                      style: TextButton.styleFrom(
                        foregroundColor: c.accentInk,
                      ),
                      child: Text(
                        l10n.openPollMenuChange,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (menu.items.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    [for (final i in menu.items) i.name(lang)].join(' · '),
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.6,
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        _Note(l10n.openPollMenuLater),
      ],
    );
    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryCtaButton(
          label: menu == null ? l10n.openPollAddMenu : l10n.continueButton,
          onPressed: _next,
        ),
        if (menu == null) ...[
          const SizedBox(height: 4),
          QuietTextButton(
            label: l10n.openPollSkipMenu,
            onPressed: () => setState(() => _step = _Step.places),
          ),
        ],
      ],
    );
    return (body, footer);
  }

  // ---------------------------------------------------------------------------
  // Step 2: places
  // ---------------------------------------------------------------------------

  (Widget, Widget) _placesStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final list = _placeList;
    final enough = _picked.length >= OpenPollScreen.minPicks;

    final Widget choice;
    if (!_pick) {
      choice = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.openPollAppPicksTitle,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (final (icon, title, body) in [
                  (
                    Icons.favorite_border,
                    l10n.openPollSlotFavourites,
                    l10n.openPollSlotFavouritesBody,
                  ),
                  (
                    Icons.history,
                    l10n.openPollSlotRotation,
                    l10n.openPollSlotRotationBody,
                  ),
                  (
                    Icons.explore_outlined,
                    l10n.openPollSlotDiscovery,
                    l10n.openPollSlotDiscoveryBody,
                  ),
                ]) ...[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 16, color: c.accentInk),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              body,
                              style: TextStyle(
                                color: c.ink3,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Note(l10n.openPollAppPicksNote),
        ],
      );
    } else if (list == null) {
      choice = _placesError != null
          ? Column(
              children: [
                Text(errorMessage(l10n, _placesError!)),
                TextButton(
                  onPressed: _loadPlaces,
                  child: Text(l10n.retry),
                ),
              ],
            )
          : const Center(child: CircularProgressIndicator());
    } else {
      choice = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.openPollPickedCount(_picked.length),
                  style: TextStyle(
                    color: enough ? c.ink : c.veto,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                l10n.openPollPickMin(OpenPollScreen.minPicks),
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (list.length < OpenPollScreen.minPicks)
            _Note(l10n.openPollNotEnoughPlaces)
          else
            RowsCard(
              children: [
                for (final p in list)
                  _PlaceCheckRow(
                    place: p,
                    selected: _picked.contains(p.id),
                    onTap: () => _togglePlace(p.id),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          _Note(l10n.openPollPickNote),
        ],
      );
    }

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepTitle(
          title: l10n.openPollPlacesTitle,
          body: l10n.openPollPlacesBody,
        ),
        const SizedBox(height: 16),
        _Segmented(
          label: l10n.openPollPlacesTitle,
          options: [
            ('app', l10n.openPollModeApp),
            ('pick', l10n.openPollModePick),
          ],
          selected: _pick ? 'pick' : 'app',
          onSelected: (v) => setState(() => _pick = v == 'pick'),
        ),
        const SizedBox(height: 16),
        choice,
      ],
    );
    final footer = PrimaryCtaButton(
      label: l10n.continueButton,
      dimmed: _pick && !enough,
      onPressed: _next,
    );
    return (body, footer);
  }

  // ---------------------------------------------------------------------------
  // Step 3: times
  // ---------------------------------------------------------------------------

  (Widget, Widget) _timesStep(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    String hm(int m) => hhmmOf(_at(m));
    final start = _start;
    final end = _end;

    final summary = [
      (
        l10n.openPollStepMenu,
        _menu != null
            ? l10n.openPollSummaryMenu(_menu!.items.length)
            : l10n.scheduledMenuMissing,
      ),
      (
        l10n.openPollStepPlaces,
        _pick
            ? l10n.openPollSummaryPicked(_picked.length)
            : l10n.openPollSummaryApp,
      ),
      (
        l10n.openPollSummaryVoting,
        '${hm(start)}–${hm(end)} · ${l10n.durationMinutes(_length)}',
      ),
    ];

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepTitle(title: l10n.openPollTimesTitle, body: l10n.openPollTimesBody),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.openPollStart,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              _Segmented(
                label: l10n.openPollStart,
                options: [
                  ('now', l10n.openPollStartNow(hm(_nowMin))),
                  ('later', l10n.openPollStartLater),
                ],
                selected: _later ? 'later' : 'now',
                onSelected: (v) => setState(() {
                  _later = v == 'later';
                  if (_later) _startMin ??= _earliestLater;
                  _length = math.min(
                    _length,
                    OpenPollScreen.lastClose - _start,
                  );
                }),
              ),
              if (_later) ...[
                const SizedBox(height: 12),
                _StepperRow(
                  label: l10n.openPollToday,
                  value: hm(start),
                  downLabel: l10n.openPollStartEarlier,
                  upLabel: l10n.openPollStartLaterBy5,
                  onDown: () => _setStart(start - 5),
                  onUp: () => _setStart(start + 5),
                ),
              ],
              const SizedBox(height: 20),
              Divider(height: 1, thickness: 1, color: c.border),
              const SizedBox(height: 20),
              _StepperRow(
                label: l10n.openPollEnd,
                sublabel: l10n.openPollStaysOpen(
                  l10n.durationMinutes(_length),
                ),
                value: hm(end),
                downLabel: l10n.openPollEndEarlier,
                upLabel: l10n.openPollEndLater,
                downEnabled: _length > OpenPollScreen.minMinutes,
                upEnabled: end + 5 <= OpenPollScreen.lastClose,
                onDown: () => _setLength(_length - 5),
                onUp: () => _setLength(_length + 5),
              ),
              const SizedBox(height: 12),
              Semantics(
                label: l10n.openPollQuickLength,
                container: true,
                child: Row(
                  children: [
                    for (final (i, m) in const [10, 15, 30, 45].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _LengthChip(
                          label: l10n.openPollPlusMinutes(m),
                          selected: _length == m,
                          onTap: () => _setLength(m),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              for (final (i, (label, value)) in summary.indexed)
                Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : Border(top: BorderSide(color: c.border)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Note(_later ? l10n.openPollLaterNote : l10n.openPollNowNote),
      ],
    );
    final footer = PrimaryCtaButton(
      label: _later ? l10n.openPollScheduleCta(hm(start)) : l10n.openPollNowCta,
      busy: _busy,
      onPressed: _next,
    );
    return (body, footer);
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.step,
    required this.labels,
    required this.onBack,
    required this.onClose,
  });

  final String title;
  final String subtitle;
  final int step;
  final List<String> labels;
  final VoidCallback? onBack;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 44,
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: onBack,
                  icon: Icon(Icons.chevron_left, size: 26, color: c.ink2),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
              SizedBox.square(
                dimension: 44,
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: onClose,
                  icon: Icon(Icons.close, size: 22, color: c.ink2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: l10n.openPollProgress(step + 1, labels.length),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  for (final (i, label) in labels.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: i <= step ? c.accent : c.border,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label,
                              style: TextStyle(
                                color: i <= step ? c.ink : c.ink3,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two-way pill choice that fills the width (the shared [PillSegmented]
/// sizes to its labels, which can be too wide here).
class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String> onSelected;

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
          children: [
            for (final (value, text) in options)
              Expanded(
                child: Semantics(
                  button: true,
                  inMutuallyExclusiveGroup: true,
                  selected: value == selected,
                  child: GestureDetector(
                    onTap: () => onSelected(value),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value == selected
                            ? c.surface
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: value == selected
                            ? const [
                                BoxShadow(
                                  color: Color(0x1F000000),
                                  blurRadius: 3,
                                  offset: Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: value == selected ? c.ink : c.ink3,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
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

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                color: c.ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.48,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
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

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: LunchlyColors.of(context).ink3,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.5,
    ),
  );
}

class _DashedAction extends StatelessWidget {
  const _DashedAction({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: c.border2, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: c.accentInk),
              ),
              const SizedBox(width: 16),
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
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceCheckRow extends StatelessWidget {
  const _PlaceCheckRow({
    required this.place,
    required this.selected,
    required this.onTap,
  });

  final Place place;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final meta = candidateMeta(AppLocalizations.of(context), place);
    return Semantics(
      checked: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: selected ? c.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected ? c.accent : c.border2,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check, size: 16, color: c.onAccent)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Label   − 14:30 +" (like the schedule editor).
class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.downLabel,
    required this.upLabel,
    required this.onDown,
    required this.onUp,
    this.sublabel,
    this.downEnabled = true,
    this.upEnabled = true,
  });

  final String label;
  final String? sublabel;
  final String value;
  final String downLabel;
  final String upLabel;
  final VoidCallback onDown;
  final VoidCallback onUp;
  final bool downEnabled;
  final bool upEnabled;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    Widget button(String text, String semantic, bool enabled, VoidCallback f) =>
        Semantics(
          button: true,
          enabled: enabled,
          label: semantic,
          child: ExcludeSemantics(
            child: SizedBox.square(
              dimension: 40,
              child: TextButton(
                onPressed: f,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                  backgroundColor: c.surface,
                  foregroundColor: enabled ? c.ink : c.border2,
                ),
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        );
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: sublabel == null ? c.ink3 : c.ink,
                  fontSize: sublabel == null ? 13 : 16,
                  fontWeight: sublabel == null
                      ? FontWeight.w500
                      : FontWeight.w700,
                ),
              ),
              if (sublabel != null)
                Text(
                  sublabel!,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              button('−', downLabel, downEnabled, onDown),
              SizedBox(
                width: 64,
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              button('+', upLabel, upEnabled, onUp),
            ],
          ),
        ),
      ],
    );
  }
}

class _LengthChip extends StatelessWidget {
  const _LengthChip({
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
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accentSoft : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? c.accent : c.border,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? c.accentInk : c.ink2,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
