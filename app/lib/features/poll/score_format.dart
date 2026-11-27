import '../../l10n/app_localizations.dart';

/// A Step 2 score for display. Vetoes can push it below zero (F-24); negative
/// scores use a real minus sign, which is as wide as a digit.
String scoreText(int score) => score < 0 ? '−${-score}' : '$score';

/// "3 puan" / "−2 puan".
String pointsText(AppLocalizations l10n, int score) =>
    l10n.pointsCount(score).replaceFirst('-', '−');
