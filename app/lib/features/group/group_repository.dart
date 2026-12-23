import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart' show TimeOfDay;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The signed-in user's global profile (`public.profiles`).
class Profile {
  const Profile({
    required this.id,
    required this.displayName,
    required this.locale,
    required this.avatarColor,
    this.avatarPath,
    this.carSeats,
    this.noCarOn,
  });

  /// The columns [Profile.fromJson] reads.
  static const columns =
      'id, display_name, locale, avatar_color, avatar_url, car_seats, no_car_on';

  final String id;
  final String displayName;
  final String locale;

  /// Palette key, see [AvatarColor].
  final String avatarColor;

  /// Object path in the private `avatars` bucket, or null without a photo.
  final String? avatarPath;

  /// Seats in the user's car including the driver; null without a car
  /// (F-35).
  final int? carSeats;

  /// The day the car isn't with them ("Bugün arabam yok").
  final DateTime? noCarOn;

  /// Has a car with them on [day].
  bool hasCarOn(DateTime day) =>
      carSeats != null &&
      (noCarOn == null ||
          noCarOn!.year != day.year ||
          noCarOn!.month != day.month ||
          noCarOn!.day != day.day);

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    displayName: json['display_name'] as String,
    locale: json['locale'] as String,
    avatarColor: json['avatar_color'] as String? ?? 'terracotta',
    avatarPath: json['avatar_url'] as String?,
    carSeats: (json['car_seats'] as num?)?.toInt(),
    noCarOn: switch (json['no_car_on']) {
      final String d => DateTime.parse(d),
      _ => null,
    },
  );

  /// The shape [Profile.fromJson] reads (for the offline cache).
  Map<String, dynamic> toJson() => {
    'id': id,
    'display_name': displayName,
    'locale': locale,
    'avatar_color': avatarColor,
    'avatar_url': avatarPath,
    'car_seats': carSeats,
    'no_car_on': switch (noCarOn) {
      final DateTime d =>
        '${d.year.toString().padLeft(4, '0')}-'
            '${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}',
      null => null,
    },
  };
}

class Group {
  const Group({
    required this.id,
    required this.name,
    required this.inviteCode,
    this.pollOpen = const TimeOfDay(hour: 10, minute: 30),
    this.pollClose = const TimeOfDay(hour: 11, minute: 45),
    this.workdays = const {1, 2, 3, 4, 5},
    this.ratingPrompt = const TimeOfDay(hour: 13, minute: 30),
    this.autoPolls = true,
    this.carSeatsEnabled = true,
    this.themesEnabled = true,
  });

  final String id;
  final String name;
  final String inviteCode;
  final TimeOfDay pollOpen;
  final TimeOfDay pollClose;

  /// ISO weekdays with a poll (1 = Monday), like [DateTime.weekday].
  final Set<int> workdays;

  /// When members are asked how lunch was (F-81).
  final TimeOfDay ratingPrompt;

  /// Polls open by themselves on [workdays]; when false, admins open them by
  /// hand (`open_poll`).
  final bool autoPolls;

  /// Drivers and seats are picked on days the group drives (F-35).
  final bool carSeatsEnabled;

  /// On famous days a place that fits joins the vote ("Temalı günler", F-45).
  final bool themesEnabled;

  factory Group.fromJson(Map<String, dynamic> json) => Group(
    id: json['id'] as String,
    name: json['name'] as String,
    inviteCode: json['invite_code'] as String,
    pollOpen:
        _time(json['poll_open_time']) ?? const TimeOfDay(hour: 10, minute: 30),
    pollClose:
        _time(json['poll_close_time']) ?? const TimeOfDay(hour: 11, minute: 45),
    workdays:
        (json['workdays'] as List?)?.cast<int>().toSet() ??
        const {1, 2, 3, 4, 5},
    ratingPrompt:
        _time(json['rating_prompt_time']) ??
        const TimeOfDay(hour: 13, minute: 30),
    autoPolls: json['auto_polls'] as bool? ?? true,
    carSeatsEnabled: json['car_seats_enabled'] as bool? ?? false,
    themesEnabled: json['themes_enabled'] as bool? ?? false,
  );

  /// This group with themed days turned [on] or off, before it's reloaded.
  Group withThemes(bool on) => Group(
    id: id,
    name: name,
    inviteCode: inviteCode,
    pollOpen: pollOpen,
    pollClose: pollClose,
    workdays: workdays,
    ratingPrompt: ratingPrompt,
    autoPolls: autoPolls,
    carSeatsEnabled: carSeatsEnabled,
    themesEnabled: on,
  );

