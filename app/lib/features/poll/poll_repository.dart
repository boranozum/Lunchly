import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../group/group_repository.dart';
import '../menu/menu_repository.dart';
import '../places/places_repository.dart';
import '../themes/theme_day.dart';
import 'cars.dart';

export '../themes/theme_day.dart';
export 'cars.dart';

enum Step1Choice { cafeteria, outside }

enum PollOutcome { cafeteria, outside, noDecision }

enum CloseReason { deadline, allVoted, forced }

/// What picked the Step 2 winner over a place with the same score, in the
/// order the rules apply.
enum TieBreak { lastVisit, rating, superLike, random }

class Poll {
  const Poll({
    required this.id,
    required this.opensAt,
    required this.closesAt,
    required this.isClosed,
    this.closedAt,
    this.outcome,
    this.closeReason,
    this.winnerPlaceId,
    this.tieBreak,
    this.closedBy,
    this.isBadWeather = false,
    this.weather,
    this.isManual = false,
    this.openedBy,
    this.notEnoughCars = false,
    this.fallbackPlaceId,
    this.fallbackGoing,
    this.fallbackSeats,
    this.departedAt,
    this.departedBy,
    this.nudgedAt,
    this.nudgedBy,
    this.theme,
  });

  final int id;
  final DateTime opensAt;
  final DateTime closesAt;

  /// Closed in the database. A poll past [closesAt] may still be open for up
  /// to a minute until the schedule closes it; see [isOpenAt].
  final bool isClosed;

  /// When it actually closed: the closing time, or earlier if an admin
  /// closed it. Null while open.
  final DateTime? closedAt;
  final PollOutcome? outcome;
  final CloseReason? closeReason;

  /// The Step 2 winner when [outcome] is outside.
  final int? winnerPlaceId;

  /// Set when the winner tied on score with another place.
  final TieBreak? tieBreak;

  /// The admin who closed it early.
  final String? closedBy;

  /// Decides a Step 1 tie (cafeteria in bad weather).
  final bool isBadWeather;

  /// Set by the weather job a few minutes after the poll opens.
  final PollWeather? weather;

  /// Opened by hand by an admin rather than by the schedule.
  final bool isManual;

  /// The admin who opened it by hand.
  final String? openedBy;

  /// An outside lunch became cafeteria: not enough cars (F-35).
  final bool notEnoughCars;

  /// The place that won before [notEnoughCars], and the people going and
  /// seats there were then.
  final int? fallbackPlaceId;
  final int? fallbackGoing;
  final int? fallbackSeats;

  /// When a driver (or an admin) pressed "Yola çıkıyoruz", and who.
  final DateTime? departedAt;
  final String? departedBy;

  /// When an admin nudged everyone still waiting, and who (F-27). Once per
  /// poll.
  final DateTime? nudgedAt;
  final String? nudgedBy;

  /// The famous day it's themed on (F-45), set when it opens; null on most
  /// days.
  final ThemeDay? theme;

  /// Minutes before closing when admins can nudge (F-27): 10, or 5 when the
  /// poll lasts 10 minutes or less.
  int get nudgeMinutes =>
      closesAt.difference(opensAt) <= const Duration(minutes: 10) ? 5 : 10;

  /// From when admins can nudge (F-27).
  DateTime get nudgeOpensAt =>
      closesAt.subtract(Duration(minutes: nudgeMinutes));

  bool isOpenAt(DateTime now) => !isClosed && now.isBefore(closesAt);

  /// Opened by hand for later today: it exists but takes no votes yet.
  bool isScheduledAt(DateTime now) => !isClosed && now.isBefore(opensAt);

