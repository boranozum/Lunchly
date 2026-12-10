import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../group/group_setup_flow.dart';
import '../settings/group_exit.dart';
import '../settings/group_settings_screen.dart';
import '../settings/members_screen.dart';

/// What the user picked in the group sheet.
sealed class GroupSheetResult {}

/// Make [group] the active group, then show its settings again.
class SwitchTo extends GroupSheetResult {
  SwitchTo(this.group);
  final Group group;
}

/// Join or create another group.
class OpenSetup extends GroupSheetResult {
  OpenSetup(this.step);
  final GroupSetupStep step;
}

/// The sheet behind the group name in the header (design boards 33 admin,
/// 34 member, 88 picker).
///
/// It opens on the active group: a selector row, then the group's settings
/// (out today, invite code, members, places, admin tools, leave). Tapping
/// the selector swaps in the list of the user's groups, with join / create.
class GroupSheet extends StatefulWidget {
  const GroupSheet({
    super.key,
    required this.memberships,
    required this.active,
    required this.repository,
    required this.onLeftGroup,
    this.status,
    this.onSetAbsent,
    this.onSetWatcher,
    this.onForceClose,
    this.onGroupChanged,
    this.onOpenPlaces,
  });

  final List<Membership> memberships;
  final Membership active;
  final GroupRepository repository;
  final VoidCallback onLeftGroup;

  /// The user's day in this group, if already known (otherwise loaded).
  final DayStatus? status;

  /// Marks the user out or back in (a watcher: joined today); defaults to
  /// writing it directly.
  final Future<void> Function(bool absent)? onSetAbsent;

  /// Turns "Genelde katılmıyorum" on or off; defaults to calling the RPC.
  final Future<void> Function(bool on)? onSetWatcher;

  /// Closes today's poll; null when there is no open poll to close.
  final Future<void> Function()? onForceClose;

  /// After an admin saves group settings; defaults to doing nothing.
  final VoidCallback? onGroupChanged;

  /// Opens the group's places (pushed above the sheet).
  final Future<void> Function()? onOpenPlaces;

  static Future<GroupSheetResult?> show(
    BuildContext context, {
    required List<Membership> memberships,
    required Membership active,
    required GroupRepository repository,
    required VoidCallback onLeftGroup,
    DayStatus? status,
    Future<void> Function(bool absent)? onSetAbsent,
    Future<void> Function(bool on)? onSetWatcher,
    Future<void> Function()? onForceClose,
    VoidCallback? onGroupChanged,
    Future<void> Function()? onOpenPlaces,
  }) => showLunchlySheet<GroupSheetResult>(
    context,
    builder: (_) => GroupSheet(
      memberships: memberships,
      active: active,
      repository: repository,
      onLeftGroup: onLeftGroup,
      status: status,
      onSetAbsent: onSetAbsent,
      onSetWatcher: onSetWatcher,
      onForceClose: onForceClose,
      onGroupChanged: onGroupChanged,
      onOpenPlaces: onOpenPlaces,
    ),
  );

  @override
  State<GroupSheet> createState() => _GroupSheetState();
}

class _GroupSheetState extends State<GroupSheet> {
  // Today as a local date. Polls run in Europe/Istanbul; the app assumes the
  // device is there too until per-group timezones are handled in the client.
  final _today = DateTime.now();

  bool _picking = false;
  DayStatus? _status;
  bool _statusBusy = false;
  Map<String, int>? _memberCounts;
  int? _places;

