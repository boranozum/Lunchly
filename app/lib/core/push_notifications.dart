import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../firebase_options.dart';

/// Push notifications through FCM (F-70 – F-74).
///
/// The server decides what to send and to whom (`push` Edge Function); the
/// app only keeps this device's token registered for the signed-in user and
/// opens the right group when a notification is tapped.
///
/// Android only for now: iOS needs an APNs key first. Until [init] succeeds
/// (and in tests) every method does nothing.
class PushNotifications {
  PushNotifications._();

  static final instance = PushNotifications._();

  bool _ready = false;
  String? _launchGroupId;
  StreamSubscription<String>? _tokenRefresh;
  final _openedGroup = StreamController<String>.broadcast();

  /// Group ids of notifications tapped while the app was running.
  Stream<String> get openedGroup => _openedGroup.stream;

  /// The poll of a tapped "how was lunch?" notification (F-81), until the
  /// Today card opens its rating sheet and clears it.
  final pendingRating = ValueNotifier<int?>(null);

  static Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final messaging = FirebaseMessaging.instance;
      final launch = await messaging.getInitialMessage();
      instance._launchGroupId = _groupOf(launch);
      instance._noteRating(launch);
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        instance._noteRating(message);
        final group = _groupOf(message);
        if (group != null) instance._openedGroup.add(group);
      });
      instance._ready = true;
    } catch (e, st) {
      debugPrint('push init failed: $e\n$st');
    }
  }

  static String? _groupOf(RemoteMessage? message) =>
      switch (message?.data['group_id']) {
        final String id when id.isNotEmpty => id,
        _ => null,
      };

  void _noteRating(RemoteMessage? message) {
    if (message?.data['kind'] != 'rating') return;
    pendingRating.value = int.tryParse('${message?.data['poll_id']}');
  }

  /// The group of the notification that launched the app, once.
  String? takeLaunchGroupId() {
    final id = _launchGroupId;
    _launchGroupId = null;
    return id;
  }

  /// Saves this device's token for the signed-in user, if notifications are
  /// allowed. Safe to call often; it also follows token changes.
  Future<void> register(SupabaseClient client) async {
    if (!_ready) return;
    try {
      if (!(await Permission.notification.status).isGranted) return;
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      if (token == null) return;
      await _save(client, token);
      _tokenRefresh ??= messaging.onTokenRefresh.listen(
        (token) => _save(
          client,
          token,
        ).catchError((Object e) => debugPrint('push token refresh failed: $e')),
      );
    } catch (e) {
      debugPrint('push register failed: $e');
    }
  }

  Future<void> _save(SupabaseClient client, String token) => client.rpc(
    'register_device_token',
    params: {'p_token': token, 'p_platform': 'android'},
  );

  /// Stops notifications to this device for the current user. Call before
  /// signing out, while the session can still delete its own token.
  Future<void> unregister(SupabaseClient client) async {
    if (!_ready) return;
    try {
      await _tokenRefresh?.cancel();
      _tokenRefresh = null;
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await client.from('device_tokens').delete().eq('token', token);
      }
    } catch (e) {
      debugPrint('push unregister failed: $e');
    }
  }
}
