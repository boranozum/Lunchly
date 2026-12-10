import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import 'poll_repository.dart';
import 'today_controller.dart';
import 'today_view.dart' show hhmmOf;

/// "Who's in?" sheet (design boards 107/108), opened from the header's voters
/// row: who voted for what, who hasn't voted yet and who is out today. Votes
/// are visible to the group (F-26). Updates live while open. Admins can nudge
/// everyone waiting from here (F-27, design boards 131–134).
class PeopleSheet extends StatelessWidget {
  const PeopleSheet({
    super.key,
    required this.controller,
    required this.repository,
    this.isAdmin = false,
  });

  final TodayController controller;
  final GroupRepository repository;
  final bool isAdmin;

  static Future<void> show(
    BuildContext context, {
    required TodayController controller,
    required GroupRepository repository,
    bool isAdmin = false,
  }) => showLunchlySheet<void>(
    context,
    builder: (_) => ListenableBuilder(
      listenable: controller,
      builder: (_, _) => PeopleSheet(
        controller: controller,
        repository: repository,
        isAdmin: isAdmin,
      ),
    ),
  );

  /// The user's own row first, the rest in member order.
  List<Profile> _meFirst(Iterable<Profile> people) => [
    ...people.where((p) => p.id == controller.myId),
    ...people.where((p) => p.id != controller.myId),
  ];

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final snapshot = controller.snapshot;
    if (snapshot == null) return const SizedBox.shrink();

    final voted = [
      for (final choice in Step1Choice.values)
        for (final p in _meFirst(controller.votersFor(choice))) (p, choice),
    ];
    final waiting = _meFirst(
      controller.available.where((m) => !snapshot.votes.containsKey(m.id)),
    );
    final away = _meFirst(controller.absentMembers);
    final watching = _meFirst(controller.watchingMembers);
    final closed = controller.phase == TodayPhase.closed;

