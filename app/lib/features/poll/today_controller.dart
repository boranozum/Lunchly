import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart'
    show ChangeNotifier, TimeOfDay, VoidCallback;

import '../../core/error_messages.dart';
import '../group/group_repository.dart';
import '../places/places_repository.dart';
import 'poll_repository.dart';
import 'today_cache.dart';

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

  /// An admin opened today's poll by hand for later; no votes yet.
  scheduled,

  /// The open time has passed but the poll isn't there yet (the schedule runs
  /// once a minute).
  opening,

  open,
  closed,
}

/// Loads today's poll for one group, keeps it live with Realtime, and casts
/// votes optimistically.
///
/// Offline (F-103): when a request fails for lack of a connection, it shows
/// the last known state (kept on the device) and queues Step 1 votes and
/// Step 2 approvals, which it sends when the connection is back. The server
/// still decides: a queued change it rejects is dropped and reported through
/// [onSyncRejected].
class TodayController extends ChangeNotifier {
  TodayController({
    required this.group,
    required this.polls,
    required this.groups,
    required this.clock,
    TodayCache? cache,
    this.retryEvery = const Duration(seconds: 15),
    this.fetchTimeout = const Duration(seconds: 20),
  }) : cache = cache ?? TodayCache();

  final Group group;
  final PollRepository polls;
  final GroupRepository groups;
  final DateTime Function() clock;
  final TodayCache cache;

  /// How often to try again while offline or while changes wait.
  final Duration retryEvery;

  /// A fetch taking longer than this counts as offline.
  final Duration fetchTimeout;

  /// Called when the server rejects a change queued offline (e.g.
  /// `poll_closed`); the change has been dropped.
  void Function(Object error)? onSyncRejected;

  /// What the server last said (fetched, or from the cache), without the
  /// changes waiting to be sent.
  TodaySnapshot? _base;

  /// What the screen shows: [_base], the user's changes on top.
  TodaySnapshot? _snapshot;
  Object? _error;
  bool _disposed = false;
  Timer? _debounce;
  Timer? _retry;
  VoidCallback? _unwatch;
  int? _watchedPollId;
  bool _watching = false;

  bool _offline = false;
  bool _wasScheduled = false;
  DateTime? _syncedAt;
  PendingChanges _pending = PendingChanges();
  Future<void>? _restoring;
  Future<void>? _flushing;

  TodaySnapshot? get snapshot => _snapshot;
  Object? get error => _error;
  String get myId => polls.myId;

  /// The last request failed for lack of a connection.
  bool get isOffline => _offline;

  /// The last refresh failed for another reason (a server error): what's on
  /// screen is from [syncedAt], not live.
  bool get refreshFailed => _error != null && !_offline && _snapshot != null;

  /// When today's state was last fetched from the server.
  DateTime? get syncedAt => _syncedAt;

  /// How many changes wait to be sent.
  int get pendingCount => _pendingForPoll ? _pending.count : 0;

  /// The user's Step 1 vote hasn't reached the server yet.
  bool get step1Pending => _pendingForPoll && _pending.step1 != null;

  /// The user's approval (or taking it back) of [placeId] hasn't reached the
  /// server yet.
  bool approvalPending(int placeId) =>
      _pendingForPoll && _pending.approvals.containsKey(placeId);

  bool get _pendingForPoll =>
      _pending.isNotEmpty &&
      _snapshot?.poll != null &&
      _snapshot!.poll!.id == _pending.pollId;

  DateTime get _today => dateOnly(clock());

  Future<void> load() async {
    await (_restoring ??= _restorePending());
    if (_disposed) return;
    await _flush();
    if (_disposed) return;
    try {
      final snapshot = await polls
          .fetchToday(group.id, _today)
          .timeout(fetchTimeout);
      if (_disposed) return;
      _offline = false;
      _syncedAt = clock();
      _setBase(snapshot);
      _error = null;
      _rewatch(snapshot.poll?.id);
      unawaited(cache.write(group.id, _today, snapshot, _syncedAt!));
    } catch (e) {
      if (_disposed) return;
      _error = e;
      if (isNetworkError(e)) {
        _offline = true;
        if (_base == null) {
          final cached = await cache.read(group.id, _today);
          if (_disposed) return;
          if (cached != null && _base == null) {
            _syncedAt = cached.syncedAt;
            _setBase(cached.snapshot);
          }
        }
      }
    }
    _updateRetry();
    notifyListeners();
  }

