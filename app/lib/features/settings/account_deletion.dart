import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import 'group_exit.dart';

/// Deletes the signed-in user's account after asking ("Hesabı sil" in the
/// profile sheet). Same rule as leaving a group: the only admin of a group
/// with other people first hands over admin or deletes the group, through
/// the usual leave flow. Returns true once the account is gone; the caller
/// then signs out.
///
/// [onLeftGroup] runs whenever the user leaves a group on the way.
Future<bool> deleteAccountFlow(
  BuildContext context, {
  required GroupRepository repository,
  VoidCallback? onLeftGroup,
}) async {
  while (true) {
    final AccountDeletionCheck check;
    try {
      check = await repository.checkAccountDeletion();
    } catch (e, st) {
      if (context.mounted) showError(context, e, st);
      return false;
    }
    if (!context.mounted) return false;

    if (check.handOver.isNotEmpty) {
      final picked = await showLunchlySheet<Membership>(
        context,
        builder: (_) => _HandOverSheet(groups: check.handOver),
      );
      if (picked == null || !context.mounted) return false;
      final left = await leaveGroupFlow(
        context,
        group: picked.group,
        repository: repository,
        isAdmin: true,
      );
      if (left) onLeftGroup?.call();
      if (!context.mounted) return false;
      continue; // check again: other groups may still need a new admin
    }

    final outcome = await showLunchlySheet<_Outcome>(
      context,
      builder: (_) => _DeleteAccountSheet(
        soloGroups: [for (final m in check.deleted) m.group.name],
        onDelete: repository.deleteMyAccount,
      ),
    );
    if (outcome == _Outcome.deleted) return true;
    // Someone changed roles in the meantime: show what needs handing over.
    if (outcome == _Outcome.blocked && context.mounted) continue;
    return false;
  }
}

enum _Outcome { deleted, blocked }

/// The groups to hand over before the account can go. Picking one returns
/// its membership.
class _HandOverSheet extends StatelessWidget {
  const _HandOverSheet({required this.groups});

  final List<Membership> groups;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(
            l10n.deleteAccountHandOverTitle,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.deleteAccountHandOverBody,
            style: TextStyle(
              color: c.ink2,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Material(
            color: c.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: c.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < groups.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(groups[i]),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                groups[i].group.name,
                                style: TextStyle(
                                  color: c.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(Icons.chevron_right, size: 20, color: c.ink3),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Last step: what goes and what stays, type the word, red button. Calls
/// [onDelete] itself so it can show progress and errors in place.
class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet({required this.soloGroups, required this.onDelete});

  final List<String> soloGroups;
  final Future<void> Function() onDelete;

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final _typed = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// Case-insensitive, and forgiving about Turkish dotted/dotless i, so
  /// "sil", "SIL" and "SİL" all count.
  static String _norm(String s) => s
      .trim()
      .replaceAll('İ', 'i')
      .replaceAll('I', 'i')
      .replaceAll('ı', 'i')
      .toLowerCase();

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await widget.onDelete();
      if (mounted) Navigator.of(context).pop(_Outcome.deleted);
    } on AccountDeletionBlocked {
      if (mounted) Navigator.of(context).pop(_Outcome.blocked);
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e, st);
    }
  }

  @override
  Widget build(BuildContext context) {
    // No swiping the sheet away while the account is being deleted.
    return PopScope(canPop: !_busy, child: _content(context));
  }

  Widget _content(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final word = l10n.deleteAccountWord;
    final matches = _norm(_typed.text) == _norm(word);
    final bullet = TextStyle(
      color: c.ink2,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.5,
    );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        32 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: c.vetoSoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(Icons.delete_outline, size: 28, color: c.veto),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.deleteAccountTitle,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 16),
          for (final line in [
            l10n.deleteAccountPersonal,
            l10n.deleteAccountShared,
            if (widget.soloGroups.isNotEmpty)
              l10n.deleteAccountSoloGroups(widget.soloGroups.join(', ')),
            l10n.deleteGroupIrreversible,
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: bullet),
                  Expanded(child: Text(line, style: bullet)),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text(
            l10n.deleteAccountTypeWord(word),
            style: TextStyle(
              color: c.ink2,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _typed,
            enabled: !_busy,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: word,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: matches ? c.veto : c.border2,
                  width: 1.5,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: matches ? c.veto : c.ink3,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: matches && !_busy ? _delete : null,
              style: FilledButton.styleFrom(
                backgroundColor: c.veto,
                foregroundColor: c.onVeto,
                disabledBackgroundColor: c.veto.withValues(alpha: 0.5),
                disabledForegroundColor: c.onVeto,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: _busy
                  ? SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: c.onVeto,
                      ),
                    )
                  : Text(l10n.deleteAccountConfirm),
            ),
          ),
        ],
      ),
    );
  }
}
