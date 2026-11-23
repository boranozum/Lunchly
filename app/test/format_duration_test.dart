import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunchly/features/poll/today_view.dart';
import 'package:lunchly/l10n/app_localizations.dart';

void main() {
  final tr = lookupAppLocalizations(const Locale('tr'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('minutes, hours and minutes, and whole hours without "0 dk"', () {
    expect(formatDuration(tr, 45), '45 dk');
    expect(formatDuration(tr, 90), '1 sa 30 dk');
    expect(formatDuration(tr, 60), '1 sa');
    expect(formatDuration(tr, 120), '2 sa');
    expect(formatDuration(en, 60), '1 h');
    expect(formatDuration(en, 61), '1 h 1 min');
  });
}
