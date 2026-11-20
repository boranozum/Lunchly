import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_actions.dart';
import '../group/group_repository.dart';
import '../settings/permissions_screen.dart';

/// Home of the active group. Placeholder until the daily poll (M3) exists.
/// The app bar title is the group switcher (F-07).
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.profile,
    required this.memberships,
    required this.active,
    required this.repository,
    required this.onGroupSelected,
    required this.onGroupsChanged,
  });

  final Profile profile;
  final List<Membership> memberships;
  final Membership active;
  final GroupRepository repository;
  final ValueChanged<Group> onGroupSelected;
  final VoidCallback onGroupsChanged;

  Future<void> _leave(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirm(
      context,
      title: l10n.leaveGroup,
      body: l10n.leaveGroupConfirm(active.group.name),
      confirmLabel: l10n.leave,
    );
    if (!ok || !context.mounted) return;
    try {
      await repository.leaveGroup(active.group.id);
      onGroupsChanged();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final group = active.group;

    return Scaffold(
      appBar: AppBar(
        title: _GroupSwitcher(
          memberships: memberships,
          active: active,
          onSelected: onGroupSelected,
          onCreate: () async {
            final g = await GroupActions.create(context, repository);
            if (g != null) onGroupSelected(g);
          },
          onJoin: () async {
            final g = await GroupActions.join(context, repository);
            if (g != null) onGroupSelected(g);
          },
        ),
        actions: [
          IconButton(
            tooltip: l10n.permissionsTitle,
            icon: const Icon(Icons.privacy_tip_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PermissionsScreen()),
            ),
          ),
          IconButton(
            tooltip: l10n.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(l10n.homeGreeting(profile.displayName), style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(label: Text(active.isAdmin ? l10n.roleAdmin : l10n.roleMember)),
          ),
          const SizedBox(height: 24),
          Text(l10n.homeComingSoon),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: const Icon(Icons.vpn_key_outlined),
              title: Text(l10n.inviteCodeLabel),
              subtitle: Text(
                group.inviteCode,
                style: textTheme.titleMedium?.copyWith(letterSpacing: 2),
              ),
              trailing: IconButton(
                tooltip: l10n.copy,
                icon: const Icon(Icons.copy),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: group.inviteCode));
                  if (context.mounted) showMessage(context, l10n.copied);
                },
              ),
            ),
          ),
          const SizedBox(height: 32),
          TextButton.icon(
            icon: const Icon(Icons.exit_to_app),
            label: Text(l10n.leaveGroup),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => _leave(context),
          ),
        ],
      ),
    );
  }
}

class _GroupSwitcher extends StatelessWidget {
  const _GroupSwitcher({
    required this.memberships,
    required this.active,
    required this.onSelected,
    required this.onCreate,
    required this.onJoin,
  });

  final List<Membership> memberships;
  final Membership active;
  final ValueChanged<Group> onSelected;
  final VoidCallback onCreate;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      tooltip: l10n.switchGroup,
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        for (final m in memberships)
          PopupMenuItem(
            value: () => onSelected(m.group),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(m.group.id == active.group.id ? Icons.check : Icons.groups_outlined),
              title: Text(m.group.name),
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: onCreate,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.group_add),
            title: Text(l10n.createGroup),
          ),
        ),
        PopupMenuItem(
          value: onJoin,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.login),
            title: Text(l10n.joinGroup),
          ),
        ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(active.group.name, overflow: TextOverflow.ellipsis)),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    );
  }
}
