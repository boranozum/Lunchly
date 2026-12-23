import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../group/group_setup_flow.dart';
import '../history/history_repository.dart';
import '../history/history_screen.dart';
import '../rating/rating_repository.dart';
import '../menu/menu_flow_screen.dart';
import '../menu/menu_repository.dart';
import '../menu/menu_widgets.dart' show MenuImage;
import '../menu/share_intake.dart';
import '../places/places_repository.dart';
import '../places/place_search_screen.dart';
import '../places/place_widgets.dart';
import '../places/places_screen.dart';
import '../poll/open_poll_screen.dart';
import '../poll/cars_view.dart' show CarDriverFooter;
import '../poll/poll_repository.dart';
import '../poll/step2_sheets.dart';
import '../poll/step2_view.dart';
import '../poll/today_controller.dart';
import '../poll/today_view.dart';
import '../settings/group_settings_screen.dart';
import '../update/update_gate.dart';
import '../whats_new/feature_tour.dart';
import '../whats_new/release_notes.dart';
import '../whats_new/whats_new_sheet.dart';
import 'car_sheet.dart';
import 'group_sheet.dart';
import 'profile_sheet.dart';
import 'schedule_sheet.dart';

/// App shell for the active group (design boards 1/33): header with the group
/// switcher, date, the poll time pill (opens the schedule) and who voted;
/// today's poll; and, once it's decided, the result footer.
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
    required this.ratingRepository,
    required this.onGroupSelected,
    required this.onGroupsChanged,
    this.onGroupSwitchedInSheet,
    this.openGroupSheet = false,
    this.shareIntake,
    this.releaseNotes,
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
  final RatingRepository ratingRepository;
  final ValueChanged<Group> onGroupSelected;
  final VoidCallback onGroupsChanged;

  /// Switches to a group picked in the group sheet; the next home screen is
  /// expected to reopen the sheet (see [openGroupSheet]). Defaults to
  /// [onGroupSelected].
  final ValueChanged<Group>? onGroupSwitchedInSheet;

  /// Opens the group sheet on start: the user just switched groups in it.
  final bool openGroupSheet;

  /// Images shared into Lunchly (F-50); defaults to [ShareIntake.instance].
  final ShareIntake? shareIntake;

  /// Shows "Yenilikler" once after an update; null shows nothing (tests).
  final ReleaseNotesService? releaseNotes;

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
  bool _scheduleOpen = false;

  @override
  void initState() {
    super.initState();
    _today = TodayController(
      group: widget.active.group,
      polls: widget.pollRepository,
      groups: widget.repository,
      clock: widget.clock,
    )..onSyncRejected = _onSyncRejected;
    unawaited(_today.load().then((_) => _maybeShowWhatsNew()));
    // Keeps the countdown current, and picks up the poll opening/closing.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => _today.tick());
    if (widget.openGroupSheet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openGroups();
      });
    }
  }

  /// "Yenilikler" after an update (design frames 1–4), once today's poll
  /// has loaded. Not over a poll waiting for my vote, or over a sheet that's
  /// already open: then it waits for the next launch.
  Future<void> _maybeShowWhatsNew() async {
    final service = widget.releaseNotes;
    if (service == null || !mounted || widget.openGroupSheet) return;
    final waitingForMe =
        _today.phase == TodayPhase.open &&
        _today.myVote == null &&
        !_today.isAbsent &&
        !_today.isWatching;
    if (waitingForMe || _groupsOpen || _profileOpen || _scheduleOpen) return;
    try {
      final notes = await service.unseen();
      if (notes.isEmpty || !mounted) return;
      await service.markShown(notes);
      // A big feature's tour first (design 136–140), then the list.
      final pages = tourPagesFor(
        notes,
        admin: widget.active.isAdmin,
        carSeatsEnabled: widget.active.group.carSeatsEnabled,
        hasCar: widget.profile.carSeats != null,
      );
      if (pages.isNotEmpty && mounted) {
        // Reloading the groups replaces this screen, so a change made from
        // the tour reloads only once the tour and the list are done. The
        // actions open from the tour's own context.
        final profile = widget.profile;
        final repository = widget.repository;
        final reload = widget.onGroupsChanged;
        var changed = false;
        GroupSheetResult? sheetResult;
        try {
          await FeatureTourScreen.show(
            context,
            pages: pages,
            note: notes.first,
            myName: profile.displayName,
            group: widget.active.group,
            // The home screen can be replaced while the tour is open (a
            // notification opens another group, say): then the actions
            // that need it do nothing, and the tour just moves on.
            actions: TourActions(
              onGroupSheet: (ctx) async {
                if (!mounted) return;
                sheetResult = await _showGroupSheet(
                  ctx,
                  onChanged: () => changed = true,
                );
              },
              onTransport: (ctx) async {
                if (!mounted) return;
                await _pushGroupSettings(
                  ctx,
                  openTravel: true,
                  onChanged: () => changed = true,
                );
              },
              onCarProfile: (ctx) async {
                final saved = await CarSheet.show(
                  ctx,
                  profile: profile,
                  repository: repository,
                );
                if (saved != null) changed = true;
              },
            ),
          );
          if (mounted) {
            await WhatsNewSheet.show(context, notes: notes, service: service);
          }
        } finally {
          if (changed) reload();
        }
        // A group picked or set up from the sheet, once the tour is done.
        if (!changed && mounted) await _handleGroupResult(sheetResult);
        return;
      }
      if (mounted) {
        await WhatsNewSheet.show(context, notes: notes, service: service);
      }
    } catch (_) {
      // A changelog isn't worth an error message.
    }
  }

  /// A vote queued offline was refused by the server once it got there
  /// (e.g. the poll closed meanwhile); it's been dropped.
  void _onSyncRejected(Object error) {
    if (mounted) showError(context, error);
  }

  /// Super-likes, vetoes, proposals and absences aren't queued offline.
  bool _blockedOffline() {
    if (!_today.isOffline) return false;
    showMessage(context, AppLocalizations.of(context).offlineNeedsConnection);
    return true;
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
    unawaited(HapticFeedback.selectionClick());
    final joining = _today.isWatching;
    try {
      await _today.vote(choice);
      if (joining && mounted) showMessage(context, l10n.watcherJoinedToast);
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

  /// Opens today's poll by hand (admins): warns first on a day the schedule
  /// skips, then the three steps.
  Future<void> _openPoll() async {
    if (_blockedOffline()) return;
    final l10n = AppLocalizations.of(context);
    if (_today.todayIsOff) {
      final skip = _today.todaySkip;
      final go = await OffDayWarningSheet.show(
        context,
        groupName: widget.active.group.name,
        holiday: skip == null
            ? null
            : skip.name(Localizations.localeOf(context).languageCode) ??
                  l10n.holidayFallbackTitle,
      );
      if (!go || !mounted) return;
    }
    final result = await OpenPollScreen.push(
      context,
      group: widget.active.group,
      polls: widget.pollRepository,
      places: widget.placesRepository,
      menus: widget.menuRepository,
      onAddMenu: () => startMenuUpload(
        context,
        repository: widget.menuRepository,
        memberships: widget.memberships,
        groupId: widget.active.group.id,
        myName: widget.profile.displayName,
        clock: widget.clock,
      ),
      clock: widget.clock,
    );
    if (result == null || !mounted) return;
    showMessage(context, switch (result.opensAt) {
      final at? => l10n.pollScheduledToast(hhmmOf(at)),
      null => l10n.pollOpenedToast,
    });
    await _today.load();
  }

  /// Cancels a poll opened by hand for later, before it starts.
  Future<void> _cancelScheduled() async {
    if (_blockedOffline()) return;
    final l10n = AppLocalizations.of(context);
    final ok = await confirm(
      context,
      title: l10n.scheduledCancelTitle,
      body: l10n.scheduledCancelBody,
      confirmLabel: l10n.scheduledCancelConfirm,
    );
    if (!ok || !mounted) return;
    try {
      await _today.cancelScheduled();
      if (mounted) showMessage(context, l10n.scheduledCancelledToast);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  /// Images shared from another app: straight to the menu flow with them.
  Future<void> _addSharedMenu(List<MenuImage> images) async {
    await openMenuFlow(
      context,
      repository: widget.menuRepository,
      memberships: widget.memberships,
      groupId: widget.active.group.id,
      myName: widget.profile.displayName,
      images: images,
      clock: widget.clock,
    );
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
    unawaited(HapticFeedback.selectionClick());
    final joining = _today.isWatching;
    try {
      await _today.setApproval(
        cand.place.id,
        !_today.approvedByMe(cand.place.id),
      );
      if (joining && mounted) {
        showMessage(context, AppLocalizations.of(context).watcherJoinedToast);
      }
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _superLike(Candidate cand) async {
    if (_blockedByAbsence() || _blockedOffline()) return;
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
      unawaited(HapticFeedback.lightImpact());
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
    if (_blockedByAbsence() || _blockedOffline()) return;
    final l10n = AppLocalizations.of(context);
    switch (_today.vetoBlock) {
      case VetoBlock.superLikedToday:
        showMessage(context, l10n.vetoBlockedSuper);
        return;
      case VetoBlock.usedThisWeek:
        showMessage(context, l10n.vetoBlockedWeek);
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
      unawaited(HapticFeedback.mediumImpact());
      if (mounted) showMessage(context, l10n.vetoedToast(cand.place.name));
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _propose() async {
    if (_blockedByAbsence() || _blockedOffline()) return;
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
        final List<Place> places;
        try {
          places = await widget.placesRepository.fetchPlaces(
            widget.active.group.id,
          );
        } catch (e, st) {
          if (mounted) showError(context, e, st);
          return;
        }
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
          closeOnPropose: true,
        );
        await _today.load();
      case null:
        break;
    }
  }

  Future<void> _setAbsent(bool absent) async {
    if (_blockedOffline()) return;
    final l10n = AppLocalizations.of(context);
    final watcher = _today.isWatcher;
    try {
      await _today.setAbsent(absent);
      if (mounted) {
        showMessage(
          context,
          absent
              ? l10n.absentMarked
              : watcher
              ? l10n.watcherJoinedToast
              : l10n.imInToast,
        );
      }
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  /// The group sheet (boards 33/34/88): the active group's settings, and
  /// switching to another group.
  Future<void> _openGroups() async {
    final result = await _showGroupSheet(context);
    if (mounted) await _handleGroupResult(result);
  }

  /// Shows the group sheet from [ctx] (the feature tour passes its own).
  /// [onChanged] replaces reloading the groups right away.
  Future<GroupSheetResult?> _showGroupSheet(
    BuildContext ctx, {
    VoidCallback? onChanged,
  }) async {
    final l10n = AppLocalizations.of(ctx);
    final changed = onChanged ?? widget.onGroupsChanged;
    setState(() => _groupsOpen = true);
    final result = await GroupSheet.show(
      ctx,
      memberships: widget.memberships,
      active: widget.active,
      repository: widget.repository,
      onLeftGroup: changed,
      onGroupChanged: changed,
      status: _today.myDayStatus,
      onSetAbsent: _today.snapshot == null ? null : _today.setAbsent,
      onSetWatcher: _today.snapshot == null ? null : _today.setWatcher,
      onOpenPlaces: ({themesEnabled}) => PlacesScreen.push(
        ctx,
        group: widget.active.group.withThemes(
          themesEnabled ?? widget.active.group.themesEnabled,
        ),
        repository: widget.placesRepository,
      ),
      onForceClose: _today.phase == TodayPhase.open
          ? () async {
              await _today.forceClose();
              if (mounted) showMessage(context, l10n.pollClosedToast);
            }
          : null,
    );
    if (mounted) setState(() => _groupsOpen = false);
    return result;
  }

  Future<void> _handleGroupResult(GroupSheetResult? result) async {
    switch (result) {
      case SwitchTo(:final group):
        if (group.id == widget.active.group.id) return;
        (widget.onGroupSwitchedInSheet ?? widget.onGroupSelected)(group);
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

  /// The time pill's sheet (boards 86/87): today's window and the next polls.
  Future<void> _openSchedule() async {
    setState(() => _scheduleOpen = true);
    await ScheduleSheet.show(
      context,
      controller: _today,
      clock: widget.clock,
      onEditTimes: widget.active.isAdmin ? _openGroupSettings : null,
    );
    if (mounted) setState(() => _scheduleOpen = false);
  }

  /// Closes the schedule sheet and opens group settings in its place.
  void _openGroupSettings() {
    Navigator.of(context).pop();
    _pushGroupSettings(context);
  }

  /// Group settings; with [openTravel], straight on Ulaşım (the cars switch).
  /// [onChanged] defaults to reloading the groups, which replaces this
  /// screen; the feature tour defers that.
  Future<void> _pushGroupSettings(
    BuildContext context, {
    bool openTravel = false,
    VoidCallback? onChanged,
  }) {
    final group = widget.active.group;
    final places = widget.placesRepository;
    final reload = widget.onGroupsChanged;
    return GroupSettingsScreen.push(
      context,
      group: group,
      repository: widget.repository,
      onChanged: onChanged ?? reload,
      onLeft: reload,
      onOpenPlaces: ({themesEnabled}) => PlacesScreen.push(
        context,
        group: group.withThemes(themesEnabled ?? group.themesEnabled),
        repository: places,
      ),
      openTravel: openTravel,
    );
  }

  Future<void> _openProfile() async {
    setState(() => _profileOpen = true);
    await ProfileSheet.show(
      context,
      profile: widget.profile,
      repository: widget.repository,
      group: widget.active.group,
      onProfileChanged: widget.onGroupsChanged,
    );
    if (mounted) setState(() => _profileOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    return ShareIntakeListener(
      intake: widget.shareIntake ?? ShareIntake.instance,
      onImages: _addSharedMenu,
      child: ListenableBuilder(
        listenable: _today,
        builder: (context, _) => _build(context),
      ),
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

    final (pillTime, pillSub) = switch (phase) {
      TodayPhase.loading => (hhmmOf(closesAt), '· …'),
      TodayPhase.noPoll => (
        _today.todaySkip != null ? l10n.pillHoliday : l10n.pillNoPoll,
        '',
      ),
      TodayPhase.before ||
      TodayPhase.opening => (hhmm(group.pollOpen), l10n.pillOpens),
      TodayPhase.scheduled => (
        hhmmOf(poll?.opensAt ?? closesAt),
        l10n.pillOpens,
      ),
      TodayPhase.open => (
        hhmmOf(closesAt),
        // Offline, a countdown would pass for live data.
        switch (_today.syncedAt) {
          final synced? when _today.isOffline => l10n.pillLastSync(
            hhmmOf(synced),
          ),
          _ => l10n.pillMinutesLeft(minutesLeft),
        },
      ),
      TodayPhase.closed => (
        hhmmOf(poll?.closedAt ?? closesAt),
        l10n.pillClosed,
      ),
    };

    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat('EEEE, d MMMM', locale).format(now);
    final showVoters =
        _today.snapshot?.poll != null &&
        (phase == TodayPhase.open || phase == TodayPhase.closed);

    final large = isLargeText(context);
    final inset = contentInset(context);
    final title = Column(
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
    );
    final pill = _TimePill(
      time: pillTime,
      sub: pillSub,
      // Steam dots while the group is still deciding (also when I'm out
      // today); the clock otherwise.
      live: phase == TodayPhase.open,
      pressed: _scheduleOpen,
      onTap: _openSchedule,
    );
    // Fixed above the poll, except at accessibility text sizes: there the
    // pill goes under the title and the block scrolls with the poll.
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (large) ...[
          title,
          const SizedBox(height: 12),
          pill,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: title),
              // Leaves the title room when the pill reads long (offline:
              // "· son veri 11:02").
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: pill,
              ),
            ],
          ),
        if (showVoters) ...[
          // The row is 44 tall for tapping; this keeps its avatars where
          // they were.
          const SizedBox(height: 2),
          VotersRow(
            controller: _today,
            repository: widget.repository,
            isAdmin: widget.active.isAdmin,
          ),
        ],
      ],
    );

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(12 + inset, 8, 20 + inset, 0),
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
            // A newer build is out (design frames 10–11).
            Padding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: const UpdateBanner(),
            ),
            if (!large)
              Padding(
                padding: EdgeInsets.fromLTRB(20 + inset, 12, 20 + inset, 16),
                child: titleBlock,
              ),
            Expanded(
              child: LunchlyRefreshIndicator(
                onRefresh: _today.load,
                child: TodayBody(
                  header: large ? titleBlock : null,
                  controller: _today,
                  repository: widget.repository,
                  onVote: _vote,
                  onSetAbsent: _setAbsent,
                  onAddMenu: _addMenu,
                  ratings: widget.ratingRepository,
                  isAdmin: widget.active.isAdmin,
                  onOpenTransport: widget.active.isAdmin
                      ? () => _pushGroupSettings(context, openTravel: true)
                      : null,
                  onOpenPoll: widget.active.isAdmin ? _openPoll : null,
                  onCancelScheduled: widget.active.isAdmin
                      ? _cancelScheduled
                      : null,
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
      bottomNavigationBar: _bottomBar(phase, poll),
    );
  }
}

extension on _HomeScreenState {
  /// The offline bar (F-103) above the result footer; either can be missing.
  Widget? _bottomBar(TodayPhase phase, Poll? poll) {
    final result = _resultFooter(phase, poll);
    if (!_today.isOffline && !_today.refreshFailed) return result;
    final offline = _today.isOffline
        ? _OfflineBar(pending: _today.pendingCount, safeBottom: result == null)
        : _RefreshFailedBar(
            syncedAt: _today.syncedAt,
            onRetry: _today.load,
            safeBottom: result == null,
          );
    if (result == null) return offline;
    return Column(mainAxisSize: MainAxisSize.min, children: [offline, result]);
  }

  /// After the poll closes: directions to the winner, or "enjoy your meal"
  /// for the cafeteria (design: Result footer). Null for no footer.
  Widget? _resultFooter(TodayPhase phase, Poll? poll) {
    if (phase != TodayPhase.closed || poll == null || !poll.isClosed) {
      return null;
    }
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final Widget child;
    switch (poll.outcome) {
      case PollOutcome.outside when CarDriverFooter.applies(_today):
        child = CarDriverFooter(controller: _today);
      case PollOutcome.outside:
        final winner = _today.snapshot!.candidates
            .where((c) => c.place.id == poll.winnerPlaceId)
            .firstOrNull;
        if (winner == null) return null;
        final walk = winner.place.travelMinutes;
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
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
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
          padding: EdgeInsets.symmetric(
            horizontal: 20 + contentInset(context),
            vertical: 16,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// "Çevrimdışı · 2 değişiklik bağlanınca gönderilecek" (design board 8).
class _OfflineBar extends StatelessWidget {
  const _OfflineBar({required this.pending, required this.safeBottom});

  final int pending;

  /// Pads for the home indicator: nothing sits below the bar.
  final bool safeBottom;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.warnSoft,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          bottom: safeBottom,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 20 + contentInset(context),
              vertical: 16,
            ),
            child: Row(
              children: [
                Icon(Icons.wifi_off, size: 16, color: c.warn),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: l10n.offlineLabel,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: ' ${l10n.offlinePending(pending)}'),
                      ],
                    ),
                    style: TextStyle(
                      color: c.warn,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A refresh failed with a server error: says how old the screen is, and
/// tries again. (Offline has its own bar, and retries by itself.)
class _RefreshFailedBar extends StatelessWidget {
  const _RefreshFailedBar({
    required this.syncedAt,
    required this.onRetry,
    required this.safeBottom,
  });

  final DateTime? syncedAt;
  final VoidCallback onRetry;

  /// Pads for the home indicator: nothing sits below the bar.
  final bool safeBottom;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final at = syncedAt;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.warnSoft,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          bottom: safeBottom,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 20 + contentInset(context),
              vertical: 8,
            ),
            child: Row(
              children: [
                Icon(Icons.sync_problem, size: 16, color: c.warn),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    at == null
                        ? l10n.loadFailed
                        : l10n.refreshFailed(hhmmOf(at)),
                    style: TextStyle(
                      color: c.warn,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(foregroundColor: c.warn),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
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

/// Today's poll time; tapping it opens the schedule sheet.
class _TimePill extends StatelessWidget {
  const _TimePill({
    required this.time,
    required this.sub,
    required this.pressed,
    required this.onTap,
    this.live = false,
  });

  final String time;
  final String sub;

  /// The poll is open and taking votes: the clock gives way to the logo's
  /// looping steam dots (still under reduced motion).
  final bool live;
  final bool pressed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.scheduleTitle,
      value: sub.isEmpty ? time : '$time $sub',
      excludeSemantics: true,
      child: Material(
        color: pressed ? c.accentSoft : c.surface,
        shape: StadiumBorder(
          side: BorderSide(color: pressed ? c.accent : c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (live)
                  const LunchlyDots(width: 20)
                else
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
                  Flexible(
                    child: Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(Icons.keyboard_arrow_down, size: 16, color: c.ink3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
