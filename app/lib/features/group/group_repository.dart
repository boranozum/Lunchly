import 'dart:typed_data';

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
  const Group({required this.id, required this.name, required this.inviteCode});

  final String id;
  final String name;
  final String inviteCode;

  factory Group.fromJson(Map<String, dynamic> json) => Group(
    id: json['id'] as String,
    name: json['name'] as String,
    inviteCode: json['invite_code'] as String,
  );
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
        .select('role, joined_at, groups(id, name, invite_code)')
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

  Future<Group> createGroup(String name) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'create_group',
      params: {'p_name': name},
    );
    return Group.fromJson(row);
  }

  Future<Group> joinGroup(String inviteCode) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'join_group',
      params: {'p_invite_code': inviteCode},
    );
    return Group.fromJson(row);
  }

  Future<void> leaveGroup(String groupId) =>
      _client.rpc<void>('leave_group', params: {'p_group_id': groupId});

  // Active group is remembered per device.
  Future<String?> loadActiveGroupId() async =>
      (await SharedPreferences.getInstance()).getString(_activeGroupKey);

  Future<void> saveActiveGroupId(String groupId) async =>
      (await SharedPreferences.getInstance()).setString(
        _activeGroupKey,
        groupId,
      );
}
