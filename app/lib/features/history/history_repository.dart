import 'package:supabase_flutter/supabase_flutter.dart';

import '../menu/menu_repository.dart';
import '../poll/poll_repository.dart';
import '../rating/rating_repository.dart';

/// How a past day ended, for the list's icon and title. [holiday] and
/// [closed] are workdays with no poll: a public holiday, or a day the group
/// marked as closed.
enum HistoryKind { outside, cafeteria, fallback, noDecision, holiday, closed }

/// One past day of a group (F-80), from `group_history`.
class HistoryDay {
  const HistoryDay({
    required this.pollId,
    required this.date,
    required this.kind,
    this.cafeteriaVotes = 0,
    this.outsideVotes = 0,
    this.closeReason,
    this.tieBreak,
    this.isBadWeather = false,
    this.weather,
    this.winnerName,
    this.mySuperWon = false,
    this.ratingCount = 0,
    this.ratingAverage,
    this.skipNameTr,
    this.skipNameEn,
  });

  /// Null on a day with no poll ([isSkipped]).
  final int? pollId;

  /// The poll's local date (midnight).
  final DateTime date;
  final HistoryKind kind;
  final int cafeteriaVotes;
  final int outsideVotes;
  final CloseReason? closeReason;
  final TieBreak? tieBreak;
  final bool isBadWeather;
  final PollWeather? weather;
  final String? winnerName;

  /// The user's super-like went to the winning place.
  final bool mySuperWon;

  /// Post-lunch ratings: how many, and their average stars (null if none).
  final int ratingCount;
  final double? ratingAverage;

  /// The holiday's name, or the group's note for a closed day.
  final String? skipNameTr;
  final String? skipNameEn;

  bool get isCafeteria =>
      kind == HistoryKind.cafeteria || kind == HistoryKind.fallback;

  /// No poll that day: nothing to open.
  bool get isSkipped =>
      kind == HistoryKind.holiday || kind == HistoryKind.closed;

  String? skipName(String languageCode) => languageCode == 'tr'
      ? skipNameTr ?? skipNameEn
      : skipNameEn ?? skipNameTr;

  factory HistoryDay.fromJson(Map<String, dynamic> json) {
    final outcome = json['outcome'] as String?;
    return HistoryDay(
      pollId: json['poll_id'] as int?,
      date: DateTime.parse(json['poll_date'] as String),
      skipNameTr: json['skip_name_tr'] as String?,
      skipNameEn: json['skip_name_en'] as String?,
      kind: switch ((json['skip_kind'], outcome)) {
        ('holiday', _) => HistoryKind.holiday,
        ('closed', _) => HistoryKind.closed,
        (_, 'outside') => HistoryKind.outside,
        (_, 'cafeteria') when json['is_fallback'] == true =>
          HistoryKind.fallback,
        (_, 'cafeteria') => HistoryKind.cafeteria,
        _ => HistoryKind.noDecision,
      },
      cafeteriaVotes: json['cafeteria_votes'] as int? ?? 0,
      outsideVotes: json['outside_votes'] as int? ?? 0,
      closeReason: switch (json['close_reason']) {
        'deadline' => CloseReason.deadline,
        'all_voted' => CloseReason.allVoted,
        'forced' => CloseReason.forced,
        _ => null,
      },
      tieBreak: switch (json['tie_break']) {
        'last_visit' => TieBreak.lastVisit,
        'rating' => TieBreak.rating,
        'super_like' => TieBreak.superLike,
        'random' => TieBreak.random,
        _ => null,
      },
      isBadWeather: json['is_bad_weather'] as bool? ?? false,
      weather: switch (json['weather']) {
        final Map<String, dynamic> w => PollWeather.fromJson(w),
        _ => null,
      },
      winnerName: json['winner_name'] as String?,
      mySuperWon: json['my_super_won'] == true,
      ratingCount: json['rating_count'] as int? ?? 0,
      ratingAverage: (json['rating_avg'] as num?)?.toDouble(),
    );
  }
}

/// A place on a past day's shortlist, with its Step 2 score.
class HistoryCandidate {
  const HistoryCandidate({
    required this.placeId,
    required this.name,
    required this.score,
    this.superLikedBy = const [],
    this.vetoedBy = const [],
  });