  /// Postgres `time` comes as "HH:MM:SS".
  static TimeOfDay? _time(Object? value) {
    if (value is! String) return null;
    final parts = value.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }
}

/// When a group polls: work days and the daily times (local to the group).
class GroupSchedule {
  const GroupSchedule({
    this.workdays = const {1, 2, 3, 4, 5},
    this.pollOpen = const TimeOfDay(hour: 10, minute: 30),
    this.menuReminder = const TimeOfDay(hour: 10, minute: 45),
    this.pollClose = const TimeOfDay(hour: 11, minute: 45),
  });

  /// ISO weekdays (1 = Monday), like [DateTime.weekday].
  final Set<int> workdays;
  final TimeOfDay pollOpen;
  final TimeOfDay menuReminder;
  final TimeOfDay pollClose;

  /// Mirrors the server check: at least one day, and
  /// open ≤ menu reminder < close.
  bool get isValid =>
      workdays.isNotEmpty &&
      _minutes(pollOpen) <= _minutes(menuReminder) &&
      _minutes(menuReminder) < _minutes(pollClose);

  GroupSchedule copyWith({
    Set<int>? workdays,
    TimeOfDay? pollOpen,
    TimeOfDay? menuReminder,
    TimeOfDay? pollClose,
  }) => GroupSchedule(
    workdays: workdays ?? this.workdays,
    pollOpen: pollOpen ?? this.pollOpen,
    menuReminder: menuReminder ?? this.menuReminder,
    pollClose: pollClose ?? this.pollClose,
  );

  Map<String, Object> toRpcParams() => {
    'p_workdays': (workdays.toList()..sort()),
    'p_poll_open_time': _sqlTime(pollOpen),
    'p_menu_reminder_time': _sqlTime(menuReminder),
    'p_poll_close_time': _sqlTime(pollClose),
  };

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  static String _sqlTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// An address search result from the `geo` Edge Function.
class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.address,
    required this.point,
  });

  final String name;
  final String address;
  final LatLng point;

  factory PlaceResult.fromJson(Map<String, dynamic> json) => PlaceResult(
    name: json['name'] as String,
    address: json['address'] as String,
    point: LatLng(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    ),
  );
}

/// Someone in a group, with their role there.
class GroupMember {
  const GroupMember({
    required this.profile,
    required this.role,
    required this.joinedAt,
  });

  final Profile profile;
  final String role;
  final DateTime joinedAt;

  bool get isAdmin => role == 'admin';
}

/// A group the user belongs to, with their role in it.
class Membership {
  const Membership({required this.group, required this.role});

  final Group group;
  final String role;

  bool get isAdmin => role == 'admin';
}

/// See [GroupRepository.checkAccountDeletion].
class AccountDeletionCheck {
  const AccountDeletionCheck({required this.handOver, required this.deleted});

  /// Groups where the user is the only admin and others remain.
  final List<Membership> handOver;

  /// Groups the user is alone in; they're deleted with the account.
  final List<Membership> deleted;
}

/// The account can't be deleted yet: the user is the only admin of these
/// groups, which still have other members (server code `last_admin`).
class AccountDeletionBlocked implements Exception {
  const AccountDeletionBlocked(this.groupIds);

  final List<String> groupIds;

  @override
  String toString() => 'AccountDeletionBlocked($groupIds)';
}

/// Profile and group membership calls. Writes go through RPCs (see
/// supabase/migrations/*_multi_group.sql); errors carry snake_case codes.
/// The user's day in one group: out ([absent]), away by default
/// ([watcher]) and, for a watcher, joined today ([joined]).
class DayStatus {
  const DayStatus({
    required this.absent,
    required this.watcher,
    required this.joined,
  });

  final bool absent;
  final bool watcher;
  final bool joined;

  /// A watcher who hasn't joined today.
  bool get watching => watcher && !joined && !absent;

  /// Not counted today, either way.
  bool get out => absent || watching;

  DayStatus copyWith({bool? absent, bool? watcher, bool? joined}) => DayStatus(
    absent: absent ?? this.absent,
    watcher: watcher ?? this.watcher,
    joined: joined ?? this.joined,
  );
}

class GroupRepository {
  GroupRepository(this._client);

  static const _activeGroupKey = 'active_group_id';

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  /// The signed-in user's id.
  String get myId => _uid;

