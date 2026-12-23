import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../home/car_sheet.dart';
import '../places/place_widgets.dart';
import '../places/places_repository.dart';
import '../themes/cuisine.dart';
import '../themes/theme_card.dart';
import '../themes/theme_edge.dart';
import '../themes/theme_style.dart';
import 'poll_repository.dart';
import 'score_format.dart';
import 'today_controller.dart';
import 'today_view.dart' show AvatarStack, NotSyncedMark;

/// What the Step 2 buttons do; the home screen handles sheets and toasts.
class Step2Actions {
  const Step2Actions({
    required this.approve,
    required this.superLike,
    required this.veto,
    required this.propose,
  });

  final ValueChanged<Candidate> approve;
  final ValueChanged<Candidate> superLike;
  final ValueChanged<Candidate> veto;
  final VoidCallback propose;
}

/// "2 · Dışarı çıkarsak nereye?" (design board 1): the shortlist with
/// approvals, super-like and veto (a vetoed place stays, -2), and "propose a
/// place".
/// Shown for the whole open poll, whichever side leads Step 1.
class Step2Section extends StatelessWidget {
  const Step2Section({
    super.key,
    required this.controller,
    required this.repository,
    required this.actions,
  });

  final TodayController controller;
  final GroupRepository repository;
  final Step2Actions actions;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final candidates = controller.candidates;
    final standing = controller.standing;
    final mySuper = controller.mySuperLike;
    final myVeto = controller.myVeto;

    final superText = mySuper != null
        ? l10n.superTokenToday
        : controller.superUsedThisWeek
        ? l10n.superTokenWeek
        : myVeto != null
        ? l10n.superTokenTomorrow
        : l10n.superTokenAvailable;
    final vetoText = myVeto != null
        ? l10n.vetoTokenToday
        : controller.vetoUsedThisWeek
        ? l10n.vetoTokenWeek
        : mySuper != null
        ? l10n.vetoTokenTomorrow
        : l10n.vetoTokenAvailable;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.step2Heading,
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.88,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.step2Hint,
          style: TextStyle(
            color: c.ink2,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Token(
              icon: Icons.star_rounded,
              text: superText,
              active: mySuper != null,
              color: c.gold,
              soft: c.goldSoft,
              onColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF1E1503)
                  : Colors.white,
            ),
            _Token(
              icon: Icons.block,
              text: vetoText,
              active: myVeto != null,
              color: c.veto,
              soft: c.vetoSoft,
              onColor: c.onVeto,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (candidates.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              l10n.step2Empty,
              style: TextStyle(
                color: c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ),
        for (final cand in candidates) ...[
          _CandidateCard(
            candidate: cand,
            controller: controller,
            repository: repository,
            leader: cand.place.id == standing.leaderId,
            tied: standing.tied.contains(cand.place.id),
            decidedBy: cand.place.id == standing.leaderId
                ? standing.decidedBy
                : null,
            actions: actions,
          ),
          const SizedBox(height: 12),
        ],
        _Muted(
          muted: controller.isAbsent,
          child: _ProposeButton(
            used: controller.myProposal != null,
            onTap: actions.propose,
          ),
        ),
      ],
    );
  }
}

/// Fades controls that can't be used while I'm out today. Only the controls:
/// the scores and names around them are still there to follow.
class _Muted extends StatelessWidget {
  const _Muted({required this.muted, required this.child});

  final bool muted;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Opacity(opacity: muted ? 0.5 : 1, child: child);
}

class _Token extends StatelessWidget {
  const _Token({
    required this.icon,
    required this.text,
    required this.active,
    required this.color,
    required this.soft,
    required this.onColor,
  });

  final IconData icon;
  final String text;
  final bool active;
  final Color color, soft, onColor;

