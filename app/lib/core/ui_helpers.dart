import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'crash_reporting.dart';
import 'error_messages.dart';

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
