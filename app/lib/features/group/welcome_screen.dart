import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/app_localizations.dart';
import 'group_actions.dart';
import 'group_repository.dart';

/// Shown when the user belongs to no group yet: create one or join with a code.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.profile,
    required this.repository,
    required this.onGroupSelected,
  });

  final Profile profile;
  final GroupRepository repository;
  final ValueChanged<Group> onGroupSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            tooltip: l10n.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(l10n.homeGreeting(profile.displayName), style: textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(l10n.welcomeSubtitle),
            const SizedBox(height: 32),
            FilledButton.icon(
              icon: const Icon(Icons.group_add),
              label: Text(l10n.createGroup),
              onPressed: () async {
                final group = await GroupActions.create(context, repository);
                if (group != null) onGroupSelected(group);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.login),
              label: Text(l10n.joinGroup),
              onPressed: () async {
                final group = await GroupActions.join(context, repository);
                if (group != null) onGroupSelected(group);
              },
            ),
          ],
        ),
      ),
    );
  }
}