  /// Sets the server state and shows it with the waiting changes on top.
  void _setBase(TodaySnapshot base) {
    _base = base;
    _snapshot = _withPending(base);
  }

  TodaySnapshot _withPending(TodaySnapshot s) {
    final pending = _pending;
    if (pending.isEmpty || s.poll == null || s.poll!.id != pending.pollId) {
      return s;
    }
    final approvals = {
      for (final e in s.approvals.entries) e.key: {...e.value},
    };
    for (final MapEntry(key: placeId, value: approved)
        in pending.approvals.entries) {
      if (approved) {
        (approvals[placeId] ??= {})[myId] ??= false;
      } else {
        approvals[placeId]?.remove(myId);
      }
    }
    return s.copyWith(
      votes: pending.step1 == null ? null : {...s.votes, myId: pending.step1!},
      approvals: approvals,
    );
  }

  Future<void> _restorePending() async {
    final saved = await cache.readPending(group.id);
    // Changes queued in this session win over the saved ones.
    if (_pending.isEmpty) _pending = saved;
  }

  void _savePending() => unawaited(cache.writePending(group.id, _pending));

  /// Sends the waiting changes. Stops at the first network failure (still
  /// offline); drops a change the server rejects.
  Future<void> _flush() {
    if (_pending.isEmpty) return Future.value();
    return _flushing ??= _sendPending().whenComplete(() => _flushing = null);
  }

  Future<void> _sendPending() async {
    final pending = _pending;
    final pollId = pending.pollId;
    if (pollId == null) {
      pending.clear();
      _savePending();
      return;
    }
    Object? rejected;
    // Returns false when the network is gone.
    Future<bool> send(Future<void> Function() call, VoidCallback done) async {
      try {
        await call();
        done();
        return true;
      } catch (e) {
        if (isNetworkError(e)) {
          _offline = true;
          return false;
        }
        rejected ??= e;
        done();
        return true;
      }
    }

    var online = true;
    if (pending.step1 case final choice?) {
      online = await send(() => polls.castStep1Vote(pollId, choice), () {
        if (pending.step1 == choice) pending.step1 = null;
      });
    }
    for (final MapEntry(key: placeId, value: approved) in [
      ...pending.approvals.entries,
    ]) {
      if (!online) break;
      online = await send(
        () => polls.setApproval(pollId, placeId, approved),
        () {
          if (pending.approvals[placeId] == approved) {
            pending.approvals.remove(placeId);
          }
        },
      );
    }
    if (pending.isEmpty) pending.clear();
    _savePending();
    final base = _base;
    if (!_disposed && base != null) {
      _snapshot = _withPending(base);
      notifyListeners();
    }
    if (rejected case final error? when !_disposed) {
      onSyncRejected?.call(error);
    }
  }

  /// Retries every [retryEvery] while offline or while changes wait.
  void _updateRetry() {
    if (_disposed) return;
    if (_offline || _pending.isNotEmpty) {
      _retry ??= Timer.periodic(retryEvery, (_) => load());
    } else {
      _retry?.cancel();
      _retry = null;
    }
  }

  /// Queues a change made offline and shows it right away.
  void _queue(int pollId, void Function(PendingChanges) change) {
    if (_pending.pollId != pollId) _pending.clear();
    _pending.pollId = pollId;
    change(_pending);
    _savePending();
    final base = _base;
    if (base != null) _snapshot = _withPending(base);
    _updateRetry();
    notifyListeners();
  }

  void _wentOffline() {
    _offline = true;
    _updateRetry();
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
    if (_offline) {
      // The retry timer is on it.
      notifyListeners();
      return;
    }
    final phase = this.phase;
    final poll = _snapshot?.poll;
    final overdue = poll != null && !poll.isClosed && !poll.isOpenAt(clock());
    // A scheduled poll opens on the device by the clock; reload then for the
    // weather and any proposals.
    if (_wasScheduled && phase != TodayPhase.scheduled) load();
    _wasScheduled = phase == TodayPhase.scheduled;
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
      if (poll.isScheduledAt(now)) return TodayPhase.scheduled;
      return poll.isOpenAt(now) ? TodayPhase.open : TodayPhase.closed;
    }
    if (!group.autoPolls || !_isWorkday(now)) return TodayPhase.noPoll;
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
    if (!group.autoPolls) return null;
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
    // Without automatic polls there is no schedule to show.
    if (!group.autoPolls) return result;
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

