import 'package:material_ui/material_ui.dart';

import '../../core/dev_accounts.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';

/// Debug builds only: the saved test accounts, with a tap to switch and a row
/// to add another. Renders nothing when [DevAccounts.instance] is null.
class DevAccountSection extends StatelessWidget {
  const DevAccountSection({super.key, this.onLeave});

  /// Called before switching or adding, e.g. to close the sheet it's in.
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final store = DevAccounts.instance;
    if (store == null) return const SizedBox.shrink();
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.devAccountsHeading,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.88,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: c.surface2,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final account in store.accounts)
                  _AccountRow(
                    account: account,
                    current: account.userId == store.currentUserId,
                    enabled: !store.isSwitching,
                    onTap: () => _switch(context, store, account),
                    onForget: () => store.forget(account.userId),
                  ),
                ListTile(
                  minTileHeight: 52,
                  leading: Icon(Icons.person_add_alt, color: c.ink2),
                  title: Text(
                    l10n.devAddAccount,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  enabled: !store.isSwitching,
                  onTap: () {
                    onLeave?.call();
                    store.startAdding();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _switch(
    BuildContext context,
    DevAccounts store,
    DevAccount account,
  ) async {
    if (account.userId == store.currentUserId) return;
    // The app-level messenger: the sheet this sits in (with its own
    // messenger) is closed before the switch finishes.
    final messenger = ScaffoldMessenger.of(
      Navigator.of(context, rootNavigator: true).context,
    );
    final failed = AppLocalizations.of(context).devAccountSwitchFailed;
    onLeave?.call();
    try {
      await store.switchTo(account.userId);
    } catch (e) {
      debugPrint('DevAccounts.switchTo failed: $e');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failed)));
    }
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.current,
    required this.enabled,
    required this.onTap,
    required this.onForget,
  });

  final DevAccount account;
  final bool current;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return ListTile(
      minTileHeight: 52,
      enabled: enabled,
      selected: current,
      leading: Icon(
        current ? Icons.check_circle : Icons.account_circle_outlined,
        color: current ? c.accent : c.ink3,
      ),
      title: Text(
        account.email,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: c.ink,
          fontSize: 14,
          fontWeight: current ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      trailing: current
          ? null
          : IconButton(
              tooltip: l10n.devForgetAccount,
              icon: Icon(Icons.close, size: 18, color: c.ink3),
              onPressed: enabled ? onForget : null,
            ),
      onTap: current ? null : onTap,
    );
  }
}

/// Debug builds only: wraps the sign-in screen with a button that opens the
/// saved accounts and, while adding an account, a button to go back.
class DevSignInOverlay extends StatelessWidget {
  const DevSignInOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final store = DevAccounts.instance;
    if (store == null) return child;
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final adding = store.isAdding;
        final hasOthers = store.accounts.any(
          (a) => a.userId != store.currentUserId,
        );
        if (!adding && !hasOthers) return child!;
        final l10n = AppLocalizations.of(context);
        return Stack(
          children: [
            child!,
            Positioned(
              top: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      if (hasOthers)
                        IconButton.filledTonal(
                          tooltip: l10n.devAccountsHeading,
                          icon: const Icon(Icons.switch_account),
                          onPressed: () => showLunchlySheet<void>(
                            context,
                            builder: (sheetContext) => SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                12,
                                20,
                                32,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SheetHandle(),
                                  const SizedBox(height: 24),
                                  DevAccountSection(
                                    onLeave: () => Navigator.pop(sheetContext),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (adding) ...[
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: l10n.cancel,
                          icon: const Icon(Icons.close),
                          onPressed: store.cancelAdding,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
      child: child,
    );
  }
}
