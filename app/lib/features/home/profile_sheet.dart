import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_locale.dart';
import '../../core/app_permissions.dart';
import '../../core/app_theme_mode.dart';
import '../../core/avatars.dart';
import '../../core/dev_accounts.dart';
import '../../core/push_notifications.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../auth/dev_account_switcher.dart';
import '../group/group_repository.dart';
import '../settings/group_exit.dart';
import '../settings/group_settings_screen.dart';
import '../settings/members_screen.dart';
import '../settings/notification_prefs.dart';
import '../settings/notification_settings_screen.dart';

/// Profile and settings sheet (design boards 14 admin / 34 member).
///
/// Top half is about the active group: being out today, the invite code,
/// members, places, and admin tools. Bottom half is the user's global
/// profile: name, language, theme, notifications, sign out.
class ProfileSheet extends StatefulWidget {
  const ProfileSheet({
    super.key,
    required this.profile,
    required this.active,
    required this.repository,
    required this.onLeftGroup,
    this.absent,
    this.onSetAbsent,
    this.onForceClose,
    this.onGroupChanged,
    this.onOpenPlaces,
  });

  final Profile profile;
  final Membership active;
  final GroupRepository repository;
  final VoidCallback onLeftGroup;

  /// Whether the user is out today, if already known (otherwise loaded).
  final bool? absent;

  /// Marks the user out or back in; defaults to writing it directly.
  final Future<void> Function(bool absent)? onSetAbsent;

  /// Closes today's poll; null when there is no open poll to close.
  final Future<void> Function()? onForceClose;

  /// After an admin saves group settings; defaults to doing nothing.
  final VoidCallback? onGroupChanged;

  /// Opens the group's places (pushed above the sheet).
  final Future<void> Function()? onOpenPlaces;

  static Future<void> show(
    BuildContext context, {
    required Profile profile,
    required Membership active,
    required GroupRepository repository,
    required VoidCallback onLeftGroup,
    bool? absent,
    Future<void> Function(bool absent)? onSetAbsent,
    Future<void> Function()? onForceClose,
    VoidCallback? onGroupChanged,
    Future<void> Function()? onOpenPlaces,
  }) => showLunchlySheet<void>(
    context,
    builder: (_) => ProfileSheet(
      profile: profile,
      active: active,
      repository: repository,
      onLeftGroup: onLeftGroup,
      absent: absent,
      onSetAbsent: onSetAbsent,
      onForceClose: onForceClose,
      onGroupChanged: onGroupChanged,
      onOpenPlaces: onOpenPlaces,
    ),
  );

  @override
  State<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<ProfileSheet> {
  // Today as a local date. Polls run in Europe/Istanbul; the app assumes the
  // device is there too until per-group timezones are handled in the client.
  final _today = DateTime.now();

  bool? _absent;
  bool _absentBusy = false;
  int? _members;
  int? _places;
  PermissionStatus? _notifications;

  Group get _group => widget.active.group;
  GroupRepository get _repo => widget.repository;

  /// The profile as edited here (the name can change).
  late Profile _profile = widget.profile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Each value fills in on its own; a failure just leaves it blank.
    _absent = widget.absent;
    if (_absent == null) {
      _repo
          .isAbsent(_group.id, _today)
          .then(
            (v) => mounted ? setState(() => _absent = v) : null,
            onError: (_) {},
          );
    }
    _repo
        .fetchMemberCounts([_group.id])
        .then(
          (v) => mounted ? setState(() => _members = v[_group.id]) : null,
          onError: (_) {},
        );
    _repo
        .countPlaces(_group.id)
        .then(
          (v) => mounted ? setState(() => _places = v) : null,
          onError: (_) {},
        );
    _refreshNotifications();
  }

  Future<void> _refreshNotifications() async {
    try {
      final status = await AppPermission.notifications.status();
      if (mounted) setState(() => _notifications = status);
    } catch (_) {}
  }

  void _soon() => showMessage(context, AppLocalizations.of(context).comingSoon);

  Future<void> _openPlaces() async {
    await widget.onOpenPlaces!();
    try {
      final count = await _repo.countPlaces(_group.id);
      if (mounted) setState(() => _places = count);
    } catch (_) {}
  }

