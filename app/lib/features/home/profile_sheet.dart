import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_locale.dart';
import '../../core/app_permissions.dart';
import '../../core/app_theme_mode.dart';
import '../../core/avatars.dart';
import '../../core/dev_accounts.dart';
import '../../core/legal_links.dart';
import '../../core/push_notifications.dart';
import '../../core/screen_capture.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../auth/dev_account_switcher.dart';
import '../feedback/feedback_repository.dart';
import '../feedback/feedback_screen.dart';
import '../group/group_repository.dart';
import '../settings/account_deletion.dart';
import '../settings/notification_prefs.dart';
import '../settings/notification_settings_screen.dart';
import '../whats_new/whats_new_sheet.dart';
import 'car_sheet.dart';
import 'edit_profile_sheet.dart';
import 'version_footer.dart';

/// Profile sheet behind the avatar (design board 14): the user's global
/// settings, the same in every group. Profile (photo, color, name), language, theme, notifications,
/// sign out, delete account, privacy policy and support links. Group
/// settings live in the group sheet.
class ProfileSheet extends StatefulWidget {
  const ProfileSheet({
    super.key,
    required this.profile,
    required this.repository,
    this.group,
    this.onProfileChanged,
    this.onAccountDeleted,
  });

  final Profile profile;
  final GroupRepository repository;

  /// The group open behind the sheet; feedback is sent with it.
  final Group? group;

  /// After the user renames themselves, or leaves a group on the way to
  /// deleting the account; defaults to doing nothing.
  final VoidCallback? onProfileChanged;

  /// After the account is deleted and the sheet has closed. Defaults to
  /// unregistering push and signing out locally, which returns the app to
  /// the welcome screen.
  final Future<void> Function()? onAccountDeleted;

  static Future<void> show(
    BuildContext context, {
    required Profile profile,
    required GroupRepository repository,
    Group? group,
    VoidCallback? onProfileChanged,
    Future<void> Function()? onAccountDeleted,
  }) => showLunchlySheet<void>(
    context,
    builder: (_) => ProfileSheet(
      profile: profile,
      repository: repository,
      group: group,
      onProfileChanged: onProfileChanged,
      onAccountDeleted: onAccountDeleted,
    ),
  );

  @override
  State<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<ProfileSheet> {
  PermissionStatus? _notifications;

  GroupRepository get _repo => widget.repository;

  /// The profile as edited here (the name can change).
  late Profile _profile = widget.profile;

  @override
  void initState() {
    super.initState();
    _refreshNotifications();
  }

  Future<void> _refreshNotifications() async {
    try {
      final status = await AppPermission.notifications.status();
      if (mounted) setState(() => _notifications = status);
    } catch (_) {}
  }

  Future<void> _editProfile() async {
    final l10n = AppLocalizations.of(context);
    final updated = await EditProfileSheet.show(
      context,
      profile: _profile,
      repository: _repo,
    );
    if (updated == null || !mounted) return;
    setState(() => _profile = updated);
    showMessage(context, l10n.profileSaved);
    widget.onProfileChanged?.call();
  }

  Future<void> _editCar() async {
    final updated = await CarSheet.show(
      context,
      profile: _profile,
      repository: _repo,
    );
    if (updated == null || !mounted) return;
    setState(() => _profile = updated);
    showMessage(context, AppLocalizations.of(context).profileSaved);
    widget.onProfileChanged?.call();
  }

  Future<void> _setLanguage(String code) async {
    appLocale.value = Locale(code);
    try {
      await _repo.saveMyProfile(
        displayName: _profile.displayName,
        locale: code,
        avatarColor: _profile.avatarColor,
      );
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationSettingsScreen(
          store: SupabaseNotificationPrefs(Supabase.instance.client),
          onPermissionGranted: () =>
              PushNotifications.instance.register(Supabase.instance.client),
        ),
      ),
    );
    await _refreshNotifications();
  }