  factory Poll.fromJson(Map<String, dynamic> json) => Poll(
    id: json['id'] as int,
    opensAt: DateTime.parse(json['opens_at'] as String).toLocal(),
    closesAt: DateTime.parse(json['closes_at'] as String).toLocal(),
    isClosed: json['status'] == 'closed',
    closedAt: switch (json['closed_at']) {
      final String at => DateTime.parse(at).toLocal(),
      _ => null,
    },
    outcome: switch (json['outcome']) {
      'cafeteria' => PollOutcome.cafeteria,
      'outside' => PollOutcome.outside,
      'no_decision' => PollOutcome.noDecision,
      _ => null,
    },
    closeReason: switch (json['close_reason']) {
      'deadline' => CloseReason.deadline,
      'all_voted' => CloseReason.allVoted,
      'forced' => CloseReason.forced,
      _ => null,
    },
    winnerPlaceId: json['winner_place_id'] as int?,
    tieBreak: switch (json['tie_break']) {
      'last_visit' => TieBreak.lastVisit,
      'rating' => TieBreak.rating,
      'super_like' => TieBreak.superLike,
      'random' => TieBreak.random,
      _ => null,
    },
    closedBy: json['closed_by'] as String?,
    isBadWeather: json['is_bad_weather'] as bool? ?? false,
    weather: switch (json['weather']) {
      final Map<String, dynamic> w => PollWeather.fromJson(w),
      _ => null,
    },
    isManual: json['is_manual'] as bool? ?? false,
    openedBy: json['opened_by'] as String?,
    notEnoughCars: json['fallback'] == 'not_enough_cars',
    fallbackPlaceId: json['fallback_place_id'] as int?,
    fallbackGoing: (json['fallback_going'] as num?)?.toInt(),
    fallbackSeats: (json['fallback_seats'] as num?)?.toInt(),
    departedAt: switch (json['departed_at']) {
      final String at => DateTime.parse(at).toLocal(),
      _ => null,
    },
    departedBy: json['departed_by'] as String?,
    nudgedAt: switch (json['nudged_at']) {
      final String at => DateTime.parse(at).toLocal(),
      _ => null,
    },
    nudgedBy: json['nudged_by'] as String?,
    theme: switch (json['theme_days']) {
      final Map<String, dynamic> t => ThemeDay.fromJson(t),
      _ => null,
    },
  );

  /// The shape [Poll.fromJson] reads (for the offline cache).
  Map<String, dynamic> toJson() => {
    'id': id,
    'status': isClosed ? 'closed' : 'open',
    'opens_at': opensAt.toUtc().toIso8601String(),
    'closes_at': closesAt.toUtc().toIso8601String(),
    'closed_at': closedAt?.toUtc().toIso8601String(),
    'outcome': switch (outcome) {
      PollOutcome.cafeteria => 'cafeteria',
      PollOutcome.outside => 'outside',
      PollOutcome.noDecision => 'no_decision',
      null => null,
    },
    'close_reason': switch (closeReason) {
      CloseReason.deadline => 'deadline',
      CloseReason.allVoted => 'all_voted',
      CloseReason.forced => 'forced',
      null => null,
    },
    'winner_place_id': winnerPlaceId,
    'tie_break': switch (tieBreak) {
      TieBreak.lastVisit => 'last_visit',
      TieBreak.rating => 'rating',
      TieBreak.superLike => 'super_like',
      TieBreak.random => 'random',
      null => null,
    },
    'closed_by': closedBy,
    'is_bad_weather': isBadWeather,
    'weather': weather?.toJson(),
    'is_manual': isManual,
    'opened_by': openedBy,
    'fallback': notEnoughCars ? 'not_enough_cars' : null,
    'fallback_place_id': fallbackPlaceId,
    'fallback_going': fallbackGoing,
    'fallback_seats': fallbackSeats,
    'departed_at': departedAt?.toUtc().toIso8601String(),
    'departed_by': departedBy,
    'nudged_at': nudgedAt?.toUtc().toIso8601String(),
    'nudged_by': nudgedBy,
    'theme_days': theme?.toJson(),
  };
}

/// One weather reading (Open-Meteo).
class WeatherSample {
  const WeatherSample({
    required this.temp,
    required this.feelsLike,
    required this.precip,
    required this.code,
  });

  final double temp;
  final double feelsLike;

  /// mm per hour.
  final double precip;

  /// WMO weather code.
  final int code;

  static WeatherSample? fromJson(Object? json) => switch (json) {
    final Map<String, dynamic> j => WeatherSample(
      temp: (j['temp'] as num?)?.toDouble() ?? 0,
      feelsLike: (j['feels_like'] as num?)?.toDouble() ?? 0,
      precip: (j['precip'] as num?)?.toDouble() ?? 0,
      code: (j['code'] as num?)?.toInt() ?? 0,
    ),
    _ => null,
  };

  Map<String, dynamic> toJson() => {
    'temp': temp,
    'feels_like': feelsLike,
    'precip': precip,
    'code': code,
  };
}

/// The weather stored on a poll: now, and the 12:00 forecast.
class PollWeather {
  const PollWeather({this.current, this.noon, this.maxWalkBad});

