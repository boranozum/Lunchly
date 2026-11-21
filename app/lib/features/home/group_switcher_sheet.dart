import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../group/group_setup_flow.dart';

/// What the user picked in the group switcher.
sealed class GroupSwitcherResult {}

class SwitchTo extends GroupSwitcherResult {
  SwitchTo(this.group);
  final Group group;
}

class OpenSetup extends GroupSwitcherResult {
  OpenSetup(this.step);
  final GroupSetupStep step;
}

/// "Your groups" sheet (design board 33): pick the active group, or join /
/// create another one.
class GroupSwitcherSheet extends StatelessWidget {
  const GroupSwitcherSheet({
    super.key,
    required this.memberships,
    required this.active,
    required this.repository,
  });

  final List<Membership> memberships;
  final Membership active;
  final GroupRepository repository;

  static Future<GroupSwitcherResult?> show(
    BuildContext context, {
    required List<Membership> memberships,
    required Membership active,
    required GroupRepository repository,
  }) => showLunchlySheet<GroupSwitcherResult>(
    context,
    builder: (_) => GroupSwitcherSheet(
      memberships: memberships,
      active: active,
      repository: repository,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              l10n.groupsHeading,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.88,
              ),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Map<String, int>>(
            future: repository.fetchMemberCounts(
              memberships.map((m) => m.group.id),
            ),
            builder: (context, snapshot) => Column(
              children: [
                for (final m in memberships) ...[
                  _GroupRow(
                    membership: m,
                    memberCount: snapshot.data?[m.group.id],
                    selected: m.group.id == active.group.id,
                    onTap: () => Navigator.pop(context, SwitchTo(m.group)),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _SheetButton(
                  icon: Icons.key_outlined,
                  label: l10n.joinWithCodeShort,
                  onTap: () =>
                      Navigator.pop(context, OpenSetup(GroupSetupStep.join)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SheetButton(
                  icon: Icons.add,
                  label: l10n.createGroup,
                  onTap: () => Navigator.pop(
                    context,
                    OpenSetup(GroupSetupStep.createName),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.membership,
    required this.memberCount,
    required this.selected,
    required this.onTap,
  });

  final Membership membership;
  final int? memberCount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final role = membership.isAdmin ? l10n.roleAdmin : l10n.roleMember;
    final meta = memberCount == null
        ? role
        : '${l10n.memberCount(memberCount!)} · $role';
    final radius = BorderRadius.circular(20);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.accentSoft : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? c.accent : c.border, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  GroupBadge(group: membership.group, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          membership.group.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.check, size: 16, color: c.onAccent),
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

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
        backgroundColor: c.surface,
        foregroundColor: c.ink,
        side: BorderSide(color: c.border),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
