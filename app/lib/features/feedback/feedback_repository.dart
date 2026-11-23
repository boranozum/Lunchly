import 'dart:io';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum FeedbackKind { bug, idea, other }

/// What's sent along with the message (shown to the user before sending).
class FeedbackContext {
  const FeedbackContext({
    required this.appVersion,
    required this.build,
    required this.platform,
    required this.osVersion,
    required this.device,
  });

  final String appVersion;
  final String build;
  final String platform;
  final String osVersion;
  final String device;

  Map<String, String> toJson(String locale) => {
    'app_version': appVersion,
    'build': build,
    'platform': platform,
    'os_version': osVersion,
    'device': device,
    'locale': locale,
  };

  /// "Pixel 8 · Android 15"
  String get deviceLine => [
    if (device.isNotEmpty) device,
    '${platform == 'ios' ? 'iOS' : 'Android'} $osVersion'.trim(),
  ].join(' · ');
}

/// An image to attach: PNG or JPEG bytes.
class FeedbackImage {
  const FeedbackImage(this.bytes, {required this.extension});

  final Uint8List bytes;

  /// 'png' or 'jpg'.
  final String extension;
}

abstract class FeedbackRepository {
  Future<FeedbackContext> loadContext();

  /// Uploads the screenshot (if any) and records the feedback.
  Future<void> submit({
    required FeedbackKind kind,
    required String message,
    required FeedbackContext context,
    required String locale,
    String? groupId,
    FeedbackImage? screenshot,
  });
}

class SupabaseFeedbackRepository implements FeedbackRepository {
  SupabaseFeedbackRepository(this._client);

  final SupabaseClient _client;

  static const bucket = 'feedback';

  @override
  Future<FeedbackContext> loadContext() async {
    final info = await PackageInfo.fromPlatform();
    var platform = Platform.operatingSystem;
    var os = '';
    var device = '';
    try {
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await plugin.androidInfo;
        os = a.version.release;
        device = '${a.manufacturer} ${a.model}';
      } else if (Platform.isIOS) {
        final i = await plugin.iosInfo;
        os = i.systemVersion;
        device = i.utsname.machine;
      }
    } catch (_) {
      // Context is a nice-to-have; send without it.
    }
    return FeedbackContext(
      appVersion: info.version,
      build: info.buildNumber,
      platform: platform,
      osVersion: os,
      device: device.trim(),
    );
  }

  @override
  Future<void> submit({
    required FeedbackKind kind,
    required String message,
    required FeedbackContext context,
    required String locale,
    String? groupId,
    FeedbackImage? screenshot,
  }) async {
    String? path;
    if (screenshot != null) {
      final uid = _client.auth.currentUser!.id;
      final ext = screenshot.extension;
      path = '$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await _client.storage
          .from(bucket)
          .uploadBinary(
            path,
            screenshot.bytes,
            fileOptions: FileOptions(
              contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
            ),
          );
    }
    try {
      await _client.rpc<dynamic>(
        'submit_feedback',
        params: {
          'p_kind': kind.name,
          'p_message': message,
          'p_group_id': groupId,
          'p_screenshot_path': path,
          'p_context': context.toJson(locale),
        },
      );
    } catch (_) {
      // Don't leave an orphan screenshot behind; a retry uploads it again.
      if (path != null) {
        try {
          await _client.storage.from(bucket).remove([path]);
        } catch (_) {}
      }
      rethrow;
    }
  }
}