  final WeatherSample? current;
  final WeatherSample? noon;

  /// The group's walking limit on bad-weather days, in minutes.
  final int? maxWalkBad;

  /// Lunchtime if known, else now.
  WeatherSample? get lunch => noon ?? current;

  factory PollWeather.fromJson(Map<String, dynamic> json) => PollWeather(
    current: WeatherSample.fromJson(json['current']),
    noon: WeatherSample.fromJson(json['noon']),
    maxWalkBad: (json['max_walk_bad'] as num?)?.toInt(),
  );

  Map<String, dynamic> toJson() => {
    'current': current?.toJson(),
    'noon': noon?.toJson(),
    'max_walk_bad': maxWalkBad,
  };
}

/// A day with no poll because of a holiday (shared or the group's own).
class SkipDay {
  const SkipDay({this.nameTr, this.nameEn});

  final String? nameTr;
  final String? nameEn;

  String? name(String languageCode) =>
      languageCode == 'en' ? (nameEn ?? nameTr) : (nameTr ?? nameEn);
}

/// Why a place is on today's shortlist.
enum CandidateSource {
  favourite,
  rotation,
  discovery,
  proposal,

  /// Picked by the admin who opened the poll by hand.
  manual,

  /// The extra place that fits today's theme (F-45).
  theme,
}

/// A place on today's Step 2 shortlist.
class Candidate {
  const Candidate({
    required this.place,
    required this.source,
    this.proposedBy,
    this.vetoedBy = const [],
  });

  final Place place;
  final CandidateSource source;
  final String? proposedBy;

  /// Who vetoed the place today, oldest first; null for a deleted account.
  /// Each veto is -2 on the score and the place stays on the list (F-24).
  final List<String?> vetoedBy;

  bool get isVetoed => vetoedBy.isNotEmpty;

  /// Points the vetoes take off the score.
  int get vetoPenalty => 2 * vetoedBy.length;

  Candidate copyWith({List<String?>? vetoedBy}) => Candidate(
    place: place,
    source: source,
    proposedBy: proposedBy,
    vetoedBy: vetoedBy ?? this.vetoedBy,
  );

  factory Candidate.fromJson(Map<String, dynamic> json) => Candidate(
    place: Place.fromJson(json['places'] as Map<String, dynamic>),
    // An unknown source (from a newer server) reads as rotation.
    source:
        CandidateSource.values.asNameMap()[json['source']] ??
        CandidateSource.rotation,
    proposedBy: json['proposed_by'] as String?,
    // Ordered by created_at in the query. A cache from an older build has
    // `vetoed_by` instead and reads as no vetoes until the next refresh.
    vetoedBy: [
      for (final v in json['vetoes'] as List<dynamic>? ?? const [])
        (v as Map<String, dynamic>)['user_id'] as String?,
    ],
  );

  /// The shape [Candidate.fromJson] reads (for the offline cache).
  Map<String, dynamic> toJson() => {
    'source': source.name,
    'proposed_by': proposedBy,
    'vetoes': [
      for (final id in vetoedBy) {'user_id': id},
    ],
    'places': place.toJson(),
  };
}

/// Step 2 approvals: place id → user id → super-like.
typedef Approvals = Map<int, Map<String, bool>>;

/// Everything the home screen shows about today in one group.
class TodaySnapshot {
  const TodaySnapshot({
    required this.poll,
    required this.members,
    required this.votes,
    required this.absent,
    required this.skipDays,
    this.watchers = const {},
    this.joined = const {},
    this.candidates = const [],
    this.approvals = const {},
    this.lastVisits = const {},
    this.ratings = const {},
    this.superUsedThisWeek = false,
    this.vetoUsedThisWeek = false,
    this.menu,
    this.cars = const CarDay(),
  });

  /// Today's poll, or null if it hasn't opened (or won't today).
  final Poll? poll;

  /// Group members, in join order.
  final List<Profile> members;

  /// Step 1 votes by user id.
  final Map<String, Step1Choice> votes;

  /// User ids marked out today.
  final Set<String> absent;

  /// User ids away by default in this group ("Genelde katılmıyorum").
  final Set<String> watchers;

  /// Watchers who joined today ("Bugün katılıyorum", or by voting).
  final Set<String> joined;

  /// Holidays from today on, by local date (time is midnight).
  final Map<DateTime, SkipDay> skipDays;

