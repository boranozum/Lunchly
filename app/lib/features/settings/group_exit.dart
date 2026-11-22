import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';

/// Leaves [group] after asking. The only admin of a group with other people
/// first picks someone to hand over to (or deletes the group instead).
/// Returns true once the user is out of the group.
Future<bool> leaveGroupFlow(
  BuildContext context, {
  required Group group,
  required GroupRepository repository,
  required bool isAdmin,
}) async {
  final l10n = AppLocalizations.of(context);
  try {
    if (isAdmin) {
      final members = await repository.fetchMembers(group.id);
      final others = [
        for (final m in members)
          if (m.profile.id != repository.myId) m,
      ];
      if (others.isNotEmpty && !others.any((m) => m.isAdmin)) {
        if (!context.mounted) return false;
        final choice = await showLunchlySheet<Object>(
          context,
          builder: (_) => _HeirSheet(heirs: others, repository: repository),
        );
        if (!context.mounted) return false;
        if (choice is GroupMember) {
          await repository.handOverAndLeave(group.id, choice.profile.id);
          return true;
        }
        if (choice == _deleteInstead) {
          return await deleteGroupFlow(
            context,
            group: group,
            repository: repository,
            memberCount: members.length,
          );
        }
        return false;
      }
    }
    if (!context.mounted) return false;
    final ok = await confirm(
      context,
      title: l10n.leaveGroup,
      body: l10n.leaveGroupConfirm(group.name),
      confirmLabel: l10n.leave,
    );
    if (!ok) return false;
    await repository.leaveGroup(group.id);
    return true;
  } catch (e, st) {
    if (context.mounted) showError(context, e, st);
    return false;
  }
}

/// Deletes [group] for everyone once the admin types its name. Returns true
/// when it's gone.
Future<bool> deleteGroupFlow(
  BuildContext context, {
  required Group group,
  required GroupRepository repository,
  required int memberCount,
}) async {
  final ok = await showLunchlySheet<bool>(
    context,
    builder: (_) => _DeleteSheet(name: group.name, memberCount: memberCount),
  );
  if (ok != true || !context.mounted) return false;
  try {
    await repository.deleteGroup(group.id);
    return true;
  } catch (e, st) {
    if (context.mounted) showError(context, e, st);
    return false;
  }
}

const _deleteInstead = 'delete';

class _HeirSheet extends StatefulWidget {
  const _HeirSheet({required this.heirs, required this.repository});

  final List<GroupMember> heirs;
  final GroupRepository repository;

  @override
  State<_HeirSheet> createState() => _HeirSheetState();
}

class _HeirSheetState extends State<_HeirSheet> {
  GroupMember? _heir;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final heir = _heir;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(
            l10n.leaveHeirTitle,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.leaveHeirBody,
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
                for (var i = 0; i < widget.heirs.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
                  _HeirRow(
                    member: widget.heirs[i],
                    repository: widget.repository,
                    selected: widget.heirs[i] == heir,
                    onTap: () => setState(() => _heir = widget.heirs[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: heir == null
                  ? null
                  : () => Navigator.of(context).pop(heir),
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
              child: Text(
                heir == null
                    ? l10n.leaveHeirPickFirst
                    : l10n.leaveHeirCta(heir.profile.displayName),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_deleteInstead),
            style: TextButton.styleFrom(
              foregroundColor: c.ink2,
              minimumSize: const Size.fromHeight(44),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.leaveOrDelete),
          ),
        ],
      ),
    );
  }
}

class _HeirRow extends StatelessWidget {
  const _HeirRow({
    required this.member,
    required this.repository,
    required this.selected,
    required this.onTap,
  });

  final GroupMember member;
  final GroupRepository repository;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: Material(
        color: selected ? c.accentSoft : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  ProfileAvatar(
                    profile: member.profile,
                    repository: repository,
                    size: 36,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      member.profile.displayName,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? c.accent : c.border2,
                        width: 2,
                      ),
                    ),
                    child: selected
                        ? Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: c.accent,
                              shape: BoxShape.circle,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeleteSheet extends StatefulWidget {
  const _DeleteSheet({required this.name, required this.memberCount});

  final String name;
  final int memberCount;

  @override
  State<_DeleteSheet> createState() => _DeleteSheetState();
}

class _DeleteSheetState extends State<_DeleteSheet> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final matches = _typed.text.trim() == widget.name.trim();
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
            l10n.deleteGroupTitle(widget.name),
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 16),
          for (final line in [
            l10n.deleteGroupMembers(widget.memberCount),
            l10n.deleteGroupData,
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
            l10n.deleteGroupTypeName,
            style: TextStyle(
              color: c.ink2,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _typed,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: widget.name,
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
              onPressed: matches ? () => Navigator.of(context).pop(true) : null,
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
              child: Text(l10n.deleteGroupConfirm),
            ),
          ),
        ],
      ),
    );
  }
}
