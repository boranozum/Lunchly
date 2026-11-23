import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Starts Firebase, which backs push notifications and crash reports, on
/// Android and iOS. Returns false where it isn't available or didn't start;
/// both then do nothing.
Future<bool> initFirebase() async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return false;
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    return true;
  } catch (e, st) {
    debugPrint('firebase init failed: $e\n$st');
    return false;
  }
}

/// Crash and error reports through Firebase Crashlytics, from release builds
/// only. Debug and profile runs and tests send nothing, and every method does
/// nothing until [init] has run in a release build.
///
/// Reports carry the account id (never the email) so they can be matched
/// with feedback. Crashlytics keeps them for 90 days (site/privacy.html).
class CrashReporting {
  CrashReporting._();

  static bool _enabled = false;

  /// Sends uncaught errors to Crashlytics. Call right after [initFirebase].
  static Future<void> init() async {
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      // The setting persists on the device, so debug runs turn it off again.
      await crashlytics.setCrashlyticsCollectionEnabled(kReleaseMode);
      if (!kReleaseMode) return;
      // Errors while building, laying out or painting a widget.
      FlutterError.onError = crashlytics.recordFlutterFatalError;
      // Errors no code caught, such as in async callbacks.
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };
      _enabled = true;
    } catch (e, st) {
      debugPrint('crash reporting init failed: $e\n$st');
    }
  }

  /// Links later reports to the signed-in account, or to none.
  static void setUser(String? userId) {
    if (!_enabled) return;
    unawaited(
      FirebaseCrashlytics.instance
          .setUserIdentifier(userId ?? '')
          .catchError((Object e) => debugPrint('crash user failed: $e')),
    );
  }

  /// Records an error the app caught but didn't expect (not fatal).
  static void recordError(Object error, StackTrace? stack) {
    if (!_enabled) return;
    unawaited(
      FirebaseCrashlytics.instance
          .recordError(error, stack)
          .catchError((Object e) => debugPrint('crash record failed: $e')),
    );
  }
}