  /// Today's shortlist in the order the places were added.
  final List<Candidate> candidates;

  final Approvals approvals;

  /// Last time the group went to each place (before today), by place id.
  final Map<int, DateTime> lastVisits;

  /// Average lunch rating (-1 to 1) of each place, by place id; only places
  /// someone has rated.
  final Map<int, double> ratings;

  /// The user spent their super-like / veto on an earlier day this week (a
  /// "no decision" day doesn't count).
  final bool superUsedThisWeek;
  final bool vetoUsedThisWeek;

  /// Today's cafeteria menu, once someone publishes it (F-52).
  final Menu? menu;

  /// Drivers, seats and who's going on a day the group drives (F-35).
  final CarDay cars;

  TodaySnapshot copyWith({
    Map<String, Step1Choice>? votes,
    Set<String>? absent,
    Set<String>? watchers,
    Set<String>? joined,
    List<Candidate>? candidates,
    Approvals? approvals,
    CarDay? cars,
  }) => TodaySnapshot(
    poll: poll,
    members: members,
    votes: votes ?? this.votes,
    absent: absent ?? this.absent,
    watchers: watchers ?? this.watchers,
    joined: joined ?? this.joined,
    skipDays: skipDays,
    candidates: candidates ?? this.candidates,
    approvals: approvals ?? this.approvals,
    lastVisits: lastVisits,
    ratings: ratings,
    superUsedThisWeek: superUsedThisWeek,
    vetoUsedThisWeek: vetoUsedThisWeek,
    menu: menu,
    cars: cars ?? this.cars,
  );
}

/// `yyyy-MM-dd` for a local date, like `poll_date` and `absent_on`.
String dateKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

class PollRepository {
  PollRepository(this._client);

  final SupabaseClient _client;

  String get myId => _client.auth.currentUser!.id;

  /// How far ahead to look for holidays when finding the next poll day.
  static const lookahead = 21;

  Future<TodaySnapshot> fetchToday(String groupId, DateTime today) async {
    final day = dateKey(today);
    final until = dateKey(today.add(const Duration(days: lookahead)));

    final pollRow = _client
        .from('polls')
        .select(
          'id, status, opens_at, closes_at, closed_at, outcome, close_reason, '
          'winner_place_id, tie_break, closed_by, is_bad_weather, weather, '
          'is_manual, opened_by, fallback, fallback_place_id, fallback_going, '
          'fallback_seats, departed_at, departed_by, nudged_at, nudged_by, '
          'theme_days(${ThemeDay.columns})',
        )
        .eq('group_id', groupId)
        .eq('poll_date', day)
        .maybeSingle();
    final memberRows = _client
        .from('group_members')
        .select('joined_at, away_by_default, profiles(${Profile.columns})')
        .eq('group_id', groupId)
        .order('joined_at');
    final absentRows = _client
        .from('absences')
        .select('user_id')
        .eq('group_id', groupId)
        .eq('absent_on', day);
    final joinRows = _client
        .from('day_joins')
        .select('user_id')
        .eq('group_id', groupId)
        .eq('joined_on', day);
    final holidayRows = _client
        .from('holidays')
        .select('holiday_date, name_tr, name_en')
        .gte('holiday_date', day)
        .lte('holiday_date', until);
    final overrideRows = _client
        .from('group_holiday_overrides')
        .select('holiday_date, is_skipped, note')
        .eq('group_id', groupId)
        .gte('holiday_date', day)
        .lte('holiday_date', until);

    final menuRow = _client
        .from('menus')
        .select(Menu.columns)
        .eq('group_id', groupId)
        .eq('menu_date', day)
        .maybeSingle();

    final pollJson = await pollRow;
    final poll = pollJson == null ? null : Poll.fromJson(pollJson);
    final votes = poll == null
        ? <String, Step1Choice>{}
        : await fetchVotes(poll.id);
    final step2 = poll == null ? null : await _fetchStep2(groupId, poll, today);
    final cars =
        poll != null && poll.isClosed && poll.outcome == PollOutcome.outside
        ? await fetchCars(groupId, poll.id, today)
        : const CarDay();

    final skipDays = <DateTime, SkipDay>{
      for (final row in await holidayRows)
        DateTime.parse(row['holiday_date'] as String): SkipDay(
          nameTr: row['name_tr'] as String?,
          nameEn: row['name_en'] as String?,
        ),
    };
    for (final row in await overrideRows) {
      final date = DateTime.parse(row['holiday_date'] as String);
      if (row['is_skipped'] == true) {
        final note = row['note'] as String?;
        skipDays[date] = skipDays[date] ?? SkipDay(nameTr: note, nameEn: note);
      } else {
        skipDays.remove(date);
      }
    }

    final members = await memberRows;
    return TodaySnapshot(
      poll: poll,
      members: [
        for (final row in members)
          if (row['profiles'] != null)
            Profile.fromJson(row['profiles'] as Map<String, dynamic>),
      ],
      votes: votes,
      absent: {for (final row in await absentRows) row['user_id'] as String},
      watchers: {
        for (final row in members)
          if (row['away_by_default'] == true && row['profiles'] != null)
            (row['profiles'] as Map<String, dynamic>)['id'] as String,
      },
      joined: {for (final row in await joinRows) row['user_id'] as String},
      skipDays: skipDays,
      candidates: step2?.candidates ?? const [],
      approvals: step2?.approvals ?? const {},
      lastVisits: step2?.lastVisits ?? const {},
      ratings: step2?.ratings ?? const {},
      superUsedThisWeek: step2?.superUsed ?? false,
      vetoUsedThisWeek: step2?.vetoUsed ?? false,
      menu: switch (await menuRow) {
        final Map<String, dynamic> row => Menu.fromJson(row),
        null => null,
      },
      cars: cars,
    );
  }

