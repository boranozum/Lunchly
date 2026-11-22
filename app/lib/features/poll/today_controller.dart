import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart'
    show ChangeNotifier, TimeOfDay, VoidCallback;

import '../group/group_repository.dart';
import 'poll_repository.dart';

/// The Step 2 lead while the poll is open: one [leaderId] (and the rule that
/// put it ahead of a place with the same score, if any), or places [tied]
/// until closing draws one of them, or neither before any approval.
class Step2Standing {
  const Step2Standing({this.leaderId, this.decidedBy, this.tied = const {}});

  final int? leaderId;
  final TieBreak? decidedBy;
  final Set<int> tied;
}

/// One entry in the schedule sheet's list: a poll day, a holiday, or a run of
/// days off from [from] to [until].
class ScheduleDay {
  const ScheduleDay(this.from, {this.until, this.holiday});

  final DateTime from;
  final DateTime? until;
  final SkipDay? holiday;

  bool get isDayOff => until != null || holiday != null;
}

/// Where today stands for the active group.
enum TodayPhase {
  /// First load.
  loading,

  /// Not a workday, or a holiday.
  noPoll,

  /// Before the open time.
  before,

  /// The open time has passed but the poll isn't there yet (the schedule runs
  /// once a minute).
  opening,

  open,
  closed,
}

/// Loads today's poll for one group, keeps it live with Realtime, and casts
/// votes optimistically.
class TodayController extends ChangeNotifier {
  TodayController({
    required this.group,
    required this.polls,
    required this.groups,
    required this.clock,
  });

  final Group group;
  final PollRepository polls;
  final GroupRepository groups;
  final DateTime Function() clock;

  TodaySnapshot? _snapshot;
  Object? _error;
  bool _disposed = false;
  Timer? _debounce;
  VoidCallback? _unwatch;
  int? _watchedPollId;
  bool _watching = false;

  TodaySnapshot? get snapshot => _snapshot;
  Object? get error => _error;
  String get myId => polls.myId;

  DateTime get _today => dateOnly(clock());

  Future<void> load() async {
    try {
      final snapshot = await polls.fetchToday(group.id, _today);
      if (_disposed) return;
      _snapshot = snapshot;
      _error = null;
      _rewatch(snapshot.poll?.id);
    } catch (e) {
      if (_disposed) return;
      _error = e;
    }
    notifyListeners();
  }