  Future<Profile?> fetchMyProfile() async {
    final row = await _client
        .from('profiles')
        .select(Profile.columns)
        .eq('id', _uid)
        .maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  Future<Profile> saveMyProfile({
    required String displayName,
    required String locale,
    required String avatarColor,
  }) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'upsert_my_profile',
      params: {
        'p_display_name': displayName,
        'p_locale': locale,
        'p_avatar_color': avatarColor,
      },
    );
    return Profile.fromJson(row);
  }

  static const avatarBucket = 'avatars';

  /// Uploads a profile photo into the user's own folder and returns its path.
  /// Each upload gets a new name, so cached images never go stale.
  Future<String> uploadAvatar(
    Uint8List bytes, {
    required String extension,
  }) async {
    final ext = extension.toLowerCase() == 'jpeg'
        ? 'jpg'
        : extension.toLowerCase();
    final contentType = switch (ext) {
      'jpg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => throw ArgumentError.value(
        extension,
        'extension',
        'unsupported image type',
      ),
    };
    final path = '$_uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _client.storage
        .from(avatarBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    return path;
  }

  /// Points the profile at an uploaded photo, or removes it with null.
  /// Deletes one of the user's own photos from storage (after it was
  /// replaced or removed).
  Future<void> deleteAvatar(String path) async {
    await _client.storage.from(avatarBucket).remove([path]);
    _avatarUrls.remove(path);
  }

  Future<Profile> setMyAvatar(String? path) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'set_my_avatar',
      params: {'p_path': path},
    );
    return Profile.fromJson(row);
  }

  Future<List<Membership>> fetchMyGroups() async {
    final rows = await _client
        .from('group_members')
        .select(
          'role, joined_at, '
          'groups(id, name, invite_code, poll_open_time, poll_close_time, '
          'workdays, rating_prompt_time, auto_polls, car_seats_enabled, '
          'themes_enabled)',
        )
        .eq('user_id', _uid)
        .order('joined_at');
    return [
      for (final row in rows)
        Membership(
          group: Group.fromJson(row['groups'] as Map<String, dynamic>),
          role: row['role'] as String,
        ),
    ];
  }

  /// Creates a group with [schedule] and [office] and makes the user its
  /// admin. Raises `invalid_schedule` if the times are out of order and
  /// `invalid_location` for coordinates out of range. Without [autoPolls]
  /// the schedule isn't sent: the server keeps its defaults.
  Future<Group> createGroup(
    String name, {
    GroupSchedule schedule = const GroupSchedule(),
    LatLng? office,
    bool autoPolls = true,
  }) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'create_group',
      params: {
        'p_name': name,
        if (autoPolls) ...schedule.toRpcParams() else 'p_auto_polls': false,
        if (office != null) ...{
          'p_office_lat': office.latitude,
          'p_office_lng': office.longitude,
        },
      },
    );
    return Group.fromJson(row);
  }

  /// Address or building search (Google Places, through the `geo` Edge
  /// Function), biased towards [near] when given.
  Future<List<PlaceResult>> searchPlaces(
    String query, {
    required String lang,
    LatLng? near,
  }) async {
    final res = await _client.functions.invoke(
      'geo',
      body: {
        'action': 'search',
        'query': query,
        'lang': lang,
        if (near != null) 'near': {'lat': near.latitude, 'lng': near.longitude},
      },
    );
    final results = (res.data as Map<String, dynamic>)['results'] as List;
    return [
      for (final r in results) PlaceResult.fromJson(r as Map<String, dynamic>),
    ];
  }

  /// A short label for [point], like "Kızılay, Çankaya", or null if there is
  /// none.
  Future<String?> placeLabel(LatLng point, {required String lang}) async {
    final res = await _client.functions.invoke(
      'geo',
      body: {
        'action': 'reverse',
        'lat': point.latitude,
        'lng': point.longitude,
        'lang': lang,
      },
    );
    return (res.data as Map<String, dynamic>)['label'] as String?;
  }

  Future<Group> joinGroup(String inviteCode) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'join_group',
      params: {'p_invite_code': inviteCode},
    );
    return Group.fromJson(row);
  }

  /// Member count per group, for the given groups.
  Future<Map<String, int>> fetchMemberCounts(Iterable<String> groupIds) async {
    final rows = await _client
        .from('group_members')
        .select('group_id')
        .inFilter('group_id', groupIds.toList());
    final counts = <String, int>{};
    for (final row in rows) {
      final id = row['group_id'] as String;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    return counts;
  }

  /// Active (not archived) places in a group.
  Future<int> countPlaces(String groupId) async {
    final rows = await _client
        .from('places')
        .select('id')
        .eq('group_id', groupId)
        .eq('is_archived', false);
    return rows.length;
  }

  /// `absent_on` is a local date (`yyyy-MM-dd`), like poll dates.
  static String _dateKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  Future<bool> isAbsent(String groupId, DateTime day) async {
    final row = await _client
        .from('absences')
        .select('absent_on')
        .eq('group_id', groupId)
        .eq('user_id', _uid)
        .eq('absent_on', _dateKey(day))
        .maybeSingle();
    return row != null;
  }

  /// Marks the user as out (or back in) for [day] in this group only.
  Future<void> setAbsent(String groupId, DateTime day, bool absent) async {
    final key = {
      'group_id': groupId,
      'user_id': _uid,
      'absent_on': _dateKey(day),
    };
    if (absent) {
      await _client.from('absences').upsert(key, ignoreDuplicates: true);
    } else {
      await _client.from('absences').delete().match(key);
    }
  }

  /// Whether the user is out today, away by default ("Genelde katılmıyorum")
  /// or joined today, in one group.
  Future<DayStatus> fetchDayStatus(String groupId, DateTime day) async {
    final absent = isAbsent(groupId, day);
    final member = _client
        .from('group_members')
        .select('away_by_default')
        .eq('group_id', groupId)
        .eq('user_id', _uid)
        .maybeSingle();
    final joined = _client
        .from('day_joins')
        .select('joined_on')
        .eq('group_id', groupId)
        .eq('user_id', _uid)
        .eq('joined_on', _dateKey(day))
        .maybeSingle();
    return DayStatus(
      absent: await absent,
      watcher: (await member)?['away_by_default'] == true,
      joined: await joined != null,
    );
  }

  /// A watcher joins for [day]. The server also drops the day's absence.
  Future<void> joinDay(String groupId, DateTime day) =>
      _client.from('day_joins').upsert({
        'group_id': groupId,
        'user_id': _uid,
        'joined_on': _dateKey(day),
      }, ignoreDuplicates: true);

  /// Out by default in this group, joining only on days the user votes or
  /// says so. Turning it on after voting today keeps today joined.
  Future<void> setAwayByDefault(String groupId, bool on) => _client.rpc<void>(
    'set_away_by_default',
    params: {'p_group_id': groupId, 'p_on': on},
  );

  final _avatarUrls = <String, String>{};

  /// A short-lived URL for a photo in the private avatars bucket. Storage RLS
  /// decides who may get one (the owner and group-mates).
  Future<String> avatarUrl(String path) async =>
      _avatarUrls[path] ??= await _client.storage
          .from(avatarBucket)
          .createSignedUrl(path, 60 * 60 * 24);

  Future<void> leaveGroup(String groupId) =>
      _client.rpc<void>('leave_group', params: {'p_group_id': groupId});

  // ---------------------------------------------------------------------------
  // Members (F-94). Role changes, removal and new codes are admin-only; the
  // RPCs raise not_an_admin, last_admin, member_not_found, use_leave_group.
  // ---------------------------------------------------------------------------

  /// The group's members, in join order.
  Future<List<GroupMember>> fetchMembers(String groupId) async {
    final rows = await _client
        .from('group_members')
        .select(
          'role, joined_at, '
          'profiles(id, display_name, locale, avatar_color, avatar_url)',
        )
        .eq('group_id', groupId)
        .order('joined_at');
    return [
      for (final row in rows)
        if (row['profiles'] != null)
          GroupMember(
            profile: Profile.fromJson(row['profiles'] as Map<String, dynamic>),
            role: row['role'] as String,
            joinedAt: DateTime.parse(row['joined_at'] as String).toLocal(),
          ),
    ];
  }

  Future<void> setMemberRole(String groupId, String userId, String role) =>
      _client.rpc<void>(
        'set_member_role',
        params: {'p_group_id': groupId, 'p_user_id': userId, 'p_role': role},
      );

  Future<void> removeMember(String groupId, String userId) => _client.rpc<void>(
    'remove_member',
    params: {'p_group_id': groupId, 'p_user_id': userId},
  );

  /// Replaces the invite code; the old one stops working.
  Future<String> regenerateInviteCode(String groupId) => _client.rpc<String>(
    'regenerate_invite_code',
    params: {'p_group_id': groupId},
  );

  /// Deletes the group for everyone, with its places, polls and menus.
  Future<void> deleteGroup(String groupId) =>
      _client.rpc<void>('delete_group', params: {'p_group_id': groupId});

  /// Makes [heirId] an admin, then leaves: for the group's only admin.
  Future<void> handOverAndLeave(String groupId, String heirId) async {
    await setMemberRole(groupId, heirId, 'admin');
    await leaveGroup(groupId);
  }

  // ---------------------------------------------------------------------------
  // Account deletion (App Store 5.1.1(v)). The `delete-account` Edge Function
  // applies the same rules as leaving: see the account_deletion migration.
  // ---------------------------------------------------------------------------

  /// What deleting the account would mean right now: groups to hand over
  /// first (the user is their only admin and others remain), and groups that
  /// are deleted with the account (nobody else is in them).
  Future<AccountDeletionCheck> checkAccountDeletion() async {
    final mine = await fetchMyGroups();
    if (mine.isEmpty) {
      return const AccountDeletionCheck(handOver: [], deleted: []);
    }
    final counts = await fetchMemberCounts([for (final m in mine) m.group.id]);
    final handOver = <Membership>[];
    final deleted = <Membership>[];
    for (final m in mine) {
      if ((counts[m.group.id] ?? 1) <= 1) {
        deleted.add(m);
      } else if (m.isAdmin) {
        final members = await fetchMembers(m.group.id);
        if (!members.any((x) => x.isAdmin && x.profile.id != myId)) {
          handOver.add(m);
        }
      }
    }
    return AccountDeletionCheck(handOver: handOver, deleted: deleted);
  }

  /// Deletes the signed-in user's account: profile, memberships, votes,
  /// ratings, push tokens, profile photos and the sign-in itself. Throws
  /// [AccountDeletionBlocked] while the user is the only admin of a group
  /// with other members. The caller signs out afterwards.
  Future<void> deleteMyAccount() async {
    try {
      await _client.functions.invoke('delete-account');
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] == 'last_admin') {
        throw AccountDeletionBlocked([
          for (final id in (details['group_ids'] as List? ?? const []))
            id as String,
        ]);
      }
      rethrow;
    }
  }

  // Active group is remembered per device.
  Future<String?> loadActiveGroupId() async =>
      (await SharedPreferences.getInstance()).getString(_activeGroupKey);

  Future<void> saveActiveGroupId(String groupId) async =>
      (await SharedPreferences.getInstance()).setString(
        _activeGroupKey,
        groupId,
      );

  // ---------------------------------------------------------------------------
  // Group settings (admin)
  // ---------------------------------------------------------------------------

  /// What the group settings screen shows: the group's settings row, its
  /// member and admin counts, and how many holiday exceptions lie ahead.
  Future<GroupSettings> fetchGroupSettings(String groupId) async {
    final today = DateTime.now();
    final day =
        '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final group = _client
        .from('groups')
        .select(
          'id, name, invite_code, timezone, workdays, poll_open_time, '
          'menu_reminder_time, poll_close_time, vote_nudge_minutes, '
          'rating_prompt_time, office_lat, office_lng, '
          'bad_weather_feels_like_min, bad_weather_feels_like_max, '
          'bad_weather_precip_mm_h, bad_weather_max_walk_minutes, '
          'max_walk_minutes, max_drive_minutes, auto_polls, '
          'car_seats_enabled, themes_enabled',
        )
        .eq('id', groupId)
        .single();
    final roles = _client
        .from('group_members')
        .select('role')
        .eq('group_id', groupId);
    final overrides = _client
        .from('group_holiday_overrides')
        .select('holiday_date')
        .eq('group_id', groupId)
        .gte('holiday_date', day);
    final roleRows = await roles;
    return GroupSettings.fromJson(
      await group,
      memberCount: roleRows.length,
      adminCount: roleRows.where((r) => r['role'] == 'admin').length,
      holidayExceptions: (await overrides).length,
    );
  }

  /// Turns automatic polls on or off (admins only). Raises `not_an_admin`.
  Future<void> setAutoPolls(String groupId, bool on) => _client.rpc<void>(
    'set_auto_polls',
    params: {'p_group_id': groupId, 'p_on': on},
  );

  /// Turns picking drivers and seats on or off (admins only). Raises
  /// `not_an_admin`.
  Future<void> setCarSeatsEnabled(String groupId, bool on) => _client.rpc<void>(
    'set_car_seats_enabled',
    params: {'p_group_id': groupId, 'p_on': on},
  );

  /// Turns themed days on or off (admins only); a poll already open keeps its
  /// theme. Raises `not_an_admin`.
  Future<void> setThemesEnabled(String groupId, bool on) => _client.rpc<void>(
    'set_themes_enabled',
    params: {'p_group_id': groupId, 'p_on': on},
  );

  /// Sets the user's car: seats including the driver (2, 4, 5 or 7), or null
  /// for no car. Raises `invalid_car_seats`.
  Future<void> setCar(int? seats) =>
      _client.rpc<void>('set_car', params: {'p_seats': seats});

  /// "Bugün arabam yok" for [day] (today). Turning it on while driving that
  /// day takes the car out.
  Future<void> setNoCarToday(DateTime day, bool on) => _client.rpc<void>(
    'set_no_car_today',
    params: {
      'p_date':
          '${day.year.toString().padLeft(4, '0')}-'
          '${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}',
      'p_on': on,
    },
  );

  /// Saves the bad-weather thresholds (admins only). Raises `not_an_admin`
  /// or `invalid_weather_settings`.
  Future<void> updateWeatherSettings(String groupId, WeatherThresholds w) =>
      _client.rpc<void>(
        'update_weather_settings',
        params: {
          'p_group_id': groupId,
          'p_feels_like_min': w.feelsLikeMin,
          'p_feels_like_max': w.feelsLikeMax,
          'p_precip_mm_h': w.precipMmH,
          'p_max_walk_bad': w.maxWalkMinutes,
        },
      );

  /// Saves the walking and driving limits (admins only). Raises
  /// `not_an_admin` or `invalid_travel_settings`.
  Future<void> updateTravelSettings(String groupId, TravelLimits t) =>
      _client.rpc<void>(
        'update_travel_settings',
        params: {
          'p_group_id': groupId,
          'p_max_walk': t.maxWalkMinutes,
          'p_max_drive': t.maxDriveMinutes,
        },
      );

  /// Imported holidays on the group's poll days for the next year, and the
  /// days the group added as closed.
  Future<HolidayCalendar> fetchHolidayCalendar(
    String groupId, {
    required Set<int> workdays,
    DateTime? today,
  }) async {
    final from = today ?? DateTime.now();
    final until = DateTime(from.year + 1, from.month, from.day);
    String key(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    final holidayRows = _client
        .from('holidays')
        .select('holiday_date, name_tr, name_en')
        .gte('holiday_date', key(from))
        .lte('holiday_date', key(until))
        .order('holiday_date');
    final overrideRows = await _client
        .from('group_holiday_overrides')
        .select('holiday_date, is_skipped, note')
        .eq('group_id', groupId)
        .gte('holiday_date', key(from))
        .order('holiday_date');

    final opened = {
      for (final o in overrideRows)
        if (o['is_skipped'] == false)
          DateTime.parse(o['holiday_date'] as String),
    };
    final holidays = <UpcomingHoliday>[];
    for (final h in await holidayRows) {
      final date = DateTime.parse(h['holiday_date'] as String);
      if (!workdays.contains(date.weekday)) continue;
      final nameTr = h['name_tr'] as String?;
      final last = holidays.lastOrNull;
      // The next poll day after the previous entry's last day, same name.
      if (last != null &&
          last.nameTr == nameTr &&
          date.difference(last.dates.last).inDays <= 3 &&
          last.pollOpen == opened.contains(date)) {
        holidays[holidays.length - 1] = UpcomingHoliday(
          dates: [...last.dates, date],
          nameTr: last.nameTr,
          nameEn: last.nameEn,
          pollOpen: last.pollOpen,
        );
        continue;
      }
      holidays.add(
        UpcomingHoliday(
          dates: [date],
          nameTr: nameTr,
          nameEn: h['name_en'] as String?,
          pollOpen: opened.contains(date),
        ),
      );
    }
    return HolidayCalendar(
      holidays: holidays,
      closedDays: [
        for (final o in overrideRows)
          if (o['is_skipped'] == true)
            ClosedDay(
              date: DateTime.parse(o['holiday_date'] as String),
              note: o['note'] as String?,
            ),
      ],
    );
  }

  /// [skipped] true closes a day, false opens the poll on a holiday, null
  /// removes the exception (admins only). Raises `date_in_past`,
  /// `not_a_holiday` or `invalid_note`.
  Future<void> setHolidayOverride(
    String groupId,
    DateTime date, {
    required bool? skipped,
    String? note,
  }) => _client.rpc<void>(
    'set_holiday_override',
    params: {
      'p_group_id': groupId,
      'p_date':
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}',
      'p_skipped': skipped,
      'p_note': note,
    },
  );

  /// Saves the group's name, poll schedule and office (admins only). Raises
  /// `not_an_admin`, `invalid_group_name`, `invalid_schedule` or
  /// `invalid_location`. A poll already open today keeps its times.
  Future<Group> updateGroupSettings(
    String groupId, {
    required String name,
    required GroupSchedule schedule,
    required LatLng? office,
  }) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'update_group_settings',
      params: {
        'p_group_id': groupId,
        'p_name': name,
        ...schedule.toRpcParams(),
        'p_office_lat': office?.latitude,
        'p_office_lng': office?.longitude,
      },
    );
    return Group.fromJson(row);
  }
}

