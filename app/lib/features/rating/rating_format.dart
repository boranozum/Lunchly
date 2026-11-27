import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

/// The word under a star: Kötü … Harika.
String starLabel(AppLocalizations l10n, int stars) => switch (stars) {
  1 => l10n.ratingStar1,
  2 => l10n.ratingStar2,
  3 => l10n.ratingStar3,
  4 => l10n.ratingStar4,
  _ => l10n.ratingStar5,
};

/// An average star rating with one decimal, in the app's language ("4,2").
String formatStarAverage(AppLocalizations l10n, double average) =>
    NumberFormat('0.0', l10n.localeName).format(average);