  /// Away by default in this group ("Genelde katılmıyorum").
  bool get isWatcher => _snapshot?.watchers.contains(myId) ?? false;

  /// The user is a watcher who hasn't joined today (see [watching]).
  bool get isWatching => watching(myId);

  /// A watcher who joined today, by voting or "Bugün katılıyorum".
  bool get isWatcherJoined => isWatcher && !isWatching && !isAbsent;

  /// [id] is away by default and hasn't joined today: no join, no vote, and
  /// not marked out (that's [absentMembers]). A vote joins on the server;
  /// counting it here shows that before the refresh.
  bool watching(String id) {
    final s = _snapshot;
    if (s == null || !s.watchers.contains(id)) return false;
    return !s.joined.contains(id) &&
        !s.absent.contains(id) &&
        !s.votes.containsKey(id) &&
        !s.approvals.values.any((a) => a.containsKey(id));
  }

  /// The user's day in this group, for the group sheet.
  DayStatus? get myDayStatus => _snapshot == null
      ? null
      : DayStatus(
          absent: isAbsent,
          watcher: isWatcher,
          joined: isWatcher && !isWatching,
        );

  Step1Choice? get myVote => _snapshot?.votes[myId];

  /// Members not out or watching today; they make up the vote count.
  List<Profile> get available => [
    for (final m in _snapshot?.members ?? const <Profile>[])
      if (!_snapshot!.absent.contains(m.id) && !watching(m.id)) m,
  ];

  /// Watchers who haven't joined today.
  List<Profile> get watchingMembers => [
    for (final m in _snapshot?.members ?? const <Profile>[])
      if (watching(m.id)) m,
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

  /// Today's shortlist, vetoed places included (a veto only lowers the score).
  List<Candidate> get candidates =>
      _snapshot?.candidates ?? const <Candidate>[];

  /// The place that joined the vote for today's theme (F-45).
  Place? get themePlace => candidates
      .where((c) => c.source == CandidateSource.theme)
      .firstOrNull
      ?.place;

  Candidate? candidateFor(int placeId) =>
      candidates.where((c) => c.place.id == placeId).firstOrNull;

  Map<String, bool> _approvalsOf(int placeId) =>
      _snapshot?.approvals[placeId] ?? const {};

  /// Step 2 score: 1 per approval, 2 for a super-like, -2 per veto (F-24).
  /// Can be below zero.
  int scoreOf(int placeId) =>
      _approvalsOf(placeId).values
          .fold(0, (sum, isSuper) => sum + (isSuper ? 2 : 1)) -
      (candidateFor(placeId)?.vetoPenalty ?? 0);

  /// Who vetoed a place, oldest first; null for a deleted account.
  List<String?> vetoersOf(int placeId) =>
      candidateFor(placeId)?.vetoedBy ?? const [];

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
  /// approves anything; after that the top score leads even if it's zero or
  /// below, as at closing.
  Step2Standing get standing {
    final approvals = _snapshot?.approvals ?? const {};
    if (candidates.isEmpty || approvals.values.every((a) => a.isEmpty)) {
      return const Step2Standing();
    }
    final top = candidates.map((c) => scoreOf(c.place.id)).reduce(math.max);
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
      .where((c) => c.vetoedBy.contains(myId))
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
    return null;
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  /// Votes, showing the choice right away. Offline, the vote is queued
  /// (F-103). On any other failure the old vote comes back and the error is
  /// rethrown for the UI to show.
  Future<void> vote(Step1Choice choice) async {
    final snapshot = _snapshot;
    final poll = snapshot?.poll;
    if (snapshot == null || poll == null) return;
    void queue() => _queue(poll.id, (p) => p.step1 = choice);
    if (_offline) return queue();
    final before = snapshot.votes;
    _snapshot = snapshot.copyWith(votes: {...before, myId: choice});
    notifyListeners();
    try {
      await polls.castStep1Vote(poll.id, choice);
      final base = _base;
      if (base != null && base.poll?.id == poll.id) {
        _base = base.copyWith(votes: {...base.votes, myId: choice});
      }
    } catch (e) {
      if (!_disposed && isNetworkError(e)) {
        _wentOffline();
        return queue();
      }
      if (!_disposed) {
        _snapshot = _snapshot?.copyWith(votes: before);
        notifyListeners();
        refreshSoon();
      }
      rethrow;
    }
  }

  /// Marks the user out (or back in) for today in this group. Going out also
  /// withdraws their votes, Step 2 included (the server does the same). For a
  /// watcher, back in means joined today.
  Future<void> setAbsent(bool absent) async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final watcher = isWatcher;
    _snapshot = snapshot.copyWith(
      absent: absent
          ? {...snapshot.absent, myId}
          : ({...snapshot.absent}..remove(myId)),
      joined: absent
          ? ({...snapshot.joined}..remove(myId))
          : watcher
          ? {...snapshot.joined, myId}
          : null,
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
      if (!absent && watcher) {
        await groups.joinDay(group.id, _today);
      } else {
        await groups.setAbsent(group.id, _today, absent);
      }
    } catch (e) {
      if (!_disposed) {
        if (isNetworkError(e)) _wentOffline();
        _snapshot = snapshot;
        notifyListeners();
      }
      rethrow;
    }
    refreshSoon();
  }

  /// Turns "Genelde katılmıyorum" on or off for this group. Turning it on
  /// after voting today keeps today joined (the server does the same).
  Future<void> setWatcher(bool on) async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final voted =
        snapshot.votes.containsKey(myId) ||
        snapshot.approvals.values.any((a) => a.containsKey(myId));
    _snapshot = snapshot.copyWith(
      watchers: on
          ? {...snapshot.watchers, myId}
          : ({...snapshot.watchers}..remove(myId)),
      joined: on && voted
          ? {...snapshot.joined, myId}
          : ({...snapshot.joined}..remove(myId)),
    );
    notifyListeners();
    try {
      await groups.setAwayByDefault(group.id, on);
    } catch (e) {
      if (!_disposed) {
        if (isNetworkError(e)) _wentOffline();
        _snapshot = snapshot;
        notifyListeners();
      }
      rethrow;
    }
    refreshSoon();
  }