    Widget person(Profile p, Widget trailing, {double dim = 1}) {
      final isMe = p.id == controller.myId;
      return _PersonRow(
        profile: p,
        name: isMe ? l10n.you : p.displayName,
        isMe: isMe,
        repository: repository,
        dim: dim,
        trailing: trailing,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 20),
          _Eyebrow(l10n.peopleEyebrow),
          const SizedBox(height: 4),
          Semantics(
            header: true,
            child: Text(
              l10n.peopleTitle,
              style: TextStyle(
                color: c.ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.48,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              l10n.peopleSummary(voted.length, waiting.length, away.length),
              if (watching.isNotEmpty) l10n.watchingCount(watching.length),
            ].join(' · '),
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (voted.isNotEmpty) ...[
            const SizedBox(height: 20),
            _Section(
              heading: l10n.peopleVotedHeading(voted.length),
              children: [
                for (final (p, choice) in voted) person(p, _ChoiceChip(choice)),
              ],
            ),
          ],
          if (waiting.isNotEmpty) ...[
            const SizedBox(height: 20),
            _Section(
              heading: l10n.peopleWaitingHeading(waiting.length),
              children: [
                for (final p in waiting)
                  person(
                    p,
                    Text(
                      p.id == controller.myId
                          ? l10n.peopleYouWaiting
                          : l10n.peopleWaiting,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    dim: 0.35,
                  ),
              ],
            ),
          ],
          if (!closed && snapshot.poll != null)
            _Nudge(
              controller: controller,
              isAdmin: isAdmin,
              waitingOthers: waiting
                  .where((p) => p.id != controller.myId)
                  .length,
            ),
          if (away.isNotEmpty) ...[
            const SizedBox(height: 20),
            _Section(
              heading: l10n.peopleAwayHeading(away.length),
              filled: true,
              children: [
                for (final p in away)
                  person(
                    p,
                    Icon(Icons.event_busy, size: 16, color: c.ink3),
                    dim: 0.5,
                  ),
              ],
            ),
          ],
          if (watching.isNotEmpty) ...[
            const SizedBox(height: 20),
            _Section(
              heading: l10n.peopleWatchingHeading(watching.length),
              filled: true,
              children: [
                for (final p in watching)
                  person(
                    p,
                    Icon(Icons.visibility_outlined, size: 16, color: c.ink3),
                    dim: 0.5,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.peopleWatchingFoot,
              style: TextStyle(
                color: c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            closed ? l10n.peopleFootClosed : l10n.peopleFootOpen,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: LunchlyColors.of(context).ink3,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.88,
    ),
  );
}

/// An eyebrow heading over a bordered list; [filled] draws the list on
/// surface2 instead (the "out today" group).
class _Section extends StatelessWidget {
  const _Section({
    required this.heading,
    required this.children,
    this.filled = false,
  });

  final String heading;
  final List<Widget> children;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: _Eyebrow(heading)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: filled ? c.surface2 : null,
            border: filled ? null : Border.all(color: c.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: c.border,
                  ),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.profile,
    required this.name,
    required this.isMe,
    required this.repository,
    required this.trailing,
    this.dim = 1,
  });

  final Profile profile;
  final String name;
  final bool isMe;
  final GroupRepository repository;
  final Widget trailing;

  /// Avatar opacity: faded for "not voted yet" and "out today".
  final double dim;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Opacity(
                  opacity: dim,
                  child: ProfileAvatar(
                    profile: profile,
                    repository: repository,
                    size: 32,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: dim < 0.5 ? c.ink2 : c.ink,
                    fontSize: 16,
                    fontWeight: isMe ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// "Yemekhane" (neutral) or "Dışarı" (accent), like the Step 1 tiles.
class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip(this.choice);

  final Step1Choice choice;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final outside = choice == Step1Choice.outside;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: outside ? c.accentSoft : c.surface2,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        outside ? l10n.choiceOutside : l10n.choiceCafeteria,
        style: TextStyle(
          color: outside ? c.accentInk : c.ink2,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// F-27: the admin's "Bekleyenleri dürt" button under the waiting list (greyed
/// out until the poll's last minutes), and afterwards, for everyone, who
/// nudged and when. Once per poll.
class _Nudge extends StatefulWidget {
  const _Nudge({
    required this.controller,
    required this.isAdmin,
    required this.waitingOthers,
  });

  final TodayController controller;
  final bool isAdmin;

  /// Members still waiting, not counting me (I'm not nudged by my own tap).
  final int waitingOthers;

  @override
  State<_Nudge> createState() => _NudgeState();
}

class _NudgeState extends State<_Nudge> {
  bool _busy = false;

  Future<void> _nudge(bool ready, int minutes) async {
    final l10n = AppLocalizations.of(context);
    if (!ready) {
      showMessage(context, l10n.nudgeNotYet(minutes));
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final count = await widget.controller.nudgeWaiting();
      if (mounted) showMessage(context, l10n.nudgeSent(count));
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final poll = controller.snapshot!.poll!;

    final nudgedAt = poll.nudgedAt;
    if (nudgedAt != null) {
      final time = hhmmOf(nudgedAt);
      final byMe = poll.nudgedBy == controller.myId;
      final name = controller.memberById(poll.nudgedBy)?.displayName;
      // Someone who has since left the group isn't named.
      final text = byMe
          ? l10n.nudgedByMe(time)
          : (name == null ? null : l10n.nudgedBy(name, time));
      if (text == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(Icons.notifications_none, size: 16, color: c.ink2),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: c.ink2,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!widget.isAdmin || widget.waitingOthers == 0) {
      return const SizedBox.shrink();
    }
    final ready = !controller.clock().isBefore(poll.nudgeOpensAt);
    final minutes = poll.nudgeMinutes;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            enabled: ready,
            child: SizedBox(
              height: 48,
              child: FilledButton.icon(
                // Greyed out but still tappable before the window: the tap
                // says when it opens.
                onPressed: _busy ? null : () => _nudge(ready, minutes),
                style: FilledButton.styleFrom(
                  backgroundColor: ready ? c.accent : c.surface2,
                  foregroundColor: ready ? c.onAccent : c.ink3,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: _busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.onAccent,
                        ),
                      )
                    : const Icon(Icons.notifications_none, size: 18),
                label: Text(l10n.nudgeButton),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ready
                ? l10n.nudgeHintOpen(widget.waitingOthers)
                : l10n.nudgeHintLater(minutes, hhmmOf(poll.nudgeOpensAt)),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