  Group get _group => widget.active.group;
  GroupRepository get _repo => widget.repository;
  int? get _members => _memberCounts?[_group.id];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    // Each value fills in on its own; a failure just leaves it blank.
    _status = widget.status;
    if (_status == null) {
      _repo
          .fetchDayStatus(_group.id, _today)
          .then(
            (v) => mounted ? setState(() => _status = v) : null,
            onError: (_) {},
          );
    }
    _repo
        .fetchMemberCounts(widget.memberships.map((m) => m.group.id))
        .then(
          (v) => mounted ? setState(() => _memberCounts = v) : null,
          onError: (_) {},
        );
    _repo
        .countPlaces(_group.id)
        .then(
          (v) => mounted ? setState(() => _places = v) : null,
          onError: (_) {},
        );
  }

  void _soon() => showMessage(context, AppLocalizations.of(context).comingSoon);

  void _pick(Membership m) {
    if (m.group.id == _group.id) {
      setState(() => _picking = false);
    } else {
      Navigator.pop(context, SwitchTo(m.group));
    }
  }

  Future<void> _openPlaces() async {
    await widget.onOpenPlaces!();
    try {
      final count = await _repo.countPlaces(_group.id);
      if (mounted) setState(() => _places = count);
    } catch (_) {}
  }

  /// The today row: "Bugün katılmıyorum" ([absent] true = out), or for a
  /// watcher "Bugün katılıyorum" (the caller passes the inverted value).
  Future<void> _toggleAbsent(bool absent) async {
    final l10n = AppLocalizations.of(context);
    final before = _status!;
    setState(() {
      _status = before.copyWith(
        absent: absent,
        joined: before.watcher ? !absent : before.joined,
      );
      _statusBusy = true;
    });
    try {
      await (widget.onSetAbsent?.call(absent) ??
          (!absent && before.watcher
              ? _repo.joinDay(_group.id, _today)
              : _repo.setAbsent(_group.id, _today, absent)));
      if (mounted) {
        showMessage(
          context,
          absent
              ? l10n.absentMarked
              : before.watcher
              ? l10n.watcherJoinedToast
              : l10n.absentCleared,
        );
      }
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _status = before);
      showError(context, e, st);
    } finally {
      if (mounted) setState(() => _statusBusy = false);
    }
  }

  /// "Genelde katılmıyorum" (design frame 153).
  Future<void> _toggleWatcher(bool on) async {
    final l10n = AppLocalizations.of(context);
    final before = _status!;
    setState(() {
      _status = before.copyWith(watcher: on, joined: on && before.joined);
      _statusBusy = true;
    });
    try {
      await (widget.onSetWatcher?.call(on) ??
          _repo.setAwayByDefault(_group.id, on));
      // Turning it on after voting keeps today joined: ask what stuck.
      final status = await _repo
          .fetchDayStatus(_group.id, _today)
          .then<DayStatus?>((v) => v, onError: (_) => null);
      if (!mounted) return;
      if (status != null) setState(() => _status = status);
      showMessage(
        context,
        !on
            ? l10n.awayByDefaultOffToast
            : (status?.joined ?? false)
            ? l10n.awayByDefaultOnVotedToast
            : l10n.awayByDefaultOnToast,
      );
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _status = before);
      showError(context, e, st);
    } finally {
      if (mounted) setState(() => _statusBusy = false);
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

  String _meta(AppLocalizations l10n, Membership m) {
    final role = m.isAdmin ? l10n.roleAdmin : l10n.roleMember;
    final count = _memberCounts?[m.group.id];
    return count == null ? role : '${l10n.memberCount(count)} · $role';
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 24),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _picking ? _buildPicker(context) : _buildSettings(context),
          ),
        ],
      ),
    );
  }

  /// Board 88: the user's groups, plus join / create.
  Widget _buildPicker(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('picker'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Transform.translate(
          offset: const Offset(-10, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => setState(() => _picking = false),
                icon: Icon(Icons.chevron_left, size: 26, color: c.ink),
              ),
              const SizedBox(width: 4),
              Semantics(
                header: true,
                child: Text(
                  l10n.groupPickerTitle,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final m in widget.memberships) ...[
          _GroupRow(
            membership: m,
            meta: _meta(l10n, m),
            selected: m.group.id == _group.id,
            onTap: () => _pick(m),
          ),
          const SizedBox(height: 8),
        ],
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
        const SizedBox(height: 8),
      ],
    );
  }

  /// Boards 33/34: the selector, then the active group's settings.
  Widget _buildSettings(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isAdmin = widget.active.isAdmin;
    final code = _group.inviteCode;
    final status = _status;
    final watcher = status?.watcher ?? false;
    final busy = status == null || _statusBusy;

    return Column(
      key: const ValueKey('settings'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GroupSelector(
          membership: widget.active,
          meta: _meta(l10n, widget.active),
          onTap: () => setState(() => _picking = true),
        ),
        const SizedBox(height: 24),
        _Card(
          children: [
            if (watcher)
              _SwitchRow(
                title: l10n.joiningToday,
                hint: l10n.joiningTodayHint,
                value: !(status?.out ?? true),
                onChanged: busy ? null : (v) => _toggleAbsent(!v),
              )
            else
              _SwitchRow(
                title: l10n.absentToday,
                hint: l10n.absentTodayHint,
                value: status?.absent ?? false,
                onChanged: busy ? null : _toggleAbsent,
              ),
            _SwitchRow(
              title: l10n.awayByDefault,
              hint: watcher
                  ? l10n.awayByDefaultHintOn
                  : l10n.awayByDefaultHintOff,
              value: watcher,
              onChanged: busy ? null : _toggleWatcher,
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
      ],
    );
  }
}

/// The active group as one row with a ▾; tapping it opens the group list.
class _GroupSelector extends StatelessWidget {
  const _GroupSelector({
    required this.membership,
    required this.meta,
    required this.onTap,
  });

  final Membership membership;
  final String meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final group = membership.group;
    return Semantics(
      button: true,
      label: l10n.groupSelectorLabel(group.name, meta),
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.border, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
              child: Row(
                children: [
                  GroupBadge(group: group, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.name,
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
                  const SizedBox(width: 8),
                  Icon(Icons.keyboard_arrow_down, size: 22, color: c.ink3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.membership,
    required this.meta,
    required this.selected,
    required this.onTap,
  });

  final Membership membership;
  final String meta;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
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

/// Rounded surface2 card whose children are separated by inset dividers.
/// A titled switch row with a small hint under the title.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String hint;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hint,
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: value,
                  onChanged: onChanged,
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
      ),
    );
  }
}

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
