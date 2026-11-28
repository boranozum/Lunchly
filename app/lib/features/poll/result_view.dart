import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../places/place_widgets.dart';
import '../places/places_repository.dart' show TravelMode;
import 'cars_view.dart';
import 'poll_repository.dart';
import 'score_format.dart';
import 'step2_view.dart' show sourceLabel;
import 'today_controller.dart';
import 'today_view.dart' show AvatarStack, hhmmOf;
import 'weather_view.dart';

/// What a closed poll decided, worked out from the snapshot.
class PollResult {
  PollResult(this.controller) {
    final snapshot = controller.snapshot!;
    poll = snapshot.poll!;
    caf = controller.votersFor(Step1Choice.cafeteria).length;
    out = controller.votersFor(Step1Choice.outside).length;
    step1Tie = caf == out && caf > 0;
    step1Winner = caf > out
        ? Step1Choice.cafeteria
        : out > caf
        ? Step1Choice.outside
        : poll.isBadWeather
        ? Step1Choice.cafeteria
        : Step1Choice.outside;
    winner = snapshot.candidates
        .where((c) => c.place.id == poll.winnerPlaceId)
        .firstOrNull;
    carPlace = poll.notEnoughCars
        ? snapshot.candidates
              .where((c) => c.place.id == poll.fallbackPlaceId)
              .firstOrNull
        : null;
    // Vetoed places are ranked like the rest; a veto only lowers the score.
    rows = [...snapshot.candidates]
      ..sort((a, b) => score(b).compareTo(score(a)));
    final w = winner;
    tiedWith = w == null || poll.tieBreak == null
        ? const []
        : [
            for (final c in rows)
              if (c != w && score(c) == score(w)) c,
          ];
  }

  final TodayController controller;
  late final Poll poll;
  late final int caf, out;
  late final bool step1Tie;
  late final Step1Choice step1Winner;
  late final Candidate? winner;

  /// The place that won before there weren't enough cars.
  late final Candidate? carPlace;

  /// Step 2 rows for the breakdown, best score first.
  late final List<Candidate> rows;

  /// The other places with the winner's score, when a tie-break decided.
  late final List<Candidate> tiedWith;

  int score(Candidate c) => controller.scoreOf(c.place.id);

  PollOutcome get outcome => poll.outcome ?? PollOutcome.noDecision;

  /// Outside won Step 1 but there was nowhere to go.
  bool get fellBack =>
      outcome == PollOutcome.cafeteria &&
      step1Winner == Step1Choice.outside &&
      !poll.notEnoughCars;

  /// A place won, but the cars couldn't seat everyone going (F-35).
  bool get carFallback => poll.notEnoughCars;
}

/// The closed poll (design: Result): the winner, notices about tie-breaks,
/// an early close or the cafeteria fallback, and how it was decided.
class ResultView extends StatelessWidget {
  const ResultView({
    super.key,
    required this.controller,
    required this.repository,
    this.isAdmin = false,
    this.onOpenTransport,
  });

  final TodayController controller;
  final GroupRepository repository;

  /// Admins can press "Yola çıkıyoruz" too.
  final bool isAdmin;

