import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/app_permissions.dart';
import '../../core/error_messages.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import 'group_settings_screen.dart'
    show SettingsRow, SettingsScaffold, SettingsSection;
import 'notification_prefs.dart';
import 'permissions_screen.dart';

/// Per-type notification switches (F-74), from the "Hesap ve bildirimler"
/// board: they apply to all of the user's groups. Shows a notice when the
/// phone itself blocks notifications.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({
    super.key,
    required this.store,
    this.permissionGranted,
    this.onPermissionGranted,
  });

  final NotificationPrefsStore store;

  /// Whether the phone allows notifications; defaults to the real check.
  final Future<bool> Function()? permissionGranted;

  /// Called after the user turned notifications on from here.
  final VoidCallback? onPermissionGranted;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  Map<NotificationType, bool>? _prefs;
  Object? _error;
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    _load();
    _checkPermission();
  }

  Future<void> _load() async {
    try {
      final prefs = await widget.store.load();
      if (mounted) setState(() => _prefs = prefs);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<bool> _isAllowed() async {
    final check = widget.permissionGranted;
    if (check != null) return check();
    return (await AppPermission.notifications.status()).isUsable;
  }

  Future<void> _checkPermission() async {
    final allowed = await _isAllowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _allow() async {
    await ensurePermission(context, AppPermission.notifications);
    await _checkPermission();
    if (_allowed == true) widget.onPermissionGranted?.call();
  }

  Future<void> _openPermissions() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const PermissionsScreen()));
    final wasAllowed = _allowed;
    await _checkPermission();
    if (wasAllowed != true && _allowed == true) {
      widget.onPermissionGranted?.call();
    }
  }

  Future<void> _toggle(NotificationType type, bool on) async {
    final before = _prefs!;
    setState(() => _prefs = {...before, type: on});
    try {
      await widget.store.set(type, on);
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _prefs = before);
      showError(context, e, st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final prefs = _prefs;

    return SettingsScaffold(
      title: l10n.notifSettingsTitle,
      subtitle: l10n.notifSettingsSub,
      body: _error != null
          ? Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Column(
                children: [
                  Text(
                    errorMessage(l10n, _error!),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      setState(() => _error = null);
                      _load();
                    },
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            )
          : prefs == null
          ? const Padding(
              padding: EdgeInsets.only(top: 48),
              child: Center(child: LunchlyLoader(size: 72)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_allowed == false) ...[
                  _BlockedNotice(onAllow: _allow),
                  const SizedBox(height: 24),
                ],
                SettingsSection(
                  title: l10n.notifSection,
                  rows: [
                    for (final type in NotificationType.values)
                      _SwitchRow(
                        label: _label(l10n, type),
                        hint: _hint(l10n, type),
                        on: prefs[type] ?? true,
                        onChanged: (on) => _toggle(type, on),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.notifFoot,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                SettingsSection(
                  title: l10n.notifPhoneSection,
                  rows: [
                    SettingsRow(
                      label: l10n.permissionsTitle,
                      onTap: _openPermissions,
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  static String _label(AppLocalizations l10n, NotificationType type) =>
      switch (type) {
        NotificationType.pollOpen => l10n.notifPollOpen,
        NotificationType.menuReminder => l10n.notifMenuReminder,
        NotificationType.voteNudge => l10n.notifVoteNudge,
        NotificationType.result => l10n.notifResult,
        NotificationType.rating => l10n.notifRating,
      };

  static String _hint(AppLocalizations l10n, NotificationType type) =>
      switch (type) {
        NotificationType.pollOpen => l10n.notifPollOpenHint,
        NotificationType.menuReminder => l10n.notifMenuReminderHint,
        NotificationType.voteNudge => l10n.notifVoteNudgeHint,
        NotificationType.result => l10n.notifResultHint,
        NotificationType.rating => l10n.notifRatingHint,
      };
}

class _BlockedNotice extends StatelessWidget {
  const _BlockedNotice({required this.onAllow});

  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.warnSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.notifications_off_outlined, color: c.warn),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.notifBlockedTitle,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.notifBlockedBody,
                  style: TextStyle(
                    color: c.ink2,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: onAllow,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            child: Text(l10n.notifBlockedAction),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.hint,
    required this.on,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!on),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hint,
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: on,
                  onChanged: onChanged,
                  activeTrackColor: c.accent,
                  inactiveTrackColor: c.border2,
                  thumbColor: const WidgetStatePropertyAll(Colors.white),
                  trackOutlineColor: const WidgetStatePropertyAll(
                    Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
