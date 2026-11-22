import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../group/group_setup_flow.dart';
import '../history/history_repository.dart';
import '../history/history_screen.dart';
import '../menu/menu_flow_screen.dart';
import '../menu/menu_repository.dart';
import '../places/places_repository.dart';
import '../places/place_search_screen.dart';
import '../places/place_widgets.dart';
import '../places/places_screen.dart';
import '../poll/poll_repository.dart';
import '../poll/step2_sheets.dart';
import '../poll/step2_view.dart';
import '../poll/today_controller.dart';
import '../poll/today_view.dart';
import 'group_switcher_sheet.dart';
import 'profile_sheet.dart';

/// App shell for the active group (design boards 1/14): header with the group
/// switcher, date, poll time and who voted; today's poll; and the status bar
/// at the bottom.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.profile,
    required this.memberships,
    required this.active,
    required this.repository,
    required this.pollRepository,
    required this.placesRepository,
    required this.menuRepository,
    required this.historyRepository,
    required this.onGroupSelected,
    required this.onGroupsChanged,
    this.clock = DateTime.now,
  });

  final Profile profile;
  final List<Membership> memberships;
  final Membership active;
  final GroupRepository repository;
  final PollRepository pollRepository;
  final PlacesRepository placesRepository;
  final MenuRepository menuRepository;
  final HistoryRepository historyRepository;
  final ValueChanged<Group> onGroupSelected;
  final VoidCallback onGroupsChanged;

  /// Injectable for tests.
  final DateTime Function() clock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TodayController _today;
  Timer? _ticker;
  bool _profileOpen = false;
  bool _groupsOpen = false;

  @override
  void initState() {
    super.initState();
    _today = TodayController(
      group: widget.active.group,
      polls: widget.pollRepository,
      groups: widget.repository,
      clock: widget.clock,
    )..load();
    // Keeps the countdown current, and picks up the poll opening/closing.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => _today.tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _today.dispose();
    super.dispose();
  }

  Future<void> _vote(Step1Choice choice) async {
    final l10n = AppLocalizations.of(context);
    if (_today.isAbsent) {
      showMessage(context, l10n.absentBlocksVote);
      return;
    }
    if (_today.myVote == choice) return;
    try {
      await _today.vote(choice);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _addMenu() async {
    await startMenuUpload(
      context,
      repository: widget.menuRepository,
      memberships: widget.memberships,
      groupId: widget.active.group.id,
      myName: widget.profile.displayName,
      clock: widget.clock,
    );
    // Realtime normally delivers the new menu; this covers a missed event.
    if (mounted) unawaited(_today.load());
  }

  /// Step 2 needs the user to be joining today.
  bool _blockedByAbsence() {
    if (!_today.isAbsent) return false;
    showMessage(context, AppLocalizations.of(context).absentBlocksVote);
    return true;
  }

  Future<void> _approve(Candidate cand) async {
    if (_blockedByAbsence()) return;
    try {
      await _today.setApproval(
        cand.place.id,
        !_today.approvedByMe(cand.place.id),
      );
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _superLike(Candidate cand) async {
    if (_blockedByAbsence()) return;
    final l10n = AppLocalizations.of(context);
    final undo = _today.mySuperLike == cand.place.id;
    if (!undo) {
      switch (_today.superBlock) {
        case SuperBlock.vetoedToday:
          showMessage(context, l10n.superBlockedVeto);
          return;
        case SuperBlock.usedThisWeek:
          showMessage(context, l10n.superBlockedWeek);
          return;
        case null:
          break;
      }
    }
    try {
      await _today.setSuperLike(undo ? null : cand.place.id);
      if (mounted) {
        showMessage(
          context,
          undo ? l10n.superUndoneToast : l10n.superLikedToast(cand.place.name),
        );
      }
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _veto(Candidate cand) async {
    if (_blockedByAbsence()) return;
    final l10n = AppLocalizations.of(context);
    switch (_today.vetoBlock) {
      case VetoBlock.superLikedToday:
        showMessage(context, l10n.vetoBlockedSuper);
        return;
      case VetoBlock.usedThisWeek:
        showMessage(context, l10n.vetoBlockedWeek);
        return;
      case VetoBlock.lastPlace:
        showMessage(context, l10n.vetoBlockedLast);
        return;
      case null:
        break;
    }
    final confirmed = await VetoSheet.show(
      context,
      place: cand.place,
      points: _today.scoreOf(cand.place.id),
    );
    if (!confirmed || !mounted) return;
    try {
      await _today.veto(cand.place.id);
      if (mounted) showMessage(context, l10n.vetoedToast);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _propose() async {
    if (_blockedByAbsence()) return;
    final l10n = AppLocalizations.of(context);
    final poll = _today.snapshot?.poll;
    if (poll == null) return;
    final onToday = {for (final c in _today.snapshot!.candidates) c.place.id};
    final choice = await ProposeSheet.show(
      context,
      groupId: widget.active.group.id,
      repository: widget.placesRepository,
      onToday: onToday,
      myProposal: _today.myProposal,
      now: widget.clock(),
    );
    if (!mounted) return;
    switch (choice) {
      case ProposePlace(:final place):
        try {
          await widget.placesRepository.propose(poll.id, place.id);
          if (mounted) {
            showMessage(context, l10n.placeProposedToast(place.name));
          }
          await _today.load();
        } catch (e, st) {
          if (mounted) showError(context, e, st);
        }
      case ProposeSearch():
        final places = await widget.placesRepository.fetchPlaces(
          widget.active.group.id,
        );
        if (!mounted) return;
        await PlaceSearchScreen.push(
          context,
          group: widget.active.group,
          repository: widget.placesRepository,
          googleIdsInList: {
            for (final p in places)
              if (p.googlePlaceId != null) p.googlePlaceId!,
          },
          today: TodayShortlist(
            openPollId: poll.id,
            placeIds: onToday,
            myProposal: _today.myProposal,
          ),
        );
        await _today.load();
      case null:
        break;
    }
  }

  Future<void> _setAbsent(bool absent) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _today.setAbsent(absent);
      if (mounted) {
        showMessage(context, absent ? l10n.absentMarked : l10n.imInToast);
      }
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _openGroups() async {
    setState(() => _groupsOpen = true);
    final result = await GroupSwitcherSheet.show(
      context,
      memberships: widget.memberships,
      active: widget.active,
      repository: widget.repository,
    );
    if (!mounted) return;
    setState(() => _groupsOpen = false);
    switch (result) {
      case SwitchTo(:final group):
        if (group.id == widget.active.group.id) return;
        showMessage(
          context,
          AppLocalizations.of(context).switchedToGroup(group.name),
        );
        widget.onGroupSelected(group);
      case OpenSetup(:final step):
        final group = await GroupSetupFlow.push(
          context,
          widget.repository,
          step,
        );
        if (group != null) widget.onGroupSelected(group);
      case null:
        break;
    }
  }

  Future<void> _openProfile() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _profileOpen = true);
    await ProfileSheet.show(
      context,
      profile: widget.profile,
      active: widget.active,
      repository: widget.repository,
      onLeftGroup: widget.onGroupsChanged,
      onGroupChanged: widget.onGroupsChanged,
      absent: _today.snapshot == null ? null : _today.isAbsent,
      onSetAbsent: _today.snapshot == null ? null : _today.setAbsent,
      onOpenPlaces: () => PlacesScreen.push(
        context,
        group: widget.active.group,
        repository: widget.placesRepository,
      ),
      onForceClose: _today.phase == TodayPhase.open
          ? () async {
              await _today.forceClose();
              if (mounted) showMessage(context, l10n.pollClosedToast);
            }
          : null,
    );
    if (mounted) setState(() => _profileOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _today,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final group = widget.active.group;
    final now = widget.clock();
    final phase = _today.phase;
    final poll = _today.snapshot?.poll;
    final closesAt =
        poll?.closesAt ??
        DateTime(
          now.year,
          now.month,
          now.day,
          group.pollClose.hour,
          group.pollClose.minute,
        );
    final minutesLeft = minutesUntil(now, closesAt);
    final next = _today.nextPollAt;

    final (pillTime, pillSub) = switch (phase) {
      TodayPhase.loading => (hhmmOf(closesAt), '· …'),
      TodayPhase.noPoll => (
        _today.todaySkip != null ? l10n.pillHoliday : l10n.pillNoPoll,
        '',
      ),
      TodayPhase.before ||
      TodayPhase.opening => (hhmm(group.pollOpen), l10n.pillOpens),
      TodayPhase.open => (hhmmOf(closesAt), l10n.pillMinutesLeft(minutesLeft)),
      TodayPhase.closed => (
        hhmmOf(poll?.closedAt ?? closesAt),
        l10n.pillClosed,
      ),
    };

    final (barStrong, barText, barDot, barGlow) = switch (phase) {
      TodayPhase.loading => (l10n.statusLoading, '', c.ink3, null),
      TodayPhase.noPoll => (l10n.statusNoPoll, '', c.gold, null),
      TodayPhase.before => (
        l10n.statusBeforeStrong,
        l10n.statusBeforeText(hhmm(group.pollOpen)),
        c.ink3,
        null,
      ),
      TodayPhase.opening => (l10n.statusOpeningStrong, '', c.accent, null),
      TodayPhase.open when _today.isAbsent => (
        l10n.statusWatchingStrong,
        l10n.statusWatchingText,
        c.live,
        c.live,
      ),
      TodayPhase.open when _today.myVote != null => (
        l10n.statusVotedStrong,
        l10n.statusVotedText,
        c.live,
        c.live,
      ),
      TodayPhase.open => (
        l10n.statusNotVotedStrong,
        l10n.statusOpenText(minutesLeft),
        c.accent,
        c.accent,
      ),
      TodayPhase.closed => (
        l10n.statusClosedStrong,
        next == null
            ? ''
            : l10n.statusClosedText(_dayLabel(l10n, now, next), hhmmOf(next)),
        c.ink3,
        null,
      ),
    };

    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat('EEEE, d MMMM', locale).format(now);
    final showVoters =
        _today.snapshot?.poll != null &&
        (phase == TodayPhase.open || phase == TodayPhase.closed);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _GroupPill(
                        group: group,
                        pressed: _groupsOpen,
                        onTap: _openGroups,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.historyTooltip,
                    onPressed: () => HistoryScreen.push(
                      context,
                      group: widget.active.group,
                      repository: widget.historyRepository,
                    ),
                    icon: Icon(Icons.history, color: c.ink2),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: l10n.profileTooltip,
                    onPressed: _openProfile,
                    icon: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _profileOpen ? c.accent : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: ProfileAvatar(
                        profile: widget.profile,
                        repository: widget.repository,
                        size: 32,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              date,
                              style: TextStyle(
                                color: c.ink3,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Semantics(
                              header: true,
                              child: Text(
                                l10n.homeTitle,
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
                      ),
                      _TimePill(time: pillTime, sub: pillSub),
                    ],
                  ),
                  if (showVoters) ...[
                    const SizedBox(height: 12),
                    VotersRow(
                      controller: _today,
                      repository: widget.repository,
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _today.load,
                child: TodayBody(
                  controller: _today,
                  repository: widget.repository,
                  onVote: _vote,
                  onSetAbsent: _setAbsent,
                  onAddMenu: _addMenu,
                  step2: Step2Actions(
                    approve: _approve,
                    superLike: _superLike,
                    veto: _veto,
                    propose: _propose,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: switch (_resultFooter(phase, poll)) {
        final Widget footer => footer,
        null => _StatusBar(
          strong: barStrong,
          text: barText,
          dot: barDot,
          glow: barGlow,
        ),
      },
    );
  }
}

extension on _HomeScreenState {
  /// After the poll closes: directions to the winner, or "enjoy your meal"
  /// for the cafeteria (design: Result footer). Null keeps the status bar.
  Widget? _resultFooter(TodayPhase phase, Poll? poll) {
    if (phase != TodayPhase.closed || poll == null || !poll.isClosed) {
      return null;
    }
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final Widget child;
    switch (poll.outcome) {
      case PollOutcome.outside:
        final winner = _today.snapshot!.candidates
            .where((c) => c.place.id == poll.winnerPlaceId)
            .firstOrNull;
        if (winner == null) return null;
        final walk = winner.place.walkMinutes;
        child = FilledButton.icon(
          onPressed: () => openDirections(winner.place),
          icon: const Icon(Icons.near_me_outlined, size: 20),
          label: Text(
            walk == null
                ? l10n.placeDirections
                : l10n.directionsWithWalk(l10n.durationMinutes(walk)),
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            shape: const StadiumBorder(),
            backgroundColor: c.accent,
            foregroundColor: c.onAccent,
            textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case PollOutcome.cafeteria:
        child = SizedBox(
          height: 56,
          child: Center(
            child: Text(
              l10n.enjoyMeal,
              style: TextStyle(
                color: c.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      default:
        return null;
    }
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: child,
        ),
      ),
    );
  }
}

class _GroupPill extends StatelessWidget {
  const _GroupPill({
    required this.group,
    required this.pressed,
    required this.onTap,
  });

  final Group group;
  final bool pressed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).switchGroupTo(group.name),
      excludeSemantics: true,
      child: Material(
        color: pressed ? c.surface2 : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GroupBadge(group: group, size: 28),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.keyboard_arrow_down, size: 20, color: c.ink3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimePill extends StatelessWidget {
  const _TimePill({required this.time, required this.sub});

  final String time;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 16, color: c.accent),
          const SizedBox(width: 6),
          Text(
            time,
            style: TextStyle(
              color: c.ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(width: 4),
            Text(
              sub,
              style: TextStyle(
                color: c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.strong,
    required this.text,
    required this.dot,
    this.glow,
  });

  final String strong;
  final String text;
  final Color dot;

  /// Halo color around the dot; none when null.
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dot,
                  shape: BoxShape.circle,
                  boxShadow: glow == null
                      ? null
                      : [
                          BoxShadow(
                            color: glow!.withValues(alpha: 0.15),
                            spreadRadius: 4,
                          ),
                        ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: strong,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (text.isNotEmpty) TextSpan(text: ' $text'),
                    ],
                  ),
                  style: TextStyle(
                    color: c.ink2,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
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

/// "yarın" for tomorrow, the weekday within the coming week, else the date.
String _dayLabel(AppLocalizations l10n, DateTime now, DateTime day) {
  final today = DateTime(now.year, now.month, now.day);
  // Rounded, so a day shortened by a clock change still counts as one.
  final days =
      (DateTime(day.year, day.month, day.day).difference(today).inHours / 24)
          .round();
  if (days == 1) return l10n.tomorrow;
  return DateFormat(days < 7 ? 'EEEE' : 'd MMMM', l10n.localeName).format(day);
}