/// A group's editable settings, as the group settings screen shows them.
class GroupSettings {
  const GroupSettings({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.schedule,
    required this.office,
    this.timezone = 'Europe/Istanbul',
    this.voteNudgeMinutes = 10,
    this.ratingPrompt = const TimeOfDay(hour: 13, minute: 30),
    this.weather = const WeatherThresholds(),
    this.travel = const TravelLimits(),
    this.memberCount = 1,
    this.adminCount = 1,
    this.holidayExceptions = 0,
    this.autoPolls = true,
    this.carSeatsEnabled = true,
    this.themesEnabled = true,
  });

  final String id;
  final String name;
  final String inviteCode;
  final GroupSchedule schedule;

  /// Null when the group has no office location yet.
  final LatLng? office;
  final String timezone;

  /// Minutes before closing that non-voters get a reminder.
  final int voteNudgeMinutes;
  final TimeOfDay ratingPrompt;
  final WeatherThresholds weather;
  final TravelLimits travel;
  final int memberCount;
  final int adminCount;

  /// Holiday overrides from today on (extra closed days or un-skipped
  /// holidays).
  final int holidayExceptions;

  /// See [Group.autoPolls].
  final bool autoPolls;

  /// See [Group.carSeatsEnabled].
  final bool carSeatsEnabled;