  /// Today's drivers (with the day each last drove for the group), seats and
  /// goers. Empty when the group doesn't drive today.
  Future<CarDay> fetchCars(String groupId, int pollId, DateTime today) async {
    final driverRows = await _client
        .from('poll_drivers')
        .select('user_id, seats, pick_order, rule')
        .eq('poll_id', pollId)
        .order('pick_order', ascending: true);
    if (driverRows.isEmpty) return const CarDay();
    final seats = _client
        .from('poll_car_seats')
        .select('driver_id, seat_no, user_id, auto')
        .eq('poll_id', pollId);
    final goers = _client
        .from('poll_goers')
        .select('user_id, going')
        .eq('poll_id', pollId);
    final history = await _client
        .from('poll_drivers')
        .select('user_id, polls!inner(poll_date, group_id, outcome)')
        .inFilter('user_id', [for (final d in driverRows) d['user_id']])
        .eq('polls.group_id', groupId)
        .eq('polls.outcome', 'outside')
        .lt('polls.poll_date', dateKey(today));
    final last = <String, DateTime>{};
    for (final row in history) {
      final id = row['user_id'] as String;
      final day = DateTime.parse(
        (row['polls'] as Map<String, dynamic>)['poll_date'] as String,
      );
      if (last[id] == null || day.isAfter(last[id]!)) last[id] = day;
    }
    return CarDay(
      drivers: [
        for (final row in driverRows)
          CarDriver.fromJson({
            ...row,
            'last_drove': last[row['user_id']]?.toIso8601String(),
          }),
      ],
      seats: [for (final row in await seats) CarSeat.fromJson(row)],
      going: {
        for (final row in await goers)
          row['user_id'] as String: row['going'] as bool,
      },
    );
  }

  /// "Gelmiyorum" (false) or back in (true).
  Future<void> setGoing(int pollId, bool going) => _client.rpc<void>(
    'set_going',
    params: {'p_poll_id': pollId, 'p_going': going},
  );

  /// Raises `seat_taken`, `seat_not_found`, `already_driving` or
  /// `poll_not_drive`.
  Future<void> takeSeat(int pollId, String driverId, int seatNo) =>
      _client.rpc<void>(
        'take_seat',
        params: {
          'p_poll_id': pollId,
          'p_driver_id': driverId,
          'p_seat_no': seatNo,
        },
      );

  Future<void> leaveSeat(int pollId) =>
      _client.rpc<void>('leave_seat', params: {'p_poll_id': pollId});

  /// "Bugün alamam". Raises `not_driving`.
  Future<void> dropCar(int pollId) =>
      _client.rpc<void>('drop_car', params: {'p_poll_id': pollId});

  /// "Yola çıkıyoruz": seats everyone without one. Returns how many were
  /// placed. Raises `not_driving` for a member who neither drives nor admins.
  Future<int> depart(int pollId) async =>
      (await _client.rpc<num>('depart', params: {'p_poll_id': pollId})).toInt();