  Future<void> _toggleAbsent(bool value) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _absent = value;
      _absentBusy = true;
    });
    try {
      await (widget.onSetAbsent?.call(value) ??
          _repo.setAbsent(_group.id, _today, value));
      if (mounted) {
        showMessage(context, value ? l10n.absentMarked : l10n.absentCleared);
      }
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _absent = !value);
      showError(context, e, st);
    } finally {
      if (mounted) setState(() => _absentBusy = false);
    }
  }

  Future<void> _forceClose() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirm(
      context,
      title: l10n.forceCloseTitle,
      body: l10n.forceCloseBody,
      confirmLabel: l10n.forceCloseConfirm,
    );
    if (!ok || !mounted) return;
    try {
      await widget.onForceClose!();
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: _group.inviteCode));
    if (mounted) {
      showMessage(context, AppLocalizations.of(context).inviteCodeCopied);
    }
  }

  Future<void> _leave() async {
    final left = await leaveGroupFlow(
      context,
      group: _group,
      repository: _repo,
      isAdmin: widget.active.isAdmin,
    );
    if (!left || !mounted) return;
    Navigator.pop(context);
    widget.onLeftGroup();
  }

  /// Closes the sheet and opens the member list in its place.
  void _openMembers() {
    final nav = Navigator.of(context);
    nav.pop();
    MembersScreen.push(
      nav.context,
      group: _group,
      isAdmin: widget.active.isAdmin,
      repository: widget.repository,
      onChanged: widget.onGroupChanged ?? () {},
    );
  }

  Future<void> _editName() async {
    final l10n = AppLocalizations.of(context);
    final name = await showLunchlySheet<String>(
      context,
      builder: (_) => TextEntrySheet(
        label: l10n.displayNameLabel,
        hint: l10n.displayNameHint,
        maxLength: 40,
        initial: _profile.displayName,
      ),
    );
    if (name == null || name == _profile.displayName || !mounted) return;
    try {
      await _repo.saveMyProfile(
        displayName: name,
        locale: Localizations.localeOf(context).languageCode,
        avatarColor: _profile.avatarColor,
      );
      if (!mounted) return;
      setState(
        () => _profile = Profile(
          id: _profile.id,
          displayName: name,
          locale: _profile.locale,
          avatarColor: _profile.avatarColor,
          avatarPath: _profile.avatarPath,
        ),
      );
      showMessage(context, l10n.profileNameSaved);
      widget.onGroupChanged?.call();
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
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

  /// Closes the sheet and opens group settings (board 68) in its place.
  void _openGroupSettings() {
    final nav = Navigator.of(context);
    nav.pop();
    GroupSettingsScreen.push(
      nav.context,
      group: _group,
      repository: widget.repository,
      onChanged: widget.onGroupChanged ?? () {},
      onLeft: widget.onLeftGroup,
      onOpenPlaces: widget.onOpenPlaces,
    );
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

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isAdmin = widget.active.isAdmin;
    final code = _group.inviteCode;
    final notifications = _notifications;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 24),

          // Group-scoped
          Row(
            children: [
              GroupBadge(group: _group, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _group.name,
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
                      isAdmin ? l10n.roleInGroupAdmin : l10n.roleInGroupMember,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.66,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Card(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.absentToday,
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.absentTodayHint,
                              style: TextStyle(
                                color: c.ink3,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _absent ?? false,
                        onChanged: _absent == null || _absentBusy
                            ? null
                            : _toggleAbsent,
                        activeTrackColor: c.accent,
                        activeThumbColor: Colors.white,
                        inactiveTrackColor: c.border2,
                        inactiveThumbColor: Colors.white,
                        trackOutlineColor: const WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _Row(
                label: l10n.inviteCodeLabel,
                onTap: _copyCode,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      code.length > 5
                          ? '${code.substring(0, 5)} ${code.substring(5)}'
                          : code,
                      style: TextStyle(
                        color: c.ink2,
                        fontFamily: 'monospace',
                        fontFamilyFallback: const ['Menlo', 'Courier'],
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.copy, size: 16, color: c.ink3),
                  ],
                ),
              ),
              _Row(
                label: l10n.membersRow,
                value: _members == null ? null : l10n.memberCount(_members!),
                chevron: true,
                onTap: _openMembers,
              ),
              _Row(
                label: l10n.placesRow,
                value: _places == null ? null : l10n.placeCount(_places!),
                chevron: true,
                onTap: widget.onOpenPlaces == null ? _soon : _openPlaces,
              ),
              if (isAdmin) ...[
                _Row(
                  label: l10n.groupSettings,
                  value: l10n.groupSettingsHint,
                  onTap: _openGroupSettings,
                ),
                if (widget.onForceClose != null)
                  _Row(
                    label: l10n.forceClosePoll,
                    value: l10n.forceClosePollHint,
                    labelColor: c.accent,
                    labelBold: true,
                    onTap: _forceClose,
                  ),
              ],
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _leave,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                foregroundColor: c.veto,
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(l10n.leaveGroup),
            ),
          ),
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
                onPressed: _editName,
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
          const SizedBox(height: 12),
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
        ],
      ),
    );
  }
}

/// Rounded surface2 card whose children are separated by inset dividers.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Material(
      color: c.surface2,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 1, thickness: 1, color: c.border),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.onTap,
    this.value,
    this.trailing,
    this.chevron = false,
    this.labelColor,
    this.labelBold = false,
  });

  final String label;
  final VoidCallback onTap;
  final String? value;
  final Widget? trailing;
  final bool chevron;
  final Color? labelColor;
  final bool labelBold;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: labelColor ?? c.ink,
                    fontSize: 16,
                    fontWeight: labelBold ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (value != null)
                Text(
                  value!,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ?trailing,
              if (chevron) ...[
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 20, color: c.ink3),
              ],
            ],
          ),
        ),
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
