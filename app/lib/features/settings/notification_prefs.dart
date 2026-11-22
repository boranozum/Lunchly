import 'package:supabase_flutter/supabase_flutter.dart';

/// The notification types a user can turn off (F-74). They apply to all of
/// the user's groups. Stored as `profiles.notify_*`.
enum NotificationType {
  pollOpen('notify_poll_open'),
  menuReminder('notify_menu_reminder'),
  voteNudge('notify_vote_nudge'),
  result('notify_result'),
  rating('notify_rating');

  const NotificationType(this.column);

  final String column;
}

abstract class NotificationPrefsStore {
  Future<Map<NotificationType, bool>> load();

  Future<void> set(NotificationType type, bool on);
}

class SupabaseNotificationPrefs implements NotificationPrefsStore {
  SupabaseNotificationPrefs(this._client);

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  @override
  Future<Map<NotificationType, bool>> load() async {
    final row = await _client
        .from('profiles')
        .select(NotificationType.values.map((t) => t.column).join(', '))
        .eq('id', _uid)
        .single();
    return {
      for (final t in NotificationType.values)
        t: row[t.column] as bool? ?? true,
    };
  }

  @override
  Future<void> set(NotificationType type, bool on) =>
      _client.from('profiles').update({type.column: on}).eq('id', _uid);
}