  /// Coalesces bursts of Realtime events into one reload.
  void refreshSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), load);
  }

  void _rewatch(int? pollId) {
    if (_watching && pollId == _watchedPollId) return;
    _unwatch?.call();
    _watching = true;
    _watchedPollId = pollId;
    _unwatch = polls.watch(group.id, pollId: pollId, onChange: refreshSoon);
  }

  /// Called every ~30 s. Reloads when the server is about to change state:
  /// the poll should have opened, or should have closed.
  void tick() {
    final phase = this.phase;
    final poll = _snapshot?.poll;
    final overdue = poll != null && !poll.isClosed && !poll.isOpenAt(clock());
    if (phase == TodayPhase.opening || overdue) load();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Derived state
  // ---------------------------------------------------------------------------

  bool _isWorkday(DateTime day) =>
      group.workdays.contains(day.weekday) &&
      !(_snapshot?.skipDays.containsKey(dateOnly(day)) ?? false);

  DateTime _at(DateTime day, TimeOfDay t) =>
      DateTime(day.year, day.month, day.day, t.hour, t.minute);

  TodayPhase get phase {
    final snapshot = _snapshot;
    if (snapshot == null) return TodayPhase.loading;
    final poll = snapshot.poll;
    final now = clock();
    if (poll != null) {
      return poll.isOpenAt(now) ? TodayPhase.open : TodayPhase.closed;
    }
    if (!_isWorkday(now)) return TodayPhase.noPoll;
    if (now.isBefore(_at(now, group.pollOpen))) {
      return TodayPhase.before;
    }
    if (now.isBefore(_at(now, group.pollClose))) {
      return TodayPhase.opening;
    }
    // Window over without a poll (e.g. the group was created after it).
    return TodayPhase.noPoll;
  }

  /// Today's holiday, if that's why there is no poll.
  SkipDay? get todaySkip => _snapshot?.skipDays[_today];

  /// When the next poll opens, looking past today if today's is done.
  DateTime? get nextPollAt {
    final now = clock();
    final open = group.pollOpen;
    var day = _today;
    if (!now.isBefore(_at(day, open)) || _snapshot?.poll != null) {
      day = day.add(const Duration(days: 1));
    }
    for (var i = 0; i < PollRepository.lookahead; i++) {
      final d = DateTime(day.year, day.month, day.day + i);
      if (_isWorkday(d)) return _at(d, open);
    }
    return null;
  }

  /// The days after today for the schedule sheet, up to [polls] poll days.
  /// Consecutive days off (e.g. a weekend) share one entry; a holiday gets
  /// its own, with its name.
  List<ScheduleDay> upcoming({int polls = 4}) {
    final result = <ScheduleDay>[];
    var found = 0;
    for (var i = 1; i <= PollRepository.lookahead && found < polls; i++) {
      final d = DateTime(_today.year, _today.month, _today.day + i);
      final skip = _snapshot?.skipDays[d];
      if (_isWorkday(d)) {
        result.add(ScheduleDay(d));
        found++;
      } else if (skip != null && group.workdays.contains(d.weekday)) {
        result.add(ScheduleDay(d, holiday: skip));
      } else if (result.lastOrNull case final last?
          when last.isDayOff && last.holiday == null) {
        result[result.length - 1] = ScheduleDay(last.from, until: d);
      } else {
        result.add(ScheduleDay(d, until: d));
      }
    }
    // Trailing days off after the last poll day add nothing.
    while (result.isNotEmpty && result.last.isDayOff) {
      result.removeLast();
    }
    return result;
  }

  bool get isAbsent => _snapshot?.absent.contains(myId) ?? false;

  Step1Choice? get myVote => _snapshot?.votes[myId];

  /// Members not out today; they make up the vote count.
  List<Profile> get available => [
    for (final m in _snapshot?.members ?? const <Profile>[])
      if (!_snapshot!.absent.contains(m.id)) m,
  ];

  List<Profile> get absentMembers => [
    for (final m in _snapshot?.members ?? const <Profile>[])
      if (_snapshot!.absent.contains(m.id)) m,
  ];

  List<Profile> votersFor(Step1Choice choice) => [
    for (final m in _snapshot?.members ?? const <Profile>[])
      if (_snapshot!.votes[m.id] == choice) m,
  ];

  // ---------------------------------------------------------------------------
  // Step 2
  // ---------------------------------------------------------------------------

  List<Candidate> get candidates => [
    for (final c in _snapshot?.candidates ?? const <Candidate>[])
      if (!c.isVetoed) c,
  ];

  List<Candidate> get vetoed => [
    for (final c in _snapshot?.candidates ?? const <Candidate>[])
      if (c.isVetoed) c,
  ];

  Map<String, bool> _approvalsOf(int placeId) =>
      _snapshot?.approvals[placeId] ?? const {};

  /// Approval score: 1 per approval, 2 for a super-like.
  int scoreOf(int placeId) =>
      _approvalsOf(placeId).values
          .fold(0, (sum, isSuper) => sum + (isSuper ? 2 : 1));

  /// Who approved a place, in member order.
  List<Profile> approversOf(int placeId) {
    final ids = _approvalsOf(placeId);
    return [
      for (final m in _snapshot?.members ?? const <Profile>[])
        if (ids.containsKey(m.id)) m,
    ];
  }

  Profile? superLikerOf(int placeId) {
    final entry = _approvalsOf(placeId).entries
        .where((e) => e.value)
        .firstOrNull;
    return entry == null ? null : memberById(entry.key);
  }

  Profile? memberById(String? id) => id == null
      ? null
      : _snapshot?.members.where((m) => m.id == id).firstOrNull;

  /// Who leads while the poll is open, ranked the way closing ranks: score,
  /// then least recently visited, higher average rating, a super-like. The
  /// random draw that ends a tie at closing is left out, so places still level
  /// after those rules are shown as tied. Nothing leads before anyone
  /// approves anything.
  Step2Standing get standing {
    final top = candidates.fold(
      0,
      (best, c) => math.max(best, scoreOf(c.place.id)),
    );
    if (top == 0) return const Step2Standing();
    var level = [
      for (final c in candidates)
        if (scoreOf(c.place.id) == top) c.place.id,
    ];
    if (level.length == 1) return Step2Standing(leaderId: level.single);

    final visits = _snapshot?.lastVisits ?? const <int, DateTime>{};
    final ratings = _snapshot?.ratings ?? const <int, double>{};
    // Higher is better for each key.
    final rules = <(TieBreak, double Function(int))>[
      (
        TieBreak.lastVisit,
        (id) => switch (visits[id]) {
          final DateTime d => -d.millisecondsSinceEpoch.toDouble(),
          null => double.infinity,
        },
      ),
      (TieBreak.rating, (id) => ratings[id] ?? double.negativeInfinity),
      (TieBreak.superLike, (id) => superLikerOf(id) == null ? 0 : 1),
    ];
    for (final (rule, key) in rules) {
      final best = level.map(key).reduce(math.max);
      level = [
        for (final id in level)
          if (key(id) == best) id,
      ];
      if (level.length == 1) {
        return Step2Standing(leaderId: level.single, decidedBy: rule);
      }
    }
    return Step2Standing(tied: level.toSet());
  }

  bool approvedByMe(int placeId) => _approvalsOf(placeId).containsKey(myId);

  /// The place the user super-liked today.
  int? get mySuperLike {
    for (final MapEntry(key: placeId, value: users)
        in (_snapshot?.approvals ?? const {}).entries) {
      if (users[myId] == true) return placeId;
    }
    return null;
  }

  /// The place the user vetoed today.
  int? get myVeto => _snapshot?.candidates
      .where((c) => c.vetoedBy == myId)
      .firstOrNull
      ?.place
      .id;

  /// The place the user proposed today.
  int? get myProposal => _snapshot?.candidates
      .where((c) => c.proposedBy == myId)
      .firstOrNull
      ?.place
      .id;

  bool get superUsedThisWeek => _snapshot?.superUsedThisWeek ?? false;
  bool get vetoUsedThisWeek => _snapshot?.vetoUsedThisWeek ?? false;

  /// Why the user can't super-like right now, or null if they can.
  SuperBlock? get superBlock {
    if (myVeto != null) return SuperBlock.vetoedToday;
    if (superUsedThisWeek) return SuperBlock.usedThisWeek;
    return null;
  }

  /// Why the user can't veto right now, or null if they can.
  VetoBlock? get vetoBlock {
    if (mySuperLike != null) return VetoBlock.superLikedToday;
    if (myVeto != null || vetoUsedThisWeek) return VetoBlock.usedThisWeek;
    if (candidates.length <= 1) return VetoBlock.lastPlace;
    return null;
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  /// Votes, showing the choice right away. On failure the old vote comes back
  /// and the error is rethrown for the UI to show.
  Future<void> vote(Step1Choice choice) async {
    final snapshot = _snapshot;
    final poll = snapshot?.poll;
    if (snapshot == null || poll == null) return;
    final before = snapshot.votes;
    _snapshot = snapshot.copyWith(votes: {...before, myId: choice});
    notifyListeners();
    try {
      await polls.castStep1Vote(poll.id, choice);
    } catch (_) {
      if (!_disposed) {
        _snapshot = _snapshot?.copyWith(votes: before);
        notifyListeners();
        refreshSoon();
      }
      rethrow;
    }
  }

  /// Marks the user out (or back in) for today in this group. Going out also
  /// withdraws their votes, Step 2 included (the server does the same).
  Future<void> setAbsent(bool absent) async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    _snapshot = snapshot.copyWith(
      absent: absent
          ? {...snapshot.absent, myId}
          : ({...snapshot.absent}..remove(myId)),
      votes: absent ? ({...snapshot.votes}..remove(myId)) : null,
      approvals: absent
          ? {
              for (final e in snapshot.approvals.entries)
                e.key: {...e.value}..remove(myId),
            }
          : null,
    );
    notifyListeners();
    try {
      await groups.setAbsent(group.id, _today, absent);
    } catch (_) {
      if (!_disposed) {
        _snapshot = snapshot;
        notifyListeners();
      }
      rethrow;
    }
    refreshSoon();
  }

  /// Runs a Step 2 change: shows [optimistic] right away, then calls the
  /// server. On failure the old state comes back and the error is rethrown.
  Future<void> _step2(
    Approvals Function(Approvals) optimistic,
    Future<void> Function(int pollId) call,
  ) async {
    final snapshot = _snapshot;
    final poll = snapshot?.poll;
    if (snapshot == null || poll == null) return;
    final before = snapshot.approvals;
    final copy = {
      for (final e in before.entries) e.key: {...e.value},
    };
    _snapshot = snapshot.copyWith(approvals: optimistic(copy));
    notifyListeners();
    try {
      await call(poll.id);
    } catch (_) {
      if (!_disposed) {
        _snapshot = _snapshot?.copyWith(approvals: before);
        notifyListeners();
        refreshSoon();
      }
      rethrow;
    }
  }

  /// Approves a place or takes the approval back (and the super-like on it).
  Future<void> setApproval(int placeId, bool approved) => _step2((a) {
    if (approved) {
      (a[placeId] ??= {})[myId] = a[placeId]?[myId] ?? false;
    } else {
      a[placeId]?.remove(myId);
    }
    return a;
  }, (pollId) => polls.setApproval(pollId, placeId, approved));

  /// Super-likes a place (which also approves it), or takes the super-like
  /// back when [placeId] is null; the approval stays.
  Future<void> setSuperLike(int? placeId) => _step2((a) {
    for (final users in a.values) {
      if (users[myId] == true) users[myId] = false;
    }
    if (placeId != null) (a[placeId] ??= {})[myId] = true;
    return a;
  }, (pollId) => polls.setSuperLike(pollId, placeId));

  /// Vetoes a place: it leaves the list with its approvals. Not optimistic,
  /// because it can't be undone.
  Future<void> veto(int placeId) async {
    final poll = _snapshot?.poll;
    if (poll == null) return;
    await polls.veto(poll.id, placeId);
    final snapshot = _snapshot;
    if (_disposed || snapshot == null) return;
    _snapshot = snapshot.copyWith(
      candidates: [
        for (final c in snapshot.candidates)
          c.place.id == placeId ? c.copyWith(vetoedBy: myId) : c,
      ],
      approvals: {...snapshot.approvals}..remove(placeId),
    );
    notifyListeners();
    refreshSoon();
  }

  Future<void> forceClose() async {
    final poll = _snapshot?.poll;
    if (poll == null) return;
    await polls.forceClose(poll.id);
    await load();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _unwatch?.call();
    super.dispose();
  }
}

enum SuperBlock {
  /// A veto was used today; both can't be used on the same day.
  vetoedToday,

  /// Already used on an earlier day this week.
  usedThisWeek,
}

enum VetoBlock {
  /// A super-like was used today; both can't be used on the same day.
  superLikedToday,

  /// Used today or on an earlier day this week.
  usedThisWeek,

  /// Only one place is left on the list.
  lastPlace,
}
