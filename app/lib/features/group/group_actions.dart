import 'package:material_ui/material_ui.dart';

import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import 'group_repository.dart';

/// Create / join flows shared by the welcome screen and the group switcher.
/// Each returns the resulting group, or null if cancelled or failed.
abstract final class GroupActions {
  static Future<Group?> create(BuildContext context, GroupRepository repo) async {
    final l10n = AppLocalizations.of(context);
    final name = await promptText(
      context,
      title: l10n.createGroup,
      label: l10n.groupNameLabel,
      confirmLabel: l10n.create,
      capitalization: TextCapitalization.words,
      maxLength: 60,
    );
    if (name == null || !context.mounted) return null;
    return _run(context, () => repo.createGroup(name));
  }

  static Future<Group?> join(BuildContext context, GroupRepository repo) async {
    final l10n = AppLocalizations.of(context);
    final code = await promptText(
      context,
      title: l10n.joinGroup,
      label: l10n.inviteCodeLabel,
      confirmLabel: l10n.join,
      capitalization: TextCapitalization.characters,
    );
    if (code == null || !context.mounted) return null;
    return _run(context, () => repo.joinGroup(code));
  }

  static Future<Group?> _run(BuildContext context, Future<Group> Function() action) async {
    try {
      return await action();
    } catch (e) {
      if (context.mounted) showError(context, e);
      return null;
    }
  }
}