  /// Runs a Step 2 change: shows [optimistic] right away, then calls the
  /// server. On failure the old state comes back and the error is rethrown.
  ///
  /// With [queue], a change made offline is queued instead (F-103); without
  /// it, a network failure is an error like any other.
  Future<void> _step2(
    Approvals Function(Approvals) optimistic,
    Future<void> Function(int pollId) call, {
    void Function(PendingChanges)? queue,
  }) async {
    final snapshot = _snapshot;
    final poll = snapshot?.poll;
    if (snapshot == null || poll == null) return;
    if (_offline && queue != null) return _queue(poll.id, queue);
    Approvals copyOf(Approvals a) => {
      for (final e in a.entries) e.key: {...e.value},
    };
    final before = snapshot.approvals;
    _snapshot = snapshot.copyWith(approvals: optimistic(copyOf(before)));
    notifyListeners();
    try {
      await call(poll.id);
      final base = _base;
      if (base != null && base.poll?.id == poll.id) {
        _base = base.copyWith(approvals: optimistic(copyOf(base.approvals)));
      }
    } catch (e) {
      if (!_disposed && isNetworkError(e)) {
        _wentOffline();
        if (queue != null) return _queue(poll.id, queue);
      }
      if (!_disposed) {
        _snapshot = _snapshot?.copyWith(approvals: before);
        notifyListeners();
        refreshSoon();
      }
      rethrow;
    }
  }

  /// Approves a place or takes the approval back (and the super-like on it).
  Future<void> setApproval(int placeId, bool approved) => _step2(
    (a) {
      if (approved) {
        (a[placeId] ??= {})[myId] = a[placeId]?[myId] ?? false;
      } else {
        a[placeId]?.remove(myId);
      }
      return a;
    },
    (pollId) => polls.setApproval(pollId, placeId, approved),
    queue: (p) => p.approvals[placeId] = approved,
  );

  /// Super-likes a place (which also approves it), or takes the super-like
  /// back when [placeId] is null; the approval stays.
  Future<void> setSuperLike(int? placeId) => _step2((a) {
    for (final users in a.values) {
      if (users[myId] == true) users[myId] = false;
    }
    if (placeId != null) (a[placeId] ??= {})[myId] = true;
    return a;
  }, (pollId) => polls.setSuperLike(pollId, placeId));