  /// Closes the sheet, grabs the screen behind it (offered as the
  /// screenshot) and opens the feedback form.
  Future<void> _openFeedback() async {
    final navigator = Navigator.of(context);
    final animation = ModalRoute.of(context)?.animation;
    final name = _profile.displayName;
    final group = widget.group;
    navigator.pop();
    if (animation != null && animation.status != AnimationStatus.dismissed) {
      final closed = Completer<void>();
      void listener(AnimationStatus status) {
        if (status == AnimationStatus.dismissed && !closed.isCompleted) {
          closed.complete();
        }
      }

      animation.addStatusListener(listener);
      await closed.future.timeout(const Duration(seconds: 1), onTimeout: () {});
      animation.removeStatusListener(listener);
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!navigator.mounted) return;
    final screen = await ScreenCapture.grab(navigator.context);
    if (!navigator.mounted) return;
    await FeedbackScreen.push(
      navigator.context,
      repository: SupabaseFeedbackRepository(Supabase.instance.client),
      authorName: name,
      groupId: group?.id,
      groupName: group?.name,
      previousScreen: screen,
    );
  }

  Future<void> _signOut() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirm(
      context,
      title: l10n.signOut,
      body: l10n.signOutConfirmBody,
      confirmLabel: l10n.signOut,
    );
    if (!ok || !mounted) return;
    Navigator.pop(context);
    final client = Supabase.instance.client;
    await PushNotifications.instance.unregister(client);
    await client.auth.signOut();
  }

  Future<void> _deleteAccount() async {
    final deleted = await deleteAccountFlow(
      context,
      repository: _repo,
      onLeftGroup: widget.onProfileChanged,
    );
    if (!deleted || !mounted) return;
    Navigator.pop(context);
    await (widget.onAccountDeleted ?? _signOutDeleted)();
  }

  /// The session's user no longer exists, so sign out on this device only.
  static Future<void> _signOutDeleted() async {
    final client = Supabase.instance.client;
    await PushNotifications.instance.unregister(client);
    await client.auth.signOut(scope: SignOutScope.local);
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final notifications = _notifications;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 24),

          // Global profile
          Semantics(
            header: true,
            child: Text(
              l10n.profileSectionHeading,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.88,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ProfileAvatar(profile: _profile, repository: _repo, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _profile.displayName,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              OutlinedButton(
                onPressed: _editProfile,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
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
                child: Text(l10n.edit),
              ),
            ],
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: _editCar,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.profileCar,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    switch (_profile.carSeats) {
                      null => l10n.profileCarNone,
                      final n when !_profile.hasCarOn(DateTime.now()) =>
                        l10n.profileCarAwayToday(n),
                      final n => l10n.profileCarSeats(n),
                    },
                    style: TextStyle(
                      color: c.ink3,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 20, color: c.ink3),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          _SettingRow(
            label: l10n.language,
            child: PillSegmented(
              label: l10n.language,
              minOptionWidth: 56,
              options: const [('tr', 'TR'), ('en', 'EN')],
              selected: Localizations.localeOf(context).languageCode == 'en'
                  ? 'en'
                  : 'tr',
              onSelected: _setLanguage,
            ),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: appThemeMode,
            builder: (context, _) => _SettingRow(
              label: l10n.theme,
              child: PillSegmented(
                label: l10n.theme,
                minOptionWidth: 56,
                options: [
                  (ThemeMode.system.name, l10n.themeSystem),
                  (ThemeMode.light.name, l10n.themeLight),
                  (ThemeMode.dark.name, l10n.themeDark),
                ],
                selected: appThemeMode.value.name,
                onSelected: (name) =>
                    setThemeMode(ThemeMode.values.byName(name)),
              ),
            ),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: _openNotifications,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.permissionNotifications,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (notifications != null)
                    Text(
                      notifications.isGranted
                          ? l10n.permissionOn
                          : l10n.permissionOff,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 20, color: c.ink3),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: _openFeedback,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.feedbackRow,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.feedbackRowHint,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 20, color: c.ink3),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: () => WhatsNewScreen.push(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.whatsNewTitle,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.whatsNewRowHint,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 20, color: c.ink3),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (DevAccounts.instance != null) ...[
            DevAccountSection(onLeave: () => Navigator.pop(context)),
            const SizedBox(height: 24),
          ],
          TextButton(
            onPressed: _signOut,
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              foregroundColor: c.ink3,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.signOut),
          ),
          _DeleteAccountRow(onTap: _deleteAccount),
          const SizedBox(height: 8),
          const LegalLinks(),
          VersionFooter(onTap: () => WhatsNewScreen.push(context)),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: c.ink,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// "Hesabı sil" with its hint (design board 77, HESAP), in the danger colour.
class _DeleteAccountRow extends StatelessWidget {
  const _DeleteAccountRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  l10n.deleteAccount,
                  style: TextStyle(
                    color: c.veto,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.deleteAccountHint,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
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
