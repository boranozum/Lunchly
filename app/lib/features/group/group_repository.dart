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
  });

  final String id;
  final String displayName;
  final String locale;

  /// Palette key, see [AvatarColor].
  final String avatarColor;

  /// Object path in the private `avatars` bucket, or null without a photo.
  final String? avatarPath;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    displayName: json['display_name'] as String,
    locale: json['locale'] as String,
    avatarColor: json['avatar_color'] as String? ?? 'terracotta',
    avatarPath: json['avatar_url'] as String?,
  );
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

/// Profile and group membership calls. Writes go through RPCs (see
/// supabase/migrations/*_multi_group.sql); errors carry snake_case codes.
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
        .select('id, display_name, locale, avatar_color, avatar_url')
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
          'workdays, rating_prompt_time)',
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
  /// `invalid_location` for coordinates out of range.
  Future<Group> createGroup(
    String name, {
    GroupSchedule schedule = const GroupSchedule(),
    LatLng? office,
  }) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'create_group',
      params: {
        'p_name': name,
        ...schedule.toRpcParams(),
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
          'bad_weather_feels_like_min, bad_weather_precip_mm_h',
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
    this.badWeatherFeelsLikeMin = 5,
    this.badWeatherPrecipMmH = 1,
    this.memberCount = 1,
    this.adminCount = 1,
    this.holidayExceptions = 0,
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
  final double badWeatherFeelsLikeMin;
  final double badWeatherPrecipMmH;
  final int memberCount;
  final int adminCount;

  /// Holiday overrides from today on (extra closed days or un-skipped
  /// holidays).
  final int holidayExceptions;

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
      badWeatherFeelsLikeMin:
          (json['bad_weather_feels_like_min'] as num?)?.toDouble() ?? 5,
      badWeatherPrecipMmH:
          (json['bad_weather_precip_mm_h'] as num?)?.toDouble() ?? 1,
      memberCount: memberCount,
      adminCount: adminCount,
      holidayExceptions: holidayExceptions,
    );
  }

  GroupSettings copyWith({
    String? name,
    GroupSchedule? schedule,
    LatLng? office,
  }) => GroupSettings(
    id: id,
    name: name ?? this.name,
    inviteCode: inviteCode,
    schedule: schedule ?? this.schedule,
    office: office ?? this.office,
    timezone: timezone,
    voteNudgeMinutes: voteNudgeMinutes,
    ratingPrompt: ratingPrompt,
    badWeatherFeelsLikeMin: badWeatherFeelsLikeMin,
    badWeatherPrecipMmH: badWeatherPrecipMmH,
    memberCount: memberCount,
    adminCount: adminCount,
    holidayExceptions: holidayExceptions,
  );
}
