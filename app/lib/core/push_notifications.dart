import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'crash_reporting.dart' show initFirebase;

/// Push notifications through FCM (F-70 – F-74).
///
/// The server decides what to send and to whom (`push` Edge Function); the
/// app only keeps this device registered (by its Firebase Installation ID)
/// for the signed-in user and opens the right group when a notification is
/// tapped.
///
/// Android and iOS (iOS through the APNs key uploaded to Firebase). Until
/// [init] succeeds (and in tests) every method does nothing.
class PushNotifications {
  PushNotifications._();

  static final instance = PushNotifications._();

  bool _ready = false;
  String? _launchGroupId;
  StreamSubscription<String>? _registered;
  String? _fid;
  final _openedGroup = StreamController<String>.broadcast();

  /// Group ids of notifications tapped while the app was running.
  Stream<String> get openedGroup => _openedGroup.stream;

  /// The poll of a tapped "how was lunch?" notification (F-81), until the
  /// Today card opens its rating sheet and clears it.
  final pendingRating = ValueNotifier<int?>(null);

  /// Call after [initFirebase] (main.dart).
  static Future<void> init() async {
    if (_platform == null) return;
    try {
      if (Firebase.apps.isEmpty) return; // Firebase didn't start.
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

  /// The `device_tokens.platform` value for this device, or null where push
  /// isn't supported.
  static String? get _platform => kIsWeb
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => 'android',
          TargetPlatform.iOS => 'ios',
          _ => null,
        };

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

  /// Registers this device with FCM for the signed-in user, if notifications
  /// are allowed. Safe to call often. FCM reports the device's Firebase
  /// Installation ID (FID) on [FirebaseMessaging.onRegistered], now and
  /// whenever it changes, and each one is saved for the push function.
  Future<void> register(SupabaseClient client) async {
    if (!_ready) return;
    try {
      if (!(await Permission.notification.status).isGranted) return;
      final messaging = FirebaseMessaging.instance;
      _registered ??= messaging.onRegistered.listen((fid) {
        _fid = fid;
        _save(
          client,
          fid,
        ).catchError((Object e) => debugPrint('push fid save failed: $e'));
      });
      await messaging.register();
    } catch (e) {
      debugPrint('push register failed: $e');
    }
  }

  Future<void> _save(SupabaseClient client, String fid) => client.rpc(
    'register_device_token',
    params: {'p_token': fid, 'p_platform': _platform},
  );

  /// Stops notifications to this device for the current user. Call before
  /// signing out, while the session can still delete its own row.
  Future<void> unregister(SupabaseClient client) async {
    if (!_ready) return;
    try {
      await _registered?.cancel();
      _registered = null;
      final messaging = FirebaseMessaging.instance;
      // The FID is known once register() has run; otherwise FCM reports it
      // when it unregisters.
      final unregistered = messaging.onUnregistered.first.timeout(
        const Duration(seconds: 10),
      );
      await messaging.unregister();
      final fid = _fid ?? await unregistered;
      _fid = null;
      await client.from('device_tokens').delete().eq('token', fid);
    } catch (e) {
      debugPrint('push unregister failed: $e');
    }
  }
}