  /// See [Group.themesEnabled].
  final bool themesEnabled;

  factory GroupSettings.fromJson(
    Map<String, dynamic> json, {
    required int memberCount,
    required int adminCount,
    required int holidayExceptions,
  }) {
    final lat = (json['office_lat'] as num?)?.toDouble();
    final lng = (json['office_lng'] as num?)?.toDouble();
    return GroupSettings(
      id: json['id'] as String,
      name: json['name'] as String,
      inviteCode: json['invite_code'] as String,
      schedule: GroupSchedule(
        workdays:
            (json['workdays'] as List?)?.cast<int>().toSet() ??
            const {1, 2, 3, 4, 5},
        pollOpen:
            Group._time(json['poll_open_time']) ??
            const TimeOfDay(hour: 10, minute: 30),
        menuReminder:
            Group._time(json['menu_reminder_time']) ??
            const TimeOfDay(hour: 10, minute: 45),
        pollClose:
            Group._time(json['poll_close_time']) ??
            const TimeOfDay(hour: 11, minute: 45),
      ),
      office: lat == null || lng == null ? null : LatLng(lat, lng),
      timezone: json['timezone'] as String? ?? 'Europe/Istanbul',
      voteNudgeMinutes: (json['vote_nudge_minutes'] as num?)?.toInt() ?? 10,
      ratingPrompt:
          Group._time(json['rating_prompt_time']) ??
          const TimeOfDay(hour: 13, minute: 30),
      weather: WeatherThresholds(
        feelsLikeMin:
            (json['bad_weather_feels_like_min'] as num?)?.toDouble() ?? 5,
        feelsLikeMax:
            (json['bad_weather_feels_like_max'] as num?)?.toDouble() ?? 35,
        precipMmH: (json['bad_weather_precip_mm_h'] as num?)?.toDouble() ?? 1,
        maxWalkMinutes:
            (json['bad_weather_max_walk_minutes'] as num?)?.toInt() ?? 5,
      ),
      travel: TravelLimits(
        maxWalkMinutes: (json['max_walk_minutes'] as num?)?.toInt() ?? 15,
        maxDriveMinutes: (json['max_drive_minutes'] as num?)?.toInt() ?? 15,
      ),
      memberCount: memberCount,
      adminCount: adminCount,
      holidayExceptions: holidayExceptions,
      autoPolls: json['auto_polls'] as bool? ?? true,
      carSeatsEnabled: json['car_seats_enabled'] as bool? ?? false,
      themesEnabled: json['themes_enabled'] as bool? ?? false,
    );
  }