  Future<
    ({
      List<Candidate> candidates,
      Approvals approvals,
      Map<int, DateTime> lastVisits,
      Map<int, double> ratings,
      bool superUsed,
      bool vetoUsed,
    })
  >
  _fetchStep2(String groupId, Poll poll, DateTime today) async {
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final candidateRows = _client
        .from('poll_candidates')
        .select(
          'source, proposed_by, created_at, places(${Place.columns}), '
          'vetoes(user_id, created_at)',
        )
        .eq('poll_id', poll.id)
        .order('created_at')
        .order('created_at', referencedTable: 'vetoes');
    final approvalsFuture = fetchApprovals(poll.id);
    final visitRows = _client
        .from('polls')
        .select('poll_date, winner_place_id')
        .eq('group_id', groupId)
        .eq('status', 'closed')
        .not('winner_place_id', 'is', null)
        .lt('poll_date', dateKey(today));
    // Lunch ratings, for the tie-break after the last visit.
    final ratingRows = _client
        .from('lunch_ratings')
        .select('stars, polls!inner(winner_place_id, group_id)')
        .eq('polls.group_id', groupId);
    // Earlier polls this week that count toward the weekly limits.
    final weekRows = await _client
        .from('polls')
        .select('id, outcome')
        .eq('group_id', groupId)
        .gte('poll_date', dateKey(monday))
        .lt('poll_date', dateKey(today));
    final weekIds = [
      for (final row in weekRows)
        if (row['outcome'] != 'no_decision') row['id'] as int,
    ];
    var superUsed = false;
    var vetoUsed = false;
    if (weekIds.isNotEmpty) {
      final supers = _client
          .from('approvals')
          .select('poll_id')
          .eq('user_id', myId)
          .eq('is_super', true)
          .inFilter('poll_id', weekIds)
          .limit(1);
      final vetoes = _client
          .from('vetoes')
          .select('poll_id')
          .eq('user_id', myId)
          .inFilter('poll_id', weekIds)
          .limit(1);
      superUsed = (await supers).isNotEmpty;
      vetoUsed = (await vetoes).isNotEmpty;
    }

    final lastVisits = <int, DateTime>{};
    for (final row in await visitRows) {
      final id = row['winner_place_id'] as int;
      final day = DateTime.parse(row['poll_date'] as String);
      if (lastVisits[id] == null || lastVisits[id]!.isBefore(day)) {
        lastVisits[id] = day;
      }
    }
    final ratingSums = <int, (int, int)>{};
    for (final row in await ratingRows) {
      final id = (row['polls'] as Map<String, dynamic>?)?['winner_place_id'];
      if (id is! int) continue;
      final (sum, count) = ratingSums[id] ?? (0, 0);
      ratingSums[id] = (sum + (row['stars'] as int), count + 1);
    }
    return (
      candidates: [
        for (final row in await candidateRows)
          if (row['places'] != null) Candidate.fromJson(row),
      ],
      approvals: await approvalsFuture,
      lastVisits: lastVisits,
      ratings: {
        for (final MapEntry(key: id, value: (sum, count)) in ratingSums.entries)
          id: sum / count,
      },
      superUsed: superUsed,
      vetoUsed: vetoUsed,
    );
  }

  Future<Approvals> fetchApprovals(int pollId) async {
    final rows = await _client
        .from('approvals')
        .select('place_id, user_id, is_super')
        .eq('poll_id', pollId);
    final result = <int, Map<String, bool>>{};
    for (final row in rows) {
      (result[row['place_id'] as int] ??= {})[row['user_id'] as String] =
          row['is_super'] as bool;
    }
    return result;
  }

  Future<void> setApproval(int pollId, int placeId, bool approved) =>
      _client.rpc<void>(
        'set_approval',
        params: {
          'p_poll_id': pollId,
          'p_place_id': placeId,
          'p_approved': approved,
        },
      );

  /// Super-likes [placeId], or takes the super-like back when null.
  Future<void> setSuperLike(int pollId, int? placeId) => _client.rpc<void>(
    'set_super_like',
    params: {'p_poll_id': pollId, 'p_place_id': placeId},
  );

  Future<void> veto(int pollId, int placeId) => _client.rpc<void>(
    'veto_place',
    params: {'p_poll_id': pollId, 'p_place_id': placeId},
  );

