import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// This platform's row of `public.app_requirements`.
class AppRequirements {
  const AppRequirements({
    required this.minBuild,
    required this.latestBuild,
    required this.updateUrl,
  });

  final int minBuild;
  final int latestBuild;
  final String updateUrl;
}

/// The installed app: version name and build number.
typedef InstalledApp = ({String version, int build});

/// Checks the installed build against the server's minimum and latest
/// builds: at launch, and again when the app comes back, at most once an
/// hour ([minInterval]). A failed check changes nothing: the app carries on.
class UpdateChecker extends ChangeNotifier {
  UpdateChecker({
    Future<AppRequirements?> Function()? fetch,
    Future<InstalledApp> Function()? installed,
    Future<SharedPreferences> Function()? prefs,
    DateTime Function()? clock,
  }) : _fetch = fetch ?? _fetchFromSupabase,
       _installed = installed ?? _installedFromPlatform,
       _prefs = prefs ?? SharedPreferences.getInstance,
       _clock = clock ?? DateTime.now;

  final Future<AppRequirements?> Function() _fetch;
  final Future<InstalledApp> Function() _installed;
  final Future<SharedPreferences> Function() _prefs;
  final DateTime Function() _clock;

  static const minInterval = Duration(hours: 1);

  /// The latest build whose banner the user closed.
  static const dismissedKey = 'update_banner_dismissed_build';

  AppRequirements? _requirements;
  InstalledApp? _app;
  int _dismissed = 0;
  DateTime? _checkedAt;
  bool _checking = false;

  AppRequirements? get requirements => _requirements;
  InstalledApp? get installedApp => _app;

  /// The installed build is below the minimum: nothing else may open.
  bool get blocked {
    final r = _requirements, app = _app;
    return r != null && app != null && app.build < r.minBuild;
  }

  /// A newer build is out and its banner wasn't closed.
  bool get showBanner {
    final r = _requirements, app = _app;
    return r != null &&
        app != null &&
        !blocked &&
        app.build < r.latestBuild &&
        _dismissed < r.latestBuild;
  }

  static String get platform =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  static Future<AppRequirements?> _fetchFromSupabase() async {
    final rows = await Supabase.instance.client
        .rpc<List<dynamic>>(
          'app_requirements',
          params: {'p_platform': platform},
        )
        .timeout(const Duration(seconds: 8));
    if (rows.isEmpty) return null;
    final row = rows.first as Map<String, dynamic>;
    return AppRequirements(
      minBuild: row['min_build'] as int,
      latestBuild: row['latest_build'] as int,
      updateUrl: row['update_url'] as String,
    );
  }

  static Future<InstalledApp> _installedFromPlatform() async {
    final info = await PackageInfo.fromPlatform();
    return (version: info.version, build: int.tryParse(info.buildNumber) ?? 0);
  }

  /// Asks the server again, unless it was asked less than [minInterval] ago
  /// (or [force]).
  Future<void> check({bool force = false}) async {
    final last = _checkedAt;
    if (_checking) return;
    if (!force && last != null && _clock().difference(last) < minInterval) {
      return;
    }
    _checking = true;
    try {
      _app ??= await _installed();
      _dismissed = (await _prefs()).getInt(dismissedKey) ?? 0;
      final requirements = await _fetch();
      _checkedAt = _clock();
      if (requirements != null) {
        _requirements = requirements;
        notifyListeners();
      }
    } catch (_) {
      // Offline or the server is down: carry on; the next resume tries again.
    } finally {
      _checking = false;
    }
  }

  /// Closes the banner until a newer latest build.
  Future<void> dismissBanner() async {
    final latest = _requirements?.latestBuild;
    if (latest == null) return;
    _dismissed = latest;
    notifyListeners();
    try {
      await (await _prefs()).setInt(dismissedKey, latest);
    } catch (_) {
      // It comes back next launch; harmless.
    }
  }
}