  /// Opens group settings › Ulaşım; set for admins only.
  final VoidCallback? onOpenTransport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final r = PollResult(controller);
    final notices = _notices(context, r);
    // A driving day and the not-enough-cars cafeteria use the compact hero
    // and leave out the breakdown (design 119, 121).
    final carDay = r.outcome == PollOutcome.outside && controller.isCarDay;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (r.outcome) {
          PollOutcome.outside when carDay => CarDayHero(controller: controller),
          PollOutcome.cafeteria when r.carFallback => CompactHero(
            icon: Icons.restaurant,
            eyebrow: l10n.resultCafEyebrow,
            title: l10n.choiceCafeteria,
            sub: l10n.carFallbackTitle,
          ),
          PollOutcome.outside when r.winner != null => _OutsideHero(
            result: r,
            repository: repository,
          ),
          PollOutcome.noDecision => _NoDecisionHero(controller: controller),
          _ => _CafeteriaHero(
            fellBack: r.fellBack,
            carFallback: r.carFallback,
            weather: r.poll.weather,
          ),
        },
        if (onOpenTransport != null &&
            r.outcome == PollOutcome.outside &&
            r.winner?.place.travelMode == TravelMode.drive &&
            !controller.group.carSeatsEnabled) ...[
          const SizedBox(height: 16),
          CarsOffTip(
            groupId: controller.group.id,
            day: r.poll.closesAt,
            onOpen: onOpenTransport!,
          ),
        ],
        for (final n in notices) ...[const SizedBox(height: 16), n],
        if (carDay) ...[
          const SizedBox(height: 12),
          CarsSection(
            controller: controller,
            repository: repository,
            isAdmin: isAdmin,
          ),
        ],
        if (r.outcome != PollOutcome.noDecision &&
            !carDay &&
            !r.carFallback) ...[
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(
              l10n.breakdownHeading,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.88,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _Step1Breakdown(result: r, repository: repository),
          const SizedBox(height: 16),
          _Step2Breakdown(result: r),
        ],
      ],
    );
  }

  List<Widget> _notices(BuildContext context, PollResult r) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final poll = r.poll;
    return [
      if (poll.closeReason == CloseReason.forced)
        _Notice(
          title: l10n.noticeForcedTitle,
          body: poll.closedBy == controller.myId
              ? l10n.noticeForcedBodyYou(hhmmOf(poll.closedAt ?? poll.closesAt))
              : l10n.noticeForcedBody(
                  controller.memberById(poll.closedBy)?.displayName ?? '—',
                  hhmmOf(poll.closedAt ?? poll.closesAt),
                ),
          bg: c.surface2,
          fg: c.ink,
        ),
      if (r.carFallback)
        _Notice(
          title: l10n.carFallbackTitle,
          body:
              r.carPlace != null &&
                  poll.fallbackGoing != null &&
                  poll.fallbackSeats != null
              ? l10n.carFallbackBody(
                  r.carPlace!.place.name,
                  poll.fallbackGoing!,
                  poll.fallbackSeats!,
                )
              : l10n.carFallbackBodyShort,
          bg: c.warnSoft,
          fg: c.warn,
        )
      else if (r.fellBack)
        _Notice(
          title: l10n.noticeFallbackTitle,
          body: l10n.noticeFallbackBody,
          bg: c.warnSoft,
          fg: c.warn,
        )
      else if (r.step1Tie && r.outcome != PollOutcome.noDecision)
        _Notice(
          title: l10n.noticeTieTitle(r.caf, r.out),
          body: poll.isBadWeather
              ? l10n.noticeTieBadWeather
              : l10n.noticeTieGoodWeather,
          bg: poll.isBadWeather ? c.warnSoft : c.accentSoft,
          fg: poll.isBadWeather ? c.warn : c.accentInk,
        ),
      if (r.outcome == PollOutcome.outside &&
          r.tiedWith.isNotEmpty &&
          poll.tieBreak != null)
        _Notice(
          title: l10n.noticeTieTitle(
            r.score(r.winner!),
            r.score(r.tiedWith.first),
          ),
          body: _tieBody(
            l10n,
            poll.tieBreak!,
            r.tiedWith.map((c) => c.place.name).join(', '),
          ),
          bg: c.accentSoft,
          fg: c.accentInk,
        ),
    ];
  }

  static String _tieBody(AppLocalizations l10n, TieBreak rule, String other) =>
      switch (rule) {
        TieBreak.lastVisit => l10n.noticePlaceTieLongest(other),
        TieBreak.rating => l10n.noticePlaceTieRating(other),
        TieBreak.superLike => l10n.noticePlaceTieSuper(other),
        TieBreak.random => l10n.noticePlaceTieRandom(other),
      };
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.icon,
    required this.eyebrow,
    required this.children,
  });

  final IconData icon;
  final String eyebrow;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(28),
        boxShadow: c.shadows,
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -80,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      c.accent.withValues(alpha: 0.16),
                      c.accent.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: c.accentGlow,
                            offset: const Offset(0, 8),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      child: LunchlyDecided(icon: icon, color: c.onAccent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        eyebrow,
                        style: TextStyle(
                          color: c.accentInk,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.88,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ...children,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroTitle extends StatelessWidget {
  const _HeroTitle(this.title, {this.sub});

  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              color: c.ink,
              fontSize: 32,
              height: 1.1,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.64,
            ),
          ),
        ),
        if (sub != null && sub!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            sub!,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

class _OutsideHero extends StatelessWidget {
  const _OutsideHero({required this.result, required this.repository});

  final PollResult result;
  final GroupRepository repository;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final controller = result.controller;
    final w = result.winner!;
    final place = w.place;
    final approvers = controller.approversOf(place.id);
    final superBy = controller.superLikerOf(place.id);
    final meta = [
      if (place.cuisine != null) place.cuisine!,
      if (place.priceLevel != null) priceLabel(place.priceLevel!),
      sourceLabel(l10n, w, controller, controller.clock()),
    ].join(' · ');

    Widget tile(Widget value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            value,
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
    final big = TextStyle(
      fontSize: 32,
      height: 1,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return _Hero(
      icon: Icons.emoji_events_outlined,
      eyebrow: l10n.resultOutEyebrow,
      children: [
        _HeroTitle(place.name, sub: meta),
        const SizedBox(height: 16),
        Row(
          children: [
            tile(
              Text(
                place.travelMinutes == null
                    ? '—'
                    : l10n.durationMinutes(place.travelMinutes!),
                style: big.copyWith(color: c.ink),
              ),
              travelStatLabel(l10n, place),
            ),
            const SizedBox(width: 12),
            tile(
              Text(
                scoreText(result.score(w)),
                style: big.copyWith(color: c.accent),
              ),
              l10n.resultPeople(approvers.length),
            ),
          ],
        ),
        if (approvers.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              AvatarStack(
                people: approvers,
                repository: repository,
                size: 24,
                ring: c.surface,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  superBy == null
                      ? l10n.resultPeopleNote(approvers.length)
                      : superBy.id == controller.myId
                      ? l10n.resultSuperNoteYou
                      : l10n.resultSuperNote(superBy.displayName),
                  style: TextStyle(
                    color: c.ink2,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CafeteriaHero extends StatelessWidget {
  const _CafeteriaHero({
    required this.fellBack,
    this.carFallback = false,
    this.weather,
  });

  final bool fellBack;
  final bool carFallback;
  final PollWeather? weather;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Hero(
      icon: Icons.restaurant,
      eyebrow: l10n.resultCafEyebrow,
      children: [
        _HeroTitle(
          l10n.choiceCafeteria,
          sub: carFallback
              ? l10n.carFallbackTitle
              : fellBack
              ? l10n.resultCafFallbackSub
              : weather?.lunch == null
              ? null
              : '${weatherTitle(l10n, weather!)} · '
                    '${weatherCondition(l10n, weather!.lunch!.code)}',
        ),
      ],
    );
  }
}

class _NoDecisionHero extends StatelessWidget {
  const _NoDecisionHero({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final next = controller.nextPollAt;
    Widget item(IconData icon, Color color, String text) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.surface2,
                shape: BoxShape.circle,
              ),
              child: const LunchlyBowl(size: 36),
            ),
          ),
          const SizedBox(height: 16),
          _HeroTitle(l10n.resultNoneTitle),
          const SizedBox(height: 8),
          Text(
            l10n.resultNoneBody,
            style: TextStyle(
              color: c.ink2,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          item(Icons.star_outline_rounded, c.gold, l10n.resultNoneTokens),
          item(Icons.info_outline, c.ink3, l10n.resultNoneHistory),
          if (next != null)
            item(
              Icons.schedule,
              c.ink3,
              l10n.resultNoneNext(
                DateFormat('EEEE', l10n.localeName).format(next),
                hhmmOf(next),
              ),
            ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.title,
    required this.body,
    required this.bg,
    required this.fg,
  });

  final String title, body;
  final Color bg, fg;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.info_outline, size: 20, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: fg,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _Step1Breakdown extends StatelessWidget {
  const _Step1Breakdown({required this.result, required this.repository});

  final PollResult result;
  final GroupRepository repository;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final r = result;
    final cafWon = r.step1Winner == Step1Choice.cafeteria;
    final barMuted = c.border2;
    final label = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

    return _Card(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.breakdownStep1,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (r.step1Tie)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.tieBadge,
                  style: TextStyle(
                    color: c.ink2,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '${r.caf} ${l10n.choiceCafeteria}',
                style: label.copyWith(color: cafWon ? c.accent : c.ink3),
              ),
            ),
            Text(
              '${l10n.choiceOutside} ${r.out}',
              style: label.copyWith(color: cafWon ? c.ink3 : c.accent),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          label: l10n.step1BarLabel(r.caf, r.out),
          excludeSemantics: true,
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                if (r.caf > 0)
                  Expanded(
                    flex: r.caf,
                    child: _Bar(color: cafWon ? c.accent : barMuted),
                  ),
                if (r.caf > 0 && r.out > 0) const SizedBox(width: 4),
                if (r.out > 0)
                  Expanded(
                    flex: r.out,
                    child: _Bar(color: cafWon ? barMuted : c.accent),
                  ),
                if (r.caf + r.out == 0) Expanded(child: _Bar(color: barMuted)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final choice in Step1Choice.values)
              AvatarStack(
                people: r.controller.votersFor(choice),
                repository: repository,
                size: 20,
                ring: c.surface,
              ),
          ],
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.color, this.height = 12});

  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
    ),
  );
}

class _Step2Breakdown extends StatelessWidget {
  const _Step2Breakdown({required this.result});

  final PollResult result;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final r = result;
    final controller = r.controller;
    // Not enough cars: the places were still voted on, and one won.
    final counted = r.outcome == PollOutcome.outside || r.carFallback;
    final top = r.winner ?? r.carPlace;
    // Bars are relative to the best score; zero and below draw no bar.
    final maxScore = r.rows.fold(1, (m, x) => math.max(m, r.score(x)));
    final muted = r.rows.isEmpty
        ? l10n.breakdownEmpty
        : !counted
        ? l10n.breakdownNotCounted
        : null;
    String nameOf(String? id) => id == controller.myId
        ? l10n.you
        : controller.memberById(id)?.displayName ?? '—';

    return _Card(
      children: [
        Text(
          l10n.breakdownStep2,
          style: TextStyle(
            color: c.ink,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (muted != null) ...[
          const SizedBox(height: 4),
          Text(
            muted,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
        for (final row in r.rows) ...[
          const SizedBox(height: 16),
          Opacity(
            opacity: counted ? 1 : 0.6,
            child: _Step2Row(
              name: row.place.name,
              win: counted && row == top,
              score: r.score(row),
              maxScore: maxScore,
              superBy: controller.superLikerOf(row.place.id) == null
                  ? null
                  : nameOf(controller.superLikerOf(row.place.id)!.id),
              vetoBy: row.isVetoed
                  ? l10n.vetoByShort(
                      row.vetoedBy.map(nameOf).join(', '),
                      scoreText(-row.vetoPenalty),
                    )
                  : null,
              right: pointsText(l10n, r.score(row)),
            ),
          ),
        ],
      ],
    );
  }
}

class _Step2Row extends StatelessWidget {
  const _Step2Row({
    required this.name,
    required this.win,
    required this.score,
    required this.maxScore,
    required this.superBy,
    required this.vetoBy,
    required this.right,
  });

  final String name;
  final bool win;
  final int score, maxScore;
  final String? superBy;

  /// "veto · Ali · −2", or null when nobody vetoed the place.
  final String? vetoBy;
  final String right;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (win) ...[
              Semantics(
                container: true,
                label: l10n.winnerLabel,
                child: Icon(Icons.check, size: 16, color: c.accent),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 13,
                        fontWeight: win ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (superBy != null) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.star_rounded, size: 12, color: c.gold),
                    const SizedBox(width: 4),
                    Text(
                      superBy!,
                      style: TextStyle(
                        color: c.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (vetoBy != null) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.block, size: 12, color: c.veto),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        vetoBy!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.veto,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              right,
              style: TextStyle(
                color: win ? c.accent : c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 8,
            color: c.surface2,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              // A negative factor would throw; the number keeps the sign.
              widthFactor: (score / maxScore).clamp(0.0, 1.0),
              child: _Bar(color: win ? c.accent : c.border2, height: 8),
            ),
          ),
        ),
      ],
    );
  }
}

/// On a drive day while cars are off (F-35 is off by default), admins see
/// how Lunchly could pick the drivers (design 141). Dismissible, and shown on
/// at most [maxDays] drive days per group, kept on the device.
class CarsOffTip extends StatefulWidget {
  const CarsOffTip({
    super.key,
    required this.groupId,
    required this.day,
    required this.onOpen,
  });

  final String groupId;

  /// The poll's day; each drive day counts once.
  final DateTime day;
  final VoidCallback onOpen;

  static const maxDays = 3;

  @override
  State<CarsOffTip> createState() => _CarsOffTipState();
}

class _CarsOffTipState extends State<CarsOffTip> {
  bool _show = false;

  String get _daysKey => 'cars_off_tip_days_${widget.groupId}';
  String get _goneKey => 'cars_off_tip_gone_${widget.groupId}';
  String get _day => DateFormat('yyyy-MM-dd').format(widget.day);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CarsOffTip old) {
    super.didUpdateWidget(old);
    if (old.groupId != widget.groupId || old.day != widget.day) {
      _show = false;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_goneKey) ?? false) return;
      final days = prefs.getStringList(_daysKey) ?? const [];
      if (!days.contains(_day)) {
        if (days.length >= CarsOffTip.maxDays) return;
        await prefs.setStringList(_daysKey, [...days, _day]);
      }
      if (mounted) setState(() => _show = true);
    } catch (_) {
      // A hint isn't worth an error.
    }
  }

  Future<void> _dismiss() async {
    setState(() => _show = false);
    try {
      await (await SharedPreferences.getInstance()).setBool(_goneKey, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 6, 16),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ExcludeSemantics(
                  child: Icon(
                    Icons.directions_car_outlined,
                    size: 22,
                    color: c.accentInk,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.carsOffTipTitle,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.carsOffTipBody,
                        style: TextStyle(
                          color: c.ink2,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox.square(
                dimension: 44,
                child: IconButton(
                  tooltip: l10n.carsOffTipDismiss,
                  onPressed: _dismiss,
                  icon: Icon(Icons.close, size: 18, color: c.ink3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: FilledButton(
              onPressed: widget.onOpen,
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(l10n.carsOffTipOpen),
            ),
          ),
        ],
      ),
    );
  }
}