  GroupSettings copyWith({
    String? name,
    GroupSchedule? schedule,
    LatLng? office,
    WeatherThresholds? weather,
    TravelLimits? travel,
    int? holidayExceptions,
    bool? autoPolls,
    bool? carSeatsEnabled,
    bool? themesEnabled,
  }) => GroupSettings(
    id: id,
    name: name ?? this.name,
    inviteCode: inviteCode,
    schedule: schedule ?? this.schedule,
    office: office ?? this.office,
    timezone: timezone,
    voteNudgeMinutes: voteNudgeMinutes,
    ratingPrompt: ratingPrompt,
    weather: weather ?? this.weather,
    travel: travel ?? this.travel,
    memberCount: memberCount,
    adminCount: adminCount,
    holidayExceptions: holidayExceptions ?? this.holidayExceptions,
    autoPolls: autoPolls ?? this.autoPolls,
    carSeatsEnabled: carSeatsEnabled ?? this.carSeatsEnabled,
    themesEnabled: themesEnabled ?? this.themesEnabled,
  );
}

/// When a day counts as bad weather (F-61, F-92): feels-like outside
/// [feelsLikeMin, feelsLikeMax], at least [precipMmH] of rain, or snow. On
/// such days only places within [maxWalkMinutes] make the list.
class WeatherThresholds {
  const WeatherThresholds({
    this.feelsLikeMin = 5,
    this.feelsLikeMax = 35,
    this.precipMmH = 1,
    this.maxWalkMinutes = 5,
  });

