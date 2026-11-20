import 'dart:io' show Platform;

/// Build-time configuration, supplied with `--dart-define-from-file`:
///
///   flutter run --dart-define-from-file=config/prod.json   # hosted project
///   flutter run --dart-define-from-file=config/local.json  # local `supabase start`
///
/// Only public values belong here (URL + publishable key). Never put secret or
/// service-role keys in these files.
abstract final class Env {
  static const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Supabase URL. On the Android emulator, `127.0.0.1` is the emulator
  /// itself, so the local stack is reached through the host alias `10.0.2.2`.
  static String get supabaseUrl {
    final uri = Uri.parse(_supabaseUrl);
    if (Platform.isAndroid && (uri.host == '127.0.0.1' || uri.host == 'localhost')) {
      return uri.replace(host: '10.0.2.2').toString();
    }
    return _supabaseUrl;
  }

  static void assertConfigured() {
    if (_supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
      throw StateError(
        'Missing Supabase config. Run with '
        '--dart-define-from-file=config/prod.json (or config/local.json).',
      );
    }
  }
}
