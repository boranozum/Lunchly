// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Lunchly';

  @override
  String get connectionChecking => 'Sunucuya bağlanılıyor…';

  @override
  String get connectionOk => 'Supabase bağlantısı başarılı';

  @override
  String get connectionFailed => 'Supabase\'e bağlanılamadı';

  @override
  String connectionTarget(String host) {
    return 'Sunucu: $host';
  }

  @override
  String get retry => 'Tekrar dene';
}
