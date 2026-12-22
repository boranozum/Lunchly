import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'crash_reporting.dart';
import 'error_messages.dart';

/// Text at an accessibility size (about 150% and up). Rows that sit side by
/// side stack from here on, and fixed headers scroll.
bool isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) >= 24;

/// Headings of 32 px and up grow with the text size only this far, as the
/// system's large titles do: further, single words would break across lines.
const headingMaxScale = 1.7;

/// Space to add on each side so content is at most [maxWidth] wide on a
/// tablet; 0 on a phone.
double contentInset(BuildContext context, {double maxWidth = 640}) {
  final extra = MediaQuery.sizeOf(context).width - maxWidth;
  return extra > 0 ? extra / 2 : 0;
}

void showError(BuildContext context, Object error, [StackTrace? stackTrace]) {
  // Keep the raw error in the console; the snackbar only shows a friendly message.
  debugPrint('showError: ${error.runtimeType}: $error');
  if (stackTrace != null) debugPrintStack(stackTrace: stackTrace);
  if (isUnexpectedError(error)) CrashReporting.recordError(error, stackTrace);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(errorMessage(AppLocalizations.of(context), error)),
      ),
    );
}

/// Shows a toast, replacing any toast already showing (like the design, one
/// at a time; a queued toast would show up late, after the moment passed).
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
}) async {
  final l10n = AppLocalizations.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
