import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../poll/poll_repository.dart' show dateKey;

/// Tags from the spec (F-41); the database only accepts these.
enum PlaceTag {
  fast('fast'),
  vegetarianFriendly('vegetarian-friendly'),
  takeaway('takeaway'),
  cozy('cozy');

  const PlaceTag(this.key);
  final String key;

  static PlaceTag? fromKey(String key) {
    for (final t in values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

/// How the group gets to a place: on foot up to the group's walking limit,
/// by car beyond it, unless a member pinned one.
enum TravelMode {
  walk('walk'),
  drive('drive');

  const TravelMode(this.key);
  final String key;

  static TravelMode? fromKey(Object? key) {
    for (final m in values) {
      if (m.key == key) return m;
    }
    return null;
  }
}

class Place {
  const Place({
    required this.id,
    required this.name,
    this.cuisine,
    this.walkMinutes,
    this.driveMinutes,
    this.fixedTravelMode,
    this.travelMode,
    this.priceLevel,
    this.tags = const {},
    this.cuisineKeys = const [],
    this.googlePlaceId,
    this.lat,
    this.lng,
    this.notes,
    this.isArchived = false,
  });

  final int id;
  final String name;
  final String? cuisine;
  final int? walkMinutes;
  final int? driveMinutes;

  /// Set by a member to always walk or always drive; null decides by the
  /// group's walking limit.
  final TravelMode? fixedTravelMode;

  /// The mode that applies (computed by the database); null when no travel
  /// time is known.
  final TravelMode? travelMode;

  /// 1–4 (₺–₺₺₺₺).
  final int? priceLevel;
  final Set<PlaceTag> tags;

  /// The themes it fits ("Tema mutfağı", F-45), guessed by the database until
  /// someone changes them. Raw keys, so one this build doesn't know survives
  /// an edit; see `Cuisine`.
  final List<String> cuisineKeys;
  final String? googlePlaceId;
  final double? lat;
  final double? lng;
  final String? notes;
  final bool isArchived;

  /// Minutes to get there the way the group goes; null when unknown.
  int? get travelMinutes => switch (travelMode) {
    TravelMode.drive => driveMinutes,
    TravelMode.walk => walkMinutes,
    null => walkMinutes ?? driveMinutes,
  };

  /// Driving when the mode says so, or when only a driving time is known.
  bool get isDriven =>
      travelMode == TravelMode.drive ||
      (travelMode == null && walkMinutes == null && driveMinutes != null);

  static const columns =
      'id, name, cuisine, walk_minutes, drive_minutes, fixed_travel_mode, '
      'travel_mode, price_level, tags, cuisine_keys, google_place_id, lat, '
      'lng, notes, is_archived';

  factory Place.fromJson(Map<String, dynamic> json) => Place(
    id: json['id'] as int,
    name: json['name'] as String,
    cuisine: json['cuisine'] as String?,
    walkMinutes: json['walk_minutes'] as int?,
    driveMinutes: json['drive_minutes'] as int?,
    fixedTravelMode: TravelMode.fromKey(json['fixed_travel_mode']),
    travelMode: TravelMode.fromKey(json['travel_mode']),
    priceLevel: json['price_level'] as int?,
    tags: {
      for (final key in (json['tags'] as List? ?? const []).cast<String>())
        ?PlaceTag.fromKey(key),
    },
    cuisineKeys: (json['cuisine_keys'] as List? ?? const []).cast<String>(),
    googlePlaceId: json['google_place_id'] as String?,
    lat: (json['lat'] as num?)?.toDouble(),
    lng: (json['lng'] as num?)?.toDouble(),
    notes: json['notes'] as String?,
    isArchived: json['is_archived'] as bool? ?? false,
  );

  /// The shape [Place.fromJson] reads (for the offline cache).
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'cuisine': cuisine,
    'walk_minutes': walkMinutes,
    'drive_minutes': driveMinutes,
    'fixed_travel_mode': fixedTravelMode?.key,
    'travel_mode': travelMode?.key,
    'price_level': priceLevel,
    'tags': [for (final t in tags) t.key],
    'cuisine_keys': cuisineKeys,
    'google_place_id': googlePlaceId,
    'lat': lat,
    'lng': lng,
    'notes': notes,
    'is_archived': isArchived,
  };
}

/// What the user can change on a place (edit form, manual add, import).
class PlaceDraft {
  const PlaceDraft({
    required this.name,
    this.cuisine,
    this.walkMinutes,
    this.driveMinutes,
    this.fixedTravelMode,
    this.priceLevel,
    this.tags = const {},
    this.cuisineKeys,
    this.notes,
    this.googlePlaceId,
    this.lat,
    this.lng,
  });

  final String name;
  final String? cuisine;
  final int? walkMinutes;
  final int? driveMinutes;
  final TravelMode? fixedTravelMode;
  final int? priceLevel;
  final Set<PlaceTag> tags;

  /// Set only when the user changed them: from then on the database stops
  /// guessing for this place.
  final List<String>? cuisineKeys;
  final String? notes;
  final String? googlePlaceId;
  final double? lat;
  final double? lng;

  static String? _blankToNull(String? s) =>
      s == null || s.trim().isEmpty ? null : s.trim();

  Map<String, dynamic> toEditableJson() => {
    'name': name.trim(),
    'cuisine': _blankToNull(cuisine),
    'walk_minutes': walkMinutes,
    'drive_minutes': driveMinutes,
    'fixed_travel_mode': fixedTravelMode?.key,
    'price_level': priceLevel,
    'tags': [
      for (final t in PlaceTag.values)
        if (tags.contains(t)) t.key,
    ],
    'cuisine_keys': ?cuisineKeys,
    'notes': _blankToNull(notes),
  };
}

/// History of a place in this group: past wins and how people rated them.
class PlaceStats {
  const PlaceStats({
    this.visits = const [],
    this.starSum = 0,
    this.ratings = 0,
  });

  /// Days it won, newest first.
  final List<DateTime> visits;

  /// Post-lunch stars, added up, and how many ratings.
  final int starSum;
  final int ratings;

  DateTime? get lastVisit => visits.isEmpty ? null : visits.first;

  /// Average stars (1–5), or null without ratings.
  double? get averageStars => ratings == 0 ? null : starSum / ratings;
}

/// A Google Places search result (from the `places` Edge Function).
class GooglePlace {
  const GooglePlace({
    required this.googlePlaceId,
    required this.name,
    this.cuisine,
    this.address,
    this.rating,
    this.priceLevel,
    this.lat,
    this.lng,
    this.distanceMeters,
    this.walkMinutes,
    this.driveMinutes,
    this.travelMode,
  });

  final String googlePlaceId;
  final String name;
  final String? cuisine;
  final String? address;
  final double? rating;
  final int? priceLevel;
  final double? lat;
  final double? lng;
  final int? distanceMeters;

  /// Estimates from the straight-line distance; saving the place replaces
  /// them with routed times.
  final int? walkMinutes;
  final int? driveMinutes;

  /// The mode the place would get with the group's walking limit.
  final TravelMode? travelMode;

  /// Driving when the mode says so, or when only a driving time is known
  /// (same rule as [Place.isDriven]).
  bool get isDriven =>
      travelMode == TravelMode.drive ||
      (travelMode == null && walkMinutes == null && driveMinutes != null);

  factory GooglePlace.fromJson(Map<String, dynamic> json) => GooglePlace(
    googlePlaceId: json['googlePlaceId'] as String,
    name: json['name'] as String,
    cuisine: json['cuisine'] as String?,
    address: json['address'] as String?,
    rating: (json['rating'] as num?)?.toDouble(),
    priceLevel: json['priceLevel'] as int?,
    lat: (json['lat'] as num?)?.toDouble(),
    lng: (json['lng'] as num?)?.toDouble(),
    distanceMeters: json['distanceMeters'] as int?,
    walkMinutes: json['walkMinutes'] as int?,
    driveMinutes: json['driveMinutes'] as int?,
    travelMode: TravelMode.fromKey(json['travelMode']),
  );

  PlaceDraft toDraft({Set<PlaceTag> tags = const {}}) => PlaceDraft(
    name: name,
    cuisine: cuisine,
    walkMinutes: walkMinutes,
    driveMinutes: driveMinutes,
    priceLevel: priceLevel,
    tags: tags,
    googlePlaceId: googlePlaceId,
    lat: lat,
    lng: lng,
  );
}

/// Today's shortlist as far as places care: which places are on it, and
/// whether the user already used today's proposal (F-22).
class TodayShortlist {
  const TodayShortlist({
    this.openPollId,
    this.placeIds = const {},
    this.myProposal,
  });

  /// The open poll to propose into; null when there is none.
  final int? openPollId;
  final Set<int> placeIds;
  final int? myProposal;
}

/// Another group of the user's to copy places from (F-44).
class ImportSource {
  const ImportSource({
    required this.groupId,
    required this.name,
    required this.places,
    this.officeDistanceMeters,
  });

  final String groupId;
  final String name;

  /// Its active places, by name.
  final List<Place> places;

  /// How far its office is from the target group's; null when either office
  /// is unknown.
  final int? officeDistanceMeters;

  /// Offices this close share travel times (the same rule as
  /// `import_places`).
  static const sameOfficeMeters = 300;

  bool get sameOffice =>
      officeDistanceMeters != null && officeDistanceMeters! < sameOfficeMeters;
}

/// What `import_places` did: new places, archived ones brought back, and how
/// many were already in the list.
class ImportResult {
  const ImportResult({
    this.imported = const [],
    this.restored = const [],
    this.skipped = 0,
  });

  final List<int> imported;
  final List<int> restored;
  final int skipped;

  int get added => imported.length + restored.length;

  factory ImportResult.fromJson(Map<String, dynamic> json) => ImportResult(
    imported: (json['imported'] as List? ?? const []).cast<int>(),
    restored: (json['restored'] as List? ?? const []).cast<int>(),
    skipped: json['skipped'] as int? ?? 0,
  );
}

/// Whether [a] and [b] are the same restaurant for importing: the same
/// Google place, or (when either has no Google id) the same name, ignoring
/// case and surrounding spaces. Mirrors `import_places`.
bool samePlace(Place a, Place b) {
  if (a.googlePlaceId != null && a.googlePlaceId == b.googlePlaceId) {
    return true;
  }
  if (a.googlePlaceId != null && b.googlePlaceId != null) return false;
  return a.name.trim().toLowerCase() == b.name.trim().toLowerCase();
}

/// Great-circle distance in metres.
int distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return (2 * r * math.asin(math.sqrt(h))).round();
}

/// Raised by the `places` Edge Function when Google can't be reached or the
/// key is missing; shown as "search unavailable".
class PlacesSearchUnavailable implements Exception {
  const PlacesSearchUnavailable();
}

class PlacesRepository {
  PlacesRepository(this._client);

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  Future<List<Place>> fetchPlaces(String groupId) async {
    final rows = await _client
        .from('places')
        .select(Place.columns)
        .eq('group_id', groupId)
        .order('name');
    return [for (final row in rows) Place.fromJson(row)];
  }