  final double feelsLikeMin;
  final double feelsLikeMax;
  final double precipMmH;
  final int maxWalkMinutes;

  /// Mirrors the server check.
  bool get isValid =>
      feelsLikeMin >= -30 &&
      feelsLikeMin <= 30 &&
      feelsLikeMax >= 15 &&
      feelsLikeMax <= 50 &&
      feelsLikeMin < feelsLikeMax &&
      precipMmH >= 0.1 &&
      precipMmH <= 20 &&
      maxWalkMinutes >= 1 &&
      maxWalkMinutes <= 120;

  WeatherThresholds copyWith({
    double? feelsLikeMin,
    double? feelsLikeMax,
    double? precipMmH,
    int? maxWalkMinutes,
  }) => WeatherThresholds(
    feelsLikeMin: feelsLikeMin ?? this.feelsLikeMin,
    feelsLikeMax: feelsLikeMax ?? this.feelsLikeMax,
    precipMmH: precipMmH ?? this.precipMmH,
    maxWalkMinutes: maxWalkMinutes ?? this.maxWalkMinutes,
  );

  @override
  bool operator ==(Object other) =>
      other is WeatherThresholds &&
      other.feelsLikeMin == feelsLikeMin &&
      other.feelsLikeMax == feelsLikeMax &&
      other.precipMmH == precipMmH &&
      other.maxWalkMinutes == maxWalkMinutes;

