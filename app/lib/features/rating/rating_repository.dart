import 'package:supabase_flutter/supabase_flutter.dart';

/// "Didn't go" as an answer to "how was lunch?"; 1–5 are stars (F-81).
const notWentAnswer = 0;

/// Stars at or below this ask for reasons.
const reasonsMaxStars = 3;

/// Stars at or below this make the place come up less often.
const lowMaxStars = 2;

/// Why a low rating (the keys `rate_lunch_stars` accepts).
enum RatingReason { slow, taste, portion, price, crowded, clean, parking }

/// One outside day's ratings, from `lunch_rating_summary`.
class RatingSummary {
  const RatingSummary({
    required this.pollId,
    required this.rateable,
    this.placeName,
    this.myStars,
    this.going = 0,
    this.count = 0,
    this.average,
    this.distribution = const [0, 0, 0, 0, 0],
    this.placeCount = 0,
    this.placeAverage,
    this.reasons = const {},
    this.notes = const [],
  });

  final int pollId;

  /// An outside day with a place: can be rated.
  final bool rateable;
  final String? placeName;

  /// My answer: 1–5 stars, [notWentAnswer], or null before answering.
  final int? myStars;

  /// Members who voted outside in Step 1.
  final int going;

  /// This day's ratings: how many, their average, and how many of each star
  /// (index 0 is 1★).
  final int count;
  final double? average;
  final List<int> distribution;

  /// Every rated visit to the place, this one included.
  final int placeCount;
  final double? placeAverage;

  /// Reasons of the day's low ratings, counted; notes without names.
  final Map<RatingReason, int> reasons;
  final List<String> notes;

  bool get notWent => myStars == notWentAnswer;

  /// The place's average without my rating on this day, or null if mine is
  /// the only one.
  double? get placeAverageWithoutMe {
    final mine = myStars;
    final avg = placeAverage;
    if (mine == null || mine == notWentAnswer || avg == null) return avg;
    if (placeCount <= 1) return null;
    return (avg * placeCount - mine) / (placeCount - 1);
  }

  factory RatingSummary.fromJson(Map<String, dynamic> json) {
    final dist = [
      for (final n in (json['stars_dist'] as List? ?? const []).take(5))
        n as int,
    ];
    return RatingSummary(
      pollId: json['poll_id'] as int,
      rateable: json['rateable'] == true,
      placeName: json['place_name'] as String?,
      myStars: json['my_stars'] as int?,
      going: json['going'] as int? ?? 0,
      count: json['stars_count'] as int? ?? 0,
      average: (json['stars_avg'] as num?)?.toDouble(),
      distribution: dist.length == 5 ? dist : const [0, 0, 0, 0, 0],
      placeCount: json['place_count'] as int? ?? 0,
      placeAverage: (json['place_avg'] as num?)?.toDouble(),
      reasons: {
        for (final MapEntry(:key, :value)
            in (json['reasons'] as Map<String, dynamic>? ?? const {}).entries)
          ?RatingReason.values.asNameMap()[key]: value as int,
      },
      notes: [...(json['notes'] as List? ?? const []).cast<String>()],
    );
  }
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

  /// Saves my answer: 1–5 stars or [notWentAnswer]; null takes it back.
  /// Reasons and note are kept with up to [reasonsMaxStars].
  Future<RatingSummary> rate(
    int pollId,
    int? stars, {
    Set<RatingReason> reasons = const {},
    String? note,
  }) async {
    final json = await _client.rpc<Map<String, dynamic>>(
      'rate_lunch_stars',
      params: {
        'p_poll_id': pollId,
        'p_stars': stars,
        'p_reasons': [for (final r in reasons) r.name],
        'p_note': note,
      },
    );
    return RatingSummary.fromJson(json);
  }
}
