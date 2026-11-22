import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/brand.dart';
import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import 'group_settings_screen.dart' show SettingsScaffold;

/// "K7XP4 MNZ3Q": the invite code in two halves, easier to read out.
String spacedInviteCode(String code) =>
    code.length == 10 ? '${code.substring(0, 5)} ${code.substring(5)}' : code;

/// Members and invite code (design: Settings, members). Everyone sees the
/// list and can share the code; admins can change roles, remove people and
/// get a new code (F-94).
class MembersScreen extends StatefulWidget {
  const MembersScreen({
    super.key,
    required this.group,
    required this.isAdmin,
    required this.repository,
    required this.onChanged,
  });

  final Group group;
  final bool isAdmin;
  final GroupRepository repository;

  /// After a new invite code or a change in members.
  final VoidCallback onChanged;

  static Future<void> push(
    BuildContext context, {
    required Group group,
    required bool isAdmin,
    required GroupRepository repository,
    required VoidCallback onChanged,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MembersScreen(
        group: group,
        isAdmin: isAdmin,
        repository: repository,
        onChanged: onChanged,
      ),
    ),
  );

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

enum _MemberAction { toggleAdmin, remove }

class _MembersScreenState extends State<MembersScreen> {
  List<GroupMember>? _members;
  Object? _error;
  late String _code = widget.group.inviteCode;

  GroupRepository get _repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final members = await _repo.fetchMembers(widget.group.id);
      if (mounted) setState(() => _members = members);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _share(BuildContext buttonContext) async {
    final l10n = AppLocalizations.of(context);
    final box = buttonContext.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text: l10n.shareInviteText(widget.group.name, _code),
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> _regenerate() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirm(
      context,
      title: l10n.membersRegenTitle,
      body: l10n.membersRegenBody,
      confirmLabel: l10n.membersRegenConfirm,
    );
    if (!ok || !mounted) return;
    try {
      final code = await _repo.regenerateInviteCode(widget.group.id);
      if (!mounted) return;
      setState(() => _code = code);
      widget.onChanged();
      showMessage(context, l10n.membersRegenDone);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _open(GroupMember member) async {
    final l10n = AppLocalizations.of(context);
    if (member.profile.id == _repo.myId) {
      showMessage(context, l10n.membersSelfHint);
      return;
    }
    if (!widget.isAdmin) return;
    final action = await showLunchlySheet<_MemberAction>(
      context,
      builder: (_) => _MemberSheet(member: member, repository: _repo),
    );
    if (action == null || !mounted) return;
    final name = member.profile.displayName;
    try {
      switch (action) {
        case _MemberAction.toggleAdmin:
          final role = member.isAdmin ? 'member' : 'admin';
          await _repo.setMemberRole(widget.group.id, member.profile.id, role);
          if (!mounted) return;
          showMessage(
            context,
            member.isAdmin
                ? l10n.membersNowMember(name)
                : l10n.membersNowAdmin(name),
          );
        case _MemberAction.remove:
          final ok = await confirm(
            context,
            title: l10n.membersRemoveTitle(name),
            body: l10n.membersRemoveBody,
            confirmLabel: l10n.membersRemoveConfirm,
          );
          if (!ok || !mounted) return;
          await _repo.removeMember(widget.group.id, member.profile.id);
          if (!mounted) return;
          showMessage(context, l10n.membersRemoved(name));
      }
      widget.onChanged();
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final members = _members;
    return SettingsScaffold(
      title: l10n.membersTitle,
      subtitle: widget.group.name,
      body: members == null
          ? Padding(
              padding: const EdgeInsets.only(top: 64),
              child: Center(
                child: _error == null
                    ? const LunchlyLoader(size: 72)
                    : TextButton(onPressed: _load, child: Text(l10n.retry)),
              ),
            )
          : _body(members),
    );
  }

  Widget _body(List<GroupMember> members) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final admins = members.where((m) => m.isAdmin).length;
    final eyebrow = TextStyle(
      color: c.ink3,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.88,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Builder(
          builder: (buttonContext) => Material(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _share(buttonContext),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.inviteCodeCaption,
                            style: eyebrow.copyWith(color: c.accentInk),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            spacedInviteCode(_code),
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.9,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.membersShare,
                        style: TextStyle(
                          color: c.onAccent,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.membersHeader(members.length, admins),
                  style: eyebrow,
                ),
              ),
            ),
            Text(
              l10n.membersLimit,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: c.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: c.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < members.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
                _MemberRow(
                  member: members[i],
                  isMe: members[i].profile.id == _repo.myId,
                  repository: _repo,
                  onTap: () => _open(members[i]),
                ),
              ],
            ],
          ),
        ),
        if (widget.isAdmin) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: _regenerate,
              style: TextButton.styleFrom(
                foregroundColor: c.ink2,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(l10n.membersRegen),
            ),
          ),
        ],
      ],
    );
  }
}

String _joinedLine(BuildContext context, GroupMember member) {
  final l10n = AppLocalizations.of(context);
  return l10n.membersJoined(
    DateFormat('d MMMM y', l10n.localeName).format(member.joinedAt),
  );
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.isMe,
    required this.repository,
    required this.onTap,
  });

  final GroupMember member;
  final bool isMe;
  final GroupRepository repository;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final name = isMe
        ? l10n.membersYou(member.profile.displayName)
        : member.profile.displayName;
    return Semantics(
      label: member.isAdmin ? l10n.membersRowAdmin(name) : name,
      button: true,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                ProfileAvatar(
                  profile: member.profile,
                  repository: repository,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _joinedLine(context, member),
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (member.isAdmin)
                  Container(
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.roleAdmin,
                      style: TextStyle(
                        color: c.ink2,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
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

class _MemberSheet extends StatelessWidget {
  const _MemberSheet({required this.member, required this.repository});

  final GroupMember member;
  final GroupRepository repository;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final role = member.isAdmin ? l10n.roleAdmin : l10n.roleMember;
    Widget action(String label, _MemberAction value, {bool danger = false}) =>
        InkWell(
          onTap: () => Navigator.of(context).pop(value),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              style: TextStyle(
                color: danger ? c.veto : c.ink,
                fontSize: 16,
                fontWeight: danger ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Row(
            children: [
              ProfileAvatar(
                profile: member.profile,
                repository: repository,
                size: 56,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.profile.displayName,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.48,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$role · ${_joinedLine(context, member)}',
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
                action(
                  member.isAdmin
                      ? l10n.membersDropAdmin
                      : l10n.membersMakeAdmin,
                  _MemberAction.toggleAdmin,
                ),
                Divider(height: 1, thickness: 1, color: c.border),
                action(l10n.membersRemove, _MemberAction.remove, danger: true),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.membersRemoveFoot,
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