  @override
  int get hashCode =>
      Object.hash(feelsLikeMin, feelsLikeMax, precipMmH, maxWalkMinutes);
}

/// How the group gets to places: on foot up to [maxWalkMinutes], by car
/// beyond; places farther than [maxDriveMinutes] by car don't make the list
/// on their own.
class TravelLimits {
  const TravelLimits({this.maxWalkMinutes = 15, this.maxDriveMinutes = 15});

  final int maxWalkMinutes;
  final int maxDriveMinutes;

  /// Mirrors the server check.
  bool get isValid =>
      maxWalkMinutes >= 1 &&
      maxWalkMinutes <= 120 &&
      maxDriveMinutes >= 1 &&
      maxDriveMinutes <= 120;

  TravelLimits copyWith({int? maxWalkMinutes, int? maxDriveMinutes}) =>
      TravelLimits(
        maxWalkMinutes: maxWalkMinutes ?? this.maxWalkMinutes,
        maxDriveMinutes: maxDriveMinutes ?? this.maxDriveMinutes,
      );

  @override
  bool operator ==(Object other) =>
      other is TravelLimits &&
      other.maxWalkMinutes == maxWalkMinutes &&
      other.maxDriveMinutes == maxDriveMinutes;

  @override
  int get hashCode => Object.hash(maxWalkMinutes, maxDriveMinutes);
}

/// An imported public holiday on one of the group's poll days; a holiday
/// spanning several days (Bayram) is one entry.
class UpcomingHoliday {
  const UpcomingHoliday({
    required this.dates,
    this.nameTr,
    this.nameEn,
    this.pollOpen = false,
  });

  final List<DateTime> dates;
  final String? nameTr;
  final String? nameEn;

  /// The group opens the poll anyway (an un-skip override).
  final bool pollOpen;

  String name(String lang) =>
      (lang == 'en' ? nameEn ?? nameTr : nameTr ?? nameEn) ?? '';
}

/// A day the group added as closed.
class ClosedDay {
  const ClosedDay({required this.date, this.note});

  final DateTime date;
  final String? note;
}

/// What the holidays screen shows.
class HolidayCalendar {
  const HolidayCalendar({required this.holidays, required this.closedDays});

  final List<UpcomingHoliday> holidays;
  final List<ClosedDay> closedDays;
}