  final int placeId;
  final String name;

  /// Approvals, +1 per super-like, -2 per veto (F-24); can be below zero.
  final int score;
  final List<String> superLikedBy;

  /// Names of the members who vetoed it ('—' for a deleted account).
  final List<String> vetoedBy;

  bool get vetoed => vetoedBy.isNotEmpty;
}

/// What the day sheet shows beyond the list row.
class HistoryDetail {
  const HistoryDetail({
    required this.candidates,
    this.menu,
    this.reasons = const {},
    this.notes = const [],
  });

  /// Highest score first.
  final List<HistoryCandidate> candidates;

  /// The cafeteria menu that day, if one was published.
  final Menu? menu;

  /// Low-rating reasons and notes of an outside day, without names (F-81).
  final Map<RatingReason, int> reasons;
  final List<String> notes;
}

class HistoryRepository {
  HistoryRepository(this._client);

  final SupabaseClient _client;

  static const pageSize = 40;

  /// Closed polls, newest first; pass the oldest date you have as [before]
  /// for the next page.
  Future<List<HistoryDay>> fetchDays(String groupId, {DateTime? before}) async {
    final rows = await _client.rpc<List<dynamic>>(
      'group_history',
      params: {
        'p_group_id': groupId,
        'p_before': before == null ? null : dateKey(before),
        'p_limit': pageSize,
      },
    );
    return [
      for (final r in rows) HistoryDay.fromJson(r as Map<String, dynamic>),
    ];
  }

  Future<HistoryDetail> fetchDetail(String groupId, HistoryDay day) async {
    final candidateRows = _client
        .from('poll_candidates')
        .select(
          'place_id, places(name), '
          'vetoes(created_at, profiles(display_name))',
        )
        .eq('poll_id', day.pollId!)
        .order('created_at', referencedTable: 'vetoes');
    final approvalRows = _client
        .from('approvals')
        .select('place_id, is_super, profiles(display_name)')
        .eq('poll_id', day.pollId!);
    final menuRow = day.isCafeteria
        ? _client
              .from('menus')
              .select(Menu.columns)
              .eq('group_id', groupId)
              .eq('menu_date', dateKey(day.date))
              .maybeSingle()
        : Future<Map<String, dynamic>?>.value(null);

    final ratingRow = day.kind == HistoryKind.outside
        ? _client.rpc<Map<String, dynamic>>(
            'lunch_rating_summary',
            params: {'p_poll_id': day.pollId!},
          )
        : Future<Map<String, dynamic>?>.value(null);

    final scores = <int, int>{};
    final supers = <int, List<String>>{};
    for (final a in await approvalRows) {
      final place = a['place_id'] as int;
      final isSuper = a['is_super'] == true;
      scores[place] = (scores[place] ?? 0) + (isSuper ? 2 : 1);
      if (isSuper) {
        final name =
            (a['profiles'] as Map<String, dynamic>?)?['display_name']
                as String?;
        if (name != null) (supers[place] ??= []).add(name);
      }
    }
    final candidates = [
      for (final c in await candidateRows)
        () {
          final vetoes = c['vetoes'] as List<dynamic>? ?? const [];
          return HistoryCandidate(
            placeId: c['place_id'] as int,
            name:
                (c['places'] as Map<String, dynamic>?)?['name'] as String? ??
                '—',
            score: (scores[c['place_id']] ?? 0) - 2 * vetoes.length,
            superLikedBy: supers[c['place_id']] ?? const [],
            vetoedBy: [
              for (final v in vetoes)
                ((v as Map<String, dynamic>)['profiles']
                            as Map<String, dynamic>?)?['display_name']
                        as String? ??
                    '—',
            ],
          );
        }(),
    ]..sort((a, b) => b.score.compareTo(a.score));
    final menu = await menuRow;
    final rating = switch (await ratingRow) {
      final Map<String, dynamic> r => RatingSummary.fromJson(r),
      _ => null,
    };
    return HistoryDetail(
      candidates: candidates,
      menu: menu == null ? null : Menu.fromJson(menu),
      reasons: rating?.reasons ?? const {},
      notes: rating?.notes ?? const [],
    );
  }
}
