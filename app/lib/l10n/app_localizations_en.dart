// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Lunchly';

  @override
  String get connectionChecking => 'Connecting to server…';

  @override
  String get connectionOk => 'Connected to Supabase';

  @override
  String get connectionFailed => 'Could not connect to Supabase';

  @override
  String connectionTarget(String host) {
    return 'Server: $host';
  }

  @override
  String get retry => 'Try again';
}