  Future<Map<String, Step1Choice>> fetchVotes(int pollId) async {
    final rows = await _client
        .from('step1_votes')
        .select('user_id, choice')
        .eq('poll_id', pollId);
    return {
      for (final row in rows)
        row['user_id'] as String: Step1Choice.values.byName(
          row['choice'] as String,
        ),
    };
  }

  Future<void> castStep1Vote(int pollId, Step1Choice choice) =>
      _client.rpc<void>(
        'cast_step1_vote',
        params: {'p_poll_id': pollId, 'p_choice': choice.name},
      );

  Future<void> forceClose(int pollId) =>
      _client.rpc<void>('force_close_poll', params: {'p_poll_id': pollId});

  /// Nudges everyone who hasn't voted (admins only, once per poll, in its
  /// last minutes; F-27). Returns how many were waiting. Raises
  /// `nudge_not_yet`, `nudge_already_sent`, `nobody_waiting`, `poll_closed`
  /// or `not_an_admin`.
  Future<int> nudgeWaiting(int pollId) async {
    final count = await _client.rpc<int>(
      'nudge_waiting',
      params: {'p_poll_id': pollId},
    );
    return count;
  }

  /// Opens today's poll by hand (admins only): from [opensAt] (null: now)
  /// until [closesAt], with [placeIds] as the whole list or, when null, the
  /// usual shortlist. Raises `invalid_poll_times`, `invalid_place_picks`,
  /// `place_not_found` or `poll_exists`.
  Future<void> openPoll(
    String groupId, {
    required DateTime closesAt,
    DateTime? opensAt,
    List<int>? placeIds,
  }) => _client.rpc<void>(
    'open_poll',
    params: {
      'p_group_id': groupId,
      'p_closes_at': closesAt.toUtc().toIso8601String(),
      if (opensAt != null) 'p_opens_at': opensAt.toUtc().toIso8601String(),
      'p_place_ids': ?placeIds,
    },
  );

  /// Deletes a poll opened by hand for later, before it starts. Raises
  /// `poll_already_open`.
  Future<void> cancelPoll(int pollId) =>
      _client.rpc<void>('cancel_poll', params: {'p_poll_id': pollId});

  /// Calls [onChange] when today's poll, its votes, shortlist or approvals,
  /// absences, day joins, who is away by default, or the group's menu change.
  /// Returns a function that stops listening.
  VoidCallback watch(
    String groupId, {
    required int? pollId,
    required VoidCallback onChange,
  }) {
    final channel = _client.channel('today:$groupId:${pollId ?? 'none'}');
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'polls',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'group_id',
        value: groupId,
      ),
      callback: (_) => onChange(),
    );
    if (pollId != null) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'step1_votes',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'poll_id',
          value: pollId,
        ),
        callback: (_) => onChange(),
      );
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'poll_candidates',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'poll_id',
          value: pollId,
        ),
        callback: (_) => onChange(),
      );
      // Vetoes are only inserted (and deleted along with their candidate).
      channel.onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'vetoes',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'poll_id',
          value: pollId,
        ),
        callback: (_) => onChange(),
      );
      // Delete events can't be filtered, so filter by poll here.
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'approvals',
        callback: (payload) {
          final row = payload.newRecord.isNotEmpty
              ? payload.newRecord
              : payload.oldRecord;
          if (row['poll_id'] == null || row['poll_id'] == pollId) onChange();
        },
      );
    }
    if (pollId != null) {
      // Delete events can't be filtered; each key carries the poll id.
      for (final table in ['poll_goers', 'poll_drivers', 'poll_car_seats']) {
        channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (payload) {
            final row = payload.newRecord.isNotEmpty
                ? payload.newRecord
                : payload.oldRecord;
            if (row['poll_id'] == null || row['poll_id'] == pollId) {
              onChange();
            }
          },
        );
      }
    }
    // Delete events can't be filtered, so filter by group here.
    for (final table in ['absences', 'day_joins']) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (payload) {
          final row = payload.newRecord.isNotEmpty
              ? payload.newRecord
              : payload.oldRecord;
          if (row['group_id'] == null || row['group_id'] == groupId) {
            onChange();
          }
        },
      );
    }
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'menus',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'group_id',
        value: groupId,
      ),
      callback: (_) => onChange(),
    );
    channel.subscribe();
    return () => _client.removeChannel(channel);
  }
}