  /// Past wins and ratings for every place in the group.
  Future<Map<int, PlaceStats>> fetchStats(String groupId) async {
    final polls = await _client
        .from('polls')
        .select('id, poll_date, winner_place_id')
        .eq('group_id', groupId)
        .eq('status', 'closed')
        .not('winner_place_id', 'is', null)
        .order('poll_date', ascending: false);
    if (polls.isEmpty) return {};

    final placeOfPoll = {
      for (final p in polls) p['id'] as int: p['winner_place_id'] as int,
    };
    final ratings = await _client
        .from('lunch_ratings')
        .select('poll_id, stars')
        .inFilter('poll_id', placeOfPoll.keys.toList());

    final visits = <int, List<DateTime>>{};
    for (final p in polls) {
      (visits[p['winner_place_id'] as int] ??= []).add(
        DateTime.parse(p['poll_date'] as String),
      );
    }
    final sum = <int, int>{};
    final total = <int, int>{};
    for (final r in ratings) {
      final place = placeOfPoll[r['poll_id'] as int]!;
      total[place] = (total[place] ?? 0) + 1;
      sum[place] = (sum[place] ?? 0) + (r['stars'] as int);
    }
    return {
      for (final id in {...visits.keys, ...total.keys})
        id: PlaceStats(
          visits: visits[id] ?? const [],
          starSum: sum[id] ?? 0,
          ratings: total[id] ?? 0,
        ),
    };
  }

