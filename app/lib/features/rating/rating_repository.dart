import 'package:supabase_flutter/supabase_flutter.dart';

/// An answer to "how was lunch?" (F-81).
enum LunchRating {
  up(1),
  down(-1),
  notWent(0);

  const LunchRating(this.value);

  final int value;

  static LunchRating? fromValue(Object? v) => switch (v) {
    1 => up,
    -1 => down,
    0 => notWent,
    _ => null,
  };
}

/// Why a 👎 (the keys `rate_lunch` accepts).
enum RatingReason { slow, taste, portion, price, crowded, clean }

/// One outside day's ratings, from `lunch_rating_summary`.
class RatingSummary {
  const RatingSummary({
    required this.pollId,
    required this.rateable,
    this.placeName,
    this.myRating,
    this.ups = 0,
    this.downs = 0,
    this.going = 0,
    this.placeUps = 0,
    this.placeDowns = 0,
    this.reasons = const {},
    this.notes = const [],
  });

  final int pollId;

  /// An outside day with a place: can be rated.
  final bool rateable;
  final String? placeName;
  final LunchRating? myRating;

  /// This day's 👍 and 👎.
  final int ups;
  final int downs;

  /// Members who voted outside in Step 1.
  final int going;

  /// Every rated visit to the place, this one included.
  final int placeUps;
  final int placeDowns;

  /// 👎 reasons of the day, counted; notes without names.
  final Map<RatingReason, int> reasons;
  final List<String> notes;

  /// The place's 👍 share in percent, or null with no ratings.
  int? get placePercent => _pct(placeUps, placeDowns);

  /// The same, without my answer on this day.
  int? get placePercentWithoutMe => _pct(
    placeUps - (myRating == LunchRating.up ? 1 : 0),
    placeDowns - (myRating == LunchRating.down ? 1 : 0),
  );

  static int? _pct(int ups, int downs) =>
      ups + downs == 0 ? null : (ups * 100 / (ups + downs)).round();

  factory RatingSummary.fromJson(Map<String, dynamic> json) => RatingSummary(
    pollId: json['poll_id'] as int,
    rateable: json['rateable'] == true,
    placeName: json['place_name'] as String?,
    myRating: LunchRating.fromValue(json['my_rating']),
    ups: json['ups'] as int? ?? 0,
    downs: json['downs'] as int? ?? 0,
    going: json['going'] as int? ?? 0,
    placeUps: json['place_ups'] as int? ?? 0,
    placeDowns: json['place_downs'] as int? ?? 0,
    reasons: {
      for (final MapEntry(:key, :value)
          in (json['reasons'] as Map<String, dynamic>? ?? const {}).entries)
        ?RatingReason.values.asNameMap()[key]: value as int,
    },
    notes: [...(json['notes'] as List? ?? const []).cast<String>()],
  );
}

class RatingRepository {
  RatingRepository(this._client);

  final SupabaseClient _client;

  Future<RatingSummary> summary(int pollId) async {
    final json = await _client.rpc<Map<String, dynamic>>(
      'lunch_rating_summary',
      params: {'p_poll_id': pollId},
    );
    return RatingSummary.fromJson(json);
  }

  /// Saves my answer; null takes it back. Reasons and note go with a 👎.
  Future<RatingSummary> rate(
    int pollId,
    LunchRating? rating, {
    Set<RatingReason> reasons = const {},
    String? note,
  }) async {
    final json = await _client.rpc<Map<String, dynamic>>(
      'rate_lunch',
      params: {
        'p_poll_id': pollId,
        'p_rating': rating?.value,
        'p_reasons': [for (final r in reasons) r.name],
        'p_note': note,
      },
    );
    return RatingSummary.fromJson(json);
  }
}
