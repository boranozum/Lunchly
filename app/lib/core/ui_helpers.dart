import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'error_messages.dart';

void showError(BuildContext context, Object error, [StackTrace? stackTrace]) {
  // Keep the raw error in the console; the snackbar only shows a friendly message.
  debugPrint('showError: ${error.runtimeType}: $error');
  if (stackTrace != null) debugPrintStack(stackTrace: stackTrace);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(errorMessage(AppLocalizations.of(context), error))),
  );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Single text-field dialog. Returns the trimmed value, or null if cancelled.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String label,
  required String confirmLabel,
  TextCapitalization capitalization = TextCapitalization.sentences,
  int? maxLength,
}) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final l10n = AppLocalizations.of(context);

  void submit(BuildContext dialogContext) {
    if (formKey.currentState!.validate()) {
      Navigator.of(dialogContext).pop(controller.text.trim());
    }
  }

  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          maxLength: maxLength,
          textCapitalization: capitalization,
          autocorrect: false,
          decoration: InputDecoration(labelText: label),
          validator: (v) => (v?.trim().isEmpty ?? true) ? l10n.fieldRequired : null,
          onFieldSubmitted: (_) => submit(dialogContext),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: () => submit(dialogContext), child: Text(confirmLabel)),
      ],
    ),
  );
  // The controller is not disposed here: the dialog's exit animation may still
  // read it. It holds no native resources, so GC is enough.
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