  @override
  Widget build(BuildContext context) {
    final fg = active ? onColor : color;
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: active ? color : soft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: isLargeText(context) ? 3 : 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Favori", "Rotasyon · 3 hafta önce", "Keşif", "Mehmet önerdi".
String sourceLabel(
  AppLocalizations l10n,
  Candidate cand,
  TodayController controller,
  DateTime now,
) {
  switch (cand.source) {
    case CandidateSource.favourite:
      return l10n.sourceFavourite;
    case CandidateSource.rotation:
      final last = controller.snapshot?.lastVisits[cand.place.id];
      return last == null
          ? l10n.sourceRotation
          : l10n.sourceRotationAgo(lastVisitText(l10n, last, now));
    case CandidateSource.discovery:
      return l10n.sourceDiscovery;
    case CandidateSource.proposal:
      if (cand.proposedBy == controller.myId) return l10n.placeProposedToday;
      final by = controller.memberById(cand.proposedBy);
      return by == null
          ? l10n.sourceDiscovery
          : l10n.sourceProposedBy(by.displayName);
    case CandidateSource.manual:
      final opener = controller.memberById(controller.snapshot?.poll?.openedBy);
      return opener == null
          ? l10n.sourceManual
          : l10n.sourcePickedBy(opener.displayName);
    case CandidateSource.theme:
      return themeLabel(l10n, controller.snapshot?.poll?.theme);
  }
}

/// "Dürüm & kebap · 6 dk yürüme · ₺₺"
String candidateMeta(AppLocalizations l10n, Place p) => [
  if (p.cuisine != null) p.cuisine!,
  ?travelText(l10n, p),
  if (p.priceLevel != null) priceLabel(p.priceLevel!),
].join(' · ');

class _CandidateCard extends StatelessWidget {
  const _CandidateCard({
    required this.candidate,
    required this.controller,
    required this.repository,
    required this.leader,
    required this.tied,
    required this.decidedBy,
    required this.actions,
  });

  final Candidate candidate;
  final TodayController controller;
  final GroupRepository repository;

  /// Ahead of every other place.
  final bool leader;

  /// Level at the top with other places; closing draws one of them.
  final bool tied;

  /// The tie-break rule that put [leader] ahead of a place with its score.
  final TieBreak? decidedBy;
  final Step2Actions actions;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final place = candidate.place;
    final mine = controller.approvedByMe(place.id);
    final sup = controller.mySuperLike == place.id;
    final score = controller.scoreOf(place.id);
    final approvers = controller.approversOf(place.id);
    final superBy = controller.superLikerOf(place.id);
    final vetoers = candidate.vetoedBy;
    final vetoedByMe = controller.myVeto == place.id;
    // Super-likes and vetoes need a connection (weekly limits); offline they
    // look blocked, and tapping says why.
    final starBlocked =
        (controller.superBlock != null || controller.isOffline) && !sup;
    final vetoBlocked =
        (controller.vetoBlock != null || controller.isOffline) && !vetoedByMe;
    final meta = candidateMeta(l10n, place);
    final carShort = leader ? controller.carShortfall : null;
    // The "Tema" option is decorated; its size, place and buttons are the
    // same as the others', so it doesn't look like the right answer.
    final style = candidate.source == CandidateSource.theme
        ? ThemeStyle.forDay(controller.snapshot?.poll?.theme)
        : null;
    final palette = style?.of(context);
    String nameOf(Profile p) =>
        p.id == controller.myId ? l10n.you : p.displayName;
    String vetoerName(String? id) => id == controller.myId
        ? l10n.you
        : controller.memberById(id)?.displayName ?? '—';

    final who = Semantics(
      label: approvers.isEmpty
          ? l10n.noApprovalsYet
          : l10n.approvedByLabel(approvers.map(nameOf).join(', ')),
      excludeSemantics: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: approvers.isEmpty
            ? Text(
                l10n.noApprovalsYet,
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              )
            : _ApproverStack(
                people: approvers,
                superId: superBy?.id,
                repository: repository,
                ring: sup ? c.goldSoft : c.surface,
              ),
      ),
    );
    final buttons = _Muted(
      muted: controller.isAbsent,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _RoundButton(
            tooltip: sup
                ? l10n.superUndoLabel(place.name)
                : l10n.superLabel(place.name),
            selected: sup,
            dimmed: starBlocked,
            border: sup ? c.gold : c.border,
            onTap: () => actions.superLike(candidate),
            child: Icon(
              sup ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 20,
              color: sup ? c.gold : c.ink2,
            ),
          ),
          _RoundButton(
            tooltip: vetoedByMe
                ? l10n.vetoedByYouLabel(place.name)
                : l10n.vetoLabel(place.name),
            selected: vetoedByMe,
            dimmed: vetoBlocked,
            border: vetoedByMe ? c.veto : c.border,
            onTap: () => actions.veto(candidate),
            child: Icon(Icons.block, size: 18, color: c.veto),
          ),
          Semantics(
            button: true,
            toggled: mine,
            label: mine
                ? l10n.approveUndoLabel(place.name)
                : l10n.approveLabel(place.name),
            excludeSemantics: true,
            child: OutlinedButton.icon(
              onPressed: () => actions.approve(candidate),
              icon: Icon(mine ? Icons.check : Icons.add, size: 16),
              label: Text(l10n.approve),
              style: OutlinedButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(96, 44),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: const StadiumBorder(),
                backgroundColor: mine ? c.accent : c.surface,
                foregroundColor: mine ? c.onAccent : c.ink,
                side: BorderSide(
                  color: mine ? c.accent : c.border2,
                  width: 1.5,
                ),
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: sup ? c.goldSoft : c.surface,
        border: Border.all(
          color: sup
              ? c.gold
              : leader || tied
              ? c.accent
              : c.border,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: c.shadows,
      ),
      child: ThemeDecorated(
        style: style,
        small: true,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The whole name, however long: nothing else on this screen
                      // shows it. The badge drops below when it doesn't fit.
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            place.name,
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (leader || tied)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: leader ? c.accent : c.accentSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                leader ? l10n.leaderBadge : l10n.tieBadge,
                                style: TextStyle(
                                  color: leader ? c.onAccent : c.accentInk,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (controller.approvalPending(place.id))
                            const NotSyncedMark(),
                        ],
                      ),
                      if (meta.isNotEmpty) ...[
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
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette?.chipBg ?? c.surface2,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          sourceLabel(
                            l10n,
                            candidate,
                            controller,
                            controller.clock(),
                          ),
                          style: TextStyle(
                            color: palette?.chipFg ?? c.ink2,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (vetoers.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _VetoChip(
                          text: l10n.vetoChip(
                            vetoers.map(vetoerName).join(', '),
                            scoreText(-candidate.vetoPenalty),
                          ),
                        ),
                      ],
                      if (decidedBy case final rule?) ...[
                        const SizedBox(height: 8),
                        Text(
                          switch (rule) {
                            TieBreak.lastVisit => l10n.leadByLastVisit,
                            TieBreak.rating => l10n.leadByRating,
                            TieBreak.superLike => l10n.leadBySuperLike,
                            // Never ahead by a draw while open.
                            TieBreak.random => '',
                          },
                          style: TextStyle(
                            color: c.accentInk,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Large text needs the room for the name.
                if (style != null && !isLargeText(context)) ...[
                  const SizedBox(width: 12),
                  ThemeDish(style: style, width: 52),
                ],
                const SizedBox(width: 12),
                Semantics(
                  container: true,
                  label: pointsText(l10n, score),
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        scoreText(score),
                        style: TextStyle(
                          color: leader || tied ? c.accent : c.ink,
                          fontSize: 24,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.pointsUnit,
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (carShort != null) ...[
              const SizedBox(height: 12),
              _CarWarning(
                going: carShort.going,
                seats: carShort.seats,
                controller: controller,
                repository: repository,
              ),
            ],
            const SizedBox(height: 12),
            if (isLargeText(context)) ...[
              who,
              const SizedBox(height: 12),
              buttons,
            ] else
              Row(
                children: [
                  Expanded(child: who),
                  buttons,
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Approver avatars; the super-liker gets a gold ring.
class _ApproverStack extends StatelessWidget {
  const _ApproverStack({
    required this.people,
    required this.superId,
    required this.repository,
    required this.ring,
  });

  final List<Profile> people;
  final String? superId;
  final GroupRepository repository;
  final Color ring;

  /// Avatar size, its ring, and how much each one overlaps the next (as in
  /// [AvatarStack]).
  static const _size = 20.0, _outer = _size + 4, _overlap = 6.0;

  /// How many circles fit in [width]; past it the last becomes "+N".
  static int _fit(double width) => width.isFinite
      ? math.max(2, ((width - _outer) / (_outer - _overlap)).floor() + 1)
      : 1 << 20;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final c = LunchlyColors.of(context);
      final max = _fit(constraints.maxWidth);
      if (superId == null) {
        return AvatarStack(
          people: people,
          repository: repository,
          size: _size,
          ring: ring,
          max: max,
        );
      }
      // Super-liker first, ringed in gold, then everyone else.
      final superP = people.firstWhere((p) => p.id == superId);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AvatarStack(
            people: [superP],
            repository: repository,
            size: _size,
            ring: c.gold,
          ),
          if (people.length > 1)
            Transform.translate(
              offset: const Offset(-_overlap, 0),
              child: AvatarStack(
                people: [
                  for (final p in people)
                    if (p.id != superId) p,
                ],
                repository: repository,
                size: _size,
                ring: ring,
                max: _fit(constraints.maxWidth - _outer),
              ),
            ),
        ],
      );
    },
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.border,
    required this.onTap,
    required this.child,
    this.selected = false,
    this.dimmed = false,
  });

  final String tooltip;
  final Color border;
  final VoidCallback onTap;
  final Widget child;
  final bool selected;

  /// Not available right now; still tappable, to explain why.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      toggled: selected,
      child: Opacity(
        opacity: dimmed ? 0.35 : 1,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          style: IconButton.styleFrom(
            fixedSize: const Size.square(44),
            backgroundColor: c.surface,
            side: BorderSide(color: border),
          ),
          icon: child,
        ),
      ),
    );
  }
}

/// "Ali veto etti · −2" under a place's source label (F-24).
class _VetoChip extends StatelessWidget {
  const _VetoChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.vetoSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.block, size: 12, color: c.veto),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.veto,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProposeButton extends StatelessWidget {
  const _ProposeButton({required this.used, required this.onTap});

  final bool used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: BorderSide(color: c.border2, width: 1.5),
        foregroundColor: c.ink,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(used ? Icons.check : Icons.add, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: used ? l10n.placeProposalUsed : l10n.proposeButton,
                  ),
                  if (!used)
                    TextSpan(
                      text: ' ${l10n.proposeDaily}',
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              style: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Koltuklar yetmiyor" on the leading place while the poll is open (F-35,
/// design 130): closing like this means cafeteria. "Arabamı ekle" opens
/// Profile › Araba for someone without a car today.
class _CarWarning extends StatelessWidget {
  const _CarWarning({
    required this.going,
    required this.seats,
    required this.controller,
    required this.repository,
  });

  final int going, seats;
  final TodayController controller;
  final GroupRepository repository;

  Future<void> _addCar(BuildContext context) async {
    final me = controller.memberById(controller.myId);
    if (me == null) return;
    final saved = await CarSheet.show(
      context,
      profile: me,
      repository: repository,
      today: controller.clock(),
    );
    if (saved != null) await controller.load();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final me = controller.memberById(controller.myId);
    final canAdd = me != null && !me.hasCarOn(controller.clock());
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.warnSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                Icons.directions_car_outlined,
                size: 18,
                color: c.warn,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.carWarnTitle,
                    style: TextStyle(
                      color: c.warn,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.carWarnBody(going, seats),
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                  if (canAdd) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => _addCar(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: const StadiumBorder(),
                        foregroundColor: c.warn,
                        side: BorderSide(color: c.warn),
                        textStyle: const TextStyle(
                          fontFamily: fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(l10n.carWarnAdd),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