  /// Vetoes a place: -2 on its score; it stays on the list with its
  /// approvals. Not optimistic, because it can't be undone.
  Future<void> veto(int placeId) async {
    final poll = _snapshot?.poll;
    if (poll == null) return;
    try {
      await polls.veto(poll.id, placeId);
    } catch (e) {
      if (isNetworkError(e)) _wentOffline();
      rethrow;
    }
    final snapshot = _snapshot;
    if (_disposed || snapshot == null) return;
    _snapshot = snapshot.copyWith(
      candidates: [
        for (final c in snapshot.candidates)
          c.place.id == placeId
              ? c.copyWith(vetoedBy: [...c.vetoedBy, myId])
              : c,
      ],
    );
    notifyListeners();
    refreshSoon();
  }

  // ---------------------------------------------------------------------------
  // Cars & seats (F-35)
  // ---------------------------------------------------------------------------

  CarDay get cars => _snapshot?.cars ?? const CarDay();

  /// Today's lunch is outside, driven to, with drivers picked.
  bool get isCarDay {
    final poll = _snapshot?.poll;
    return poll != null &&
        poll.isClosed &&
        poll.outcome == PollOutcome.outside &&
        !cars.isEmpty;
  }

  /// While the poll is open: if the leading place is driven to and the cars
  /// of the people who approved something can't seat them all, how many are
  /// going and how many seats there are. Closing like this means cafeteria.
  ({int going, int seats})? get carShortfall {
    if (!group.carSeatsEnabled) return null;
    final leader = standing.leaderId;
    if (leader == null) return null;
    if (candidateFor(leader)?.place.travelMode != TravelMode.drive) {
      return null;
    }
    final goers = <String>{
      for (final users in (_snapshot?.approvals ?? const {}).values)
        ...users.keys,
    };
    final today = _today;
    final seats = [for (final id in goers) memberById(id)].fold(
      0,
      (sum, m) => sum + (m != null && m.hasCarOn(today) ? m.carSeats! : 0),
    );
    return seats < goers.length ? (going: goers.length, seats: seats) : null;
  }

  Future<void> _carAction(Future<void> Function(int pollId) call) async {
    final poll = _snapshot?.poll;
    if (poll == null) return;
    try {
      await call(poll.id);
    } catch (e) {
      if (isNetworkError(e)) _wentOffline();
      refreshSoon();
      rethrow;
    }
    await load();
  }

  /// Takes (or moves to) a passenger seat; tapping your own seat leaves it.
  Future<void> takeSeat(String driverId, int seatNo) => _carAction(
    (id) => cars.at(driverId, seatNo)?.userId == myId
        ? polls.leaveSeat(id)
        : polls.takeSeat(id, driverId, seatNo),
  );

  /// "Gelmiyorum" (false) or back in (true).
  Future<void> setGoing(bool going) =>
      _carAction((id) => polls.setGoing(id, going));

  /// "Bugün alamam": the driver's car leaves for today.
  Future<void> dropCar() => _carAction(polls.dropCar);

  /// "Yola çıkıyoruz". Returns how many people were seated.
  Future<int> depart() async {
    var placed = 0;
    await _carAction((id) async => placed = await polls.depart(id));
    return placed;
  }

  /// Today is a day the schedule would skip: not a workday (for a group with
  /// automatic polls) or a holiday. Opening a poll by hand warns first.
  bool get todayIsOff =>
      todaySkip != null ||
      (group.autoPolls && !group.workdays.contains(clock().weekday));

  /// Deletes today's poll before it starts (admins only).
  Future<void> cancelScheduled() async {
    final poll = _snapshot?.poll;
    if (poll == null) return;
    await polls.cancelPoll(poll.id);
    await load();
  }

  Future<void> forceClose() async {
    final poll = _snapshot?.poll;
    if (poll == null) return;
    await polls.forceClose(poll.id);
    await load();
  }

  /// Nudges everyone still waiting (F-27); returns how many were waiting.
  Future<int> nudgeWaiting() async {
    final poll = _snapshot?.poll;
    if (poll == null) return 0;
    final count = await polls.nudgeWaiting(poll.id);
    await load();
    return count;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _retry?.cancel();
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
}
