import 'dart:io' show Platform;

/// Build-time configuration, supplied with `--dart-define-from-file`:
///
///   flutter run --dart-define-from-file=config/prod.json \
///               --dart-define-from-file=config/maps.json    # hosted project
///   (config/local.json instead of prod.json for the local `supabase start`)
///
/// prod/local.json hold only the Supabase URL + publishable key. maps.json
/// holds the CARTO basemaps key; it is git-ignored (template:
/// config/maps.example.json). The key still ships in the app, so lock it to
/// the app ID in the CARTO dashboard. Never put secret or service-role keys
/// in any of these files.
abstract final class Env {
  static const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// CARTO basemaps key for map tiles (`?key=` on every tile URL).
  /// Empty means tiles render as CARTO's "API key required" placeholder.
  static const cartoBasemapsKey = String.fromEnvironment('CARTO_BASEMAPS_KEY');

  /// Supabase URL. On the Android emulator, `127.0.0.1` is the emulator
  /// itself, so the local stack is reached through the host alias `10.0.2.2`.
  static String get supabaseUrl {
    final uri = Uri.parse(_supabaseUrl);
    if (Platform.isAndroid &&
        (uri.host == '127.0.0.1' || uri.host == 'localhost')) {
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