  Future<TodayShortlist> fetchTodayShortlist(
    String groupId,
    DateTime today,
  ) async {
    final poll = await _client
        .from('polls')
        .select('id, status, closes_at')
        .eq('group_id', groupId)
        .eq('poll_date', dateKey(today))
        .maybeSingle();
    if (poll == null) return const TodayShortlist();
    final id = poll['id'] as int;
    final rows = await _client
        .from('poll_candidates')
        .select('place_id, proposed_by')
        .eq('poll_id', id);
    final open =
        poll['status'] == 'open' &&
        DateTime.parse(poll['closes_at'] as String).isAfter(DateTime.now());
    int? mine;
    for (final r in rows) {
      if (r['proposed_by'] == _uid) mine = r['place_id'] as int;
    }
    return TodayShortlist(
      openPollId: open ? id : null,
      // Vetoed places stay on the list (F-24).
      placeIds: {for (final r in rows) r['place_id'] as int},
      myProposal: mine,
    );
  }

  Future<Place> add(String groupId, PlaceDraft draft) async {
    final row = await _client
        .from('places')
        .insert({
          ...draft.toEditableJson(),
          'group_id': groupId,
          'created_by': _uid,
          'google_place_id': draft.googlePlaceId,
          'lat': draft.lat,
          'lng': draft.lng,
        })
        .select(Place.columns)
        .single();
    final place = Place.fromJson(row);
    if (place.lat == null || place.lng == null) return place;
    // Swap the search estimates for routed walking and driving times.
    if (!await refreshTravelTimes(groupId, [place.id])) return place;
    final fresh = await _client
        .from('places')
        .select(Place.columns)
        .eq('id', place.id)
        .maybeSingle();
    return fresh == null ? place : Place.fromJson(fresh);
  }

  Future<Place> update(int placeId, PlaceDraft draft) async {
    final row = await _client
        .from('places')
        .update(draft.toEditableJson())
        .eq('id', placeId)
        .select(Place.columns)
        .single();
    return Place.fromJson(row);
  }

  /// Asks the `places` function for routed walking and driving times and
  /// stores them on the places (at most 25). With [keepWalk], a walking time
  /// already set (perhaps by hand) stays. Returns whether any place changed;
  /// failures only mean the old times stay.
  Future<bool> refreshTravelTimes(
    String groupId,
    List<int> placeIds, {
    bool keepWalk = false,
  }) async {
    if (placeIds.isEmpty) return false;
    try {
      final res = await _client.functions.invoke(
        'places',
        body: {
          'action': 'travel',
          'groupId': groupId,
          'placeIds': placeIds.take(25).toList(),
          'keepWalk': keepWalk,
        },
      );
      final data = res.data as Map<String, dynamic>;
      return (data['places'] as List? ?? const []).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Places with a location but no driving time yet (added before driving
  /// times existed): fills them in, keeping their walking times. Returns
  /// whether any changed.
  Future<bool> fillMissingTravelTimes(String groupId, List<Place> places) =>
      refreshTravelTimes(groupId, [
        for (final p in places)
          if (!p.isArchived &&
              p.driveMinutes == null &&
              p.lat != null &&
              p.lng != null)
            p.id,
      ], keepWalk: true);

  /// The user's other groups that have active places, with how far their
  /// offices are from [targetGroupId]'s.
  Future<List<ImportSource>> fetchImportSources(String targetGroupId) async {
    final rows = await _client
        .from('group_members')
        .select('joined_at, groups(id, name, office_lat, office_lng)')
        .eq('user_id', _uid)
        .order('joined_at');
    final groups = [for (final r in rows) r['groups'] as Map<String, dynamic>];
    final target = groups.where((g) => g['id'] == targetGroupId).firstOrNull;
    final others = [
      for (final g in groups)
        if (g['id'] != targetGroupId) g,
    ];
    if (others.isEmpty) return const [];

    final placeRows = await _client
        .from('places')
        .select('${Place.columns}, group_id')
        .inFilter('group_id', [for (final g in others) g['id'] as String])
        .eq('is_archived', false)
        .order('name');
    final byGroup = <String, List<Place>>{};
    for (final row in placeRows) {
      (byGroup[row['group_id'] as String] ??= []).add(Place.fromJson(row));
    }

    double? coord(Map<String, dynamic>? g, String key) =>
        (g?[key] as num?)?.toDouble();
    final tLat = coord(target, 'office_lat'),
        tLng = coord(target, 'office_lng');
    return [
      for (final g in others)
        if (byGroup[g['id']] case final places? when places.isNotEmpty)
          ImportSource(
            groupId: g['id'] as String,
            name: g['name'] as String,
            places: places,
            officeDistanceMeters: switch ((
              tLat,
              tLng,
              coord(g, 'office_lat'),
              coord(g, 'office_lng'),
            )) {
              (final a?, final b?, final c?, final d?) => distanceMeters(
                a,
                b,
                c,
                d,
              ),
              _ => null,
            },
          ),
    ];
  }

  /// Copies [placeIds] from the user's other groups into [groupId]
  /// (`import_places`). Raises `invalid_import` or `place_not_found`.
  Future<ImportResult> importPlaces(String groupId, List<int> placeIds) async {
    final res = await _client.rpc<Map<String, dynamic>>(
      'import_places',
      params: {'p_group_id': groupId, 'p_place_ids': placeIds},
    );
    return ImportResult.fromJson(res);
  }

  /// Routed travel times for imported places, 25 at a time. Returns whether
  /// any place changed.
  Future<bool> refreshTravelTimesInBatches(
    String groupId,
    List<int> placeIds,
  ) async {
    var changed = false;
    for (var i = 0; i < placeIds.length; i += 25) {
      final batch = placeIds.sublist(i, math.min(i + 25, placeIds.length));
      if (await refreshTravelTimes(groupId, batch)) changed = true;
    }
    return changed;
  }

  Future<void> setArchived(int placeId, bool archived) => _client
      .from('places')
      .update({'is_archived': archived})
      .eq('id', placeId);

  Future<void> propose(int pollId, int placeId) => _client.rpc<void>(
    'propose_place',
    params: {'p_poll_id': pollId, 'p_place_id': placeId},
  );

  Future<List<GooglePlace>> searchGoogle(
    String groupId,
    String query,
    String lang,
  ) => _callPlaces({
    'action': 'search',
    'groupId': groupId,
    'query': query,
    'lang': lang,
  });

  /// Popular restaurants close to the office, for a group's first places.
  Future<List<GooglePlace>> nearby(String groupId, String lang) =>
      _callPlaces({'action': 'nearby', 'groupId': groupId, 'lang': lang});

  Future<List<GooglePlace>> _callPlaces(Map<String, dynamic> body) async {
    try {
      final res = await _client.functions.invoke('places', body: body);
      final data = res.data as Map<String, dynamic>;
      return [
        for (final r in (data['results'] as List? ?? const []))
          GooglePlace.fromJson(r as Map<String, dynamic>),
      ];
    } on FunctionException {
      throw const PlacesSearchUnavailable();
    }
  }
}
