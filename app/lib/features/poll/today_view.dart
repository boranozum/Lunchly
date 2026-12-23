import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../menu/menu_widgets.dart';
import '../onboarding/onboarding_widgets.dart' show PrimaryCtaButton;
import '../rating/rating_repository.dart';
import '../rating/rating_sheet.dart';
import '../themes/theme_card.dart';
import 'people_sheet.dart';
import 'poll_repository.dart';
import 'result_view.dart';
import 'step2_view.dart';
import 'today_controller.dart';
import 'weather_view.dart';

String hhmm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String hhmmOf(DateTime t) => hhmm(TimeOfDay.fromDateTime(t));

/// Whole minutes until [t], rounded up, never below 0.
int minutesUntil(DateTime now, DateTime t) =>
    (t.difference(now).inSeconds / 60).ceil().clamp(0, 1 << 30);

String formatDuration(AppLocalizations l10n, int minutes) => minutes < 60
    ? l10n.durationMinutes(minutes)
    : minutes % 60 == 0
    ? l10n.durationHours(minutes ~/ 60)
    : l10n.durationHoursMinutes(minutes ~/ 60, minutes % 60);

/// Marks a vote or approval made offline that hasn't reached the server yet
/// (F-103; design board 8).
class NotSyncedMark extends StatelessWidget {
  const NotSyncedMark({super.key});

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      label: AppLocalizations.of(context).notSynced,
      child: Tooltip(
        message: AppLocalizations.of(context).notSynced,
        child: Icon(Icons.refresh, size: 16, color: c.warn),
      ),
    );
  }
}

/// Overlapping small avatars, ringed in [ring] so they read as separate.
class AvatarStack extends StatelessWidget {
  const AvatarStack({
    super.key,
    required this.people,
    required this.repository,
    required this.size,
    required this.ring,
    this.dimmed = const {},
    this.max,
  });

  final List<Profile> people;
  final GroupRepository repository;
  final double size;
  final Color ring;

  /// Ids drawn faded (e.g. hasn't voted yet).
  final Set<String> dimmed;

  /// At most this many circles; past it, the last one becomes "+N".
  final int? max;

  @override
  Widget build(BuildContext context) {
    const overlap = 6.0;
    final outer = size + 4;
    final limit = max;
    final shown = limit == null || people.length <= limit
        ? people.length
        : limit - 1;
    final hidden = people.length - shown;
    final slots = shown + (hidden > 0 ? 1 : 0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < slots; i++)
          Align(
            widthFactor: i == slots - 1 ? 1 : (outer - overlap) / outer,
            child: i < shown ? _avatar(people[i]) : _more(context, hidden),
          ),
      ],
    );
  }

  Widget _more(BuildContext context, int hidden) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.surface2, shape: BoxShape.circle),
        child: Text(
          '+$hidden',
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: c.ink2,
            fontSize: size * 0.45,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }

  Widget _avatar(Profile person) => Tooltip(
    message: person.displayName,
    child: Opacity(
      opacity: dimmed.contains(person.id) ? 0.35 : 1,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
        child: ProfileAvatar(
          profile: person,
          repository: repository,
          size: size,
        ),
      ),
    ),
  );
}

/// "6/8 oy verdi · Selin izinli" under the header while there is a poll.
class VotersRow extends StatelessWidget {
  const VotersRow({
    super.key,
    required this.controller,
    required this.repository,
    this.isAdmin = false,
  });

  final TodayController controller;
  final GroupRepository repository;

  /// Admins can nudge everyone waiting from the sheet (F-27).
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final snapshot = controller.snapshot!;
    final available = controller.available;
    final voted = available.where((m) => snapshot.votes.containsKey(m.id));
    final away = controller.absentMembers;
    // The user's own absence takes the second-person verb ("katılmıyorsun").
    final others = [
      for (final p in away)
        if (p.id != controller.myId) p.displayName,
    ];
    final meAway = others.length < away.length;
    final awayText = switch (away.length) {
      0 => null,
      1 when meAway => l10n.awayYou,
      1 => l10n.awayNames(others.single),
      2 when meAway => l10n.awayYouAnd(others.single),
      2 => l10n.awayNames(l10n.nameAndName(others[0], others[1])),
      _ => l10n.awayCount(away.length),
    };
    // Watchers who haven't joined: "Sen izliyorsun", or "2 izliyor".
    final watching = controller.watchingMembers;
    final watchText = watching.isEmpty
        ? null
        : controller.isWatching && watching.length == 1
        ? l10n.watchingYou
        : l10n.watchingCount(watching.length);
    final outText = [
      if (controller.isWatching) ?watchText,
      ?awayText,
      if (!controller.isWatching) ?watchText,
    ].join(' · ');

    final large = isLargeText(context);
    final avatars = AvatarStack(
      people: available,
      repository: repository,
      size: 20,
      ring: c.bg,
      dimmed: {
        for (final m in available)
          if (!snapshot.votes.containsKey(m.id)) m.id,
      },
    );
    final text = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: l10n.votedOf(voted.length, available.length),
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
          ),
          TextSpan(text: ' ${l10n.votedSuffix}'),
          if (outText.isNotEmpty) TextSpan(text: ' · $outText'),
        ],
      ),
      maxLines: large ? null : 1,
      overflow: large ? null : TextOverflow.ellipsis,
      style: TextStyle(
        color: c.ink3,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    // Tapping opens the "who's in" sheet (design boards 107/108).
    return Semantics(
      button: true,
      hint: l10n.peopleOpenHint,
      child: InkWell(
        onTap: () => PeopleSheet.show(
          context,
          controller: controller,
          repository: repository,
          isAdmin: isAdmin,
        ),
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              if (large)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [const SizedBox(height: 8), avatars, text],
                  ),
                )
              else ...[
                avatars,
                const SizedBox(width: 12),
                Expanded(child: text),
              ],
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 16, color: c.ink3),
            ],
          ),
        ),
      ),
    );
  }
}

/// The poll area for today, by phase.
class TodayBody extends StatelessWidget {
  const TodayBody({
    super.key,
    required this.controller,
    required this.repository,
    required this.onVote,
    required this.onSetAbsent,
    required this.step2,
    this.onAddMenu,
    this.ratings,
    this.onOpenPoll,
    this.onCancelScheduled,
    this.isAdmin = false,
    this.onOpenTransport,
    this.header,
  });

  final TodayController controller;
  final GroupRepository repository;
  final ValueChanged<Step1Choice> onVote;
  final ValueChanged<bool> onSetAbsent;
  final Step2Actions step2;

  /// Opens the menu upload flow; null hides the menu cards.
  final VoidCallback? onAddMenu;

  /// Post-lunch rating (F-81); null hides the rating card.
  final RatingRepository? ratings;

  /// Opens today's poll by hand; set for admins only.
  final VoidCallback? onOpenPoll;

  /// Cancels a poll opened by hand for later; set for admins only.
  final VoidCallback? onCancelScheduled;

  /// The user is an admin of the group (e.g. can press "Yola çıkıyoruz").
  final bool isAdmin;

  /// Opens group settings › Ulaşım; set for admins only.
  final VoidCallback? onOpenTransport;

  /// Scrolls above the content. The home screen puts its title block here at
  /// accessibility text sizes, where fixed it would fill the screen.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final phase = controller.phase;
    final absent = controller.isAbsent;
    final watching = controller.isWatching;
    final canMarkAway =
        !absent &&
        !watching &&
        (phase == TodayPhase.before ||
            phase == TodayPhase.opening ||
            phase == TodayPhase.scheduled ||
            phase == TodayPhase.open);

    final menu = controller.snapshot?.menu;
    final Widget? menuCard = onAddMenu == null
        ? null
        : menu != null
        ? MenuCard(menu: menu, onChange: onAddMenu)
        : MenuEmptyCard(onAdd: onAddMenu!);
    final poll = controller.snapshot?.poll;
    // After the decision the menu matters only for the cafeteria.
    final showMenuAfterClose =
        menu != null &&
        poll != null &&
        poll.isClosed &&
        poll.outcome == PollOutcome.cafeteria;

    // After an outside lunch, from the group's rating time on; for a poll
    // opened by hand, not before 90 minutes after it closed (as the push).
    final prompt = controller.group.ratingPrompt;
    final now = controller.clock();
    var promptAt = DateTime(
      now.year,
      now.month,
      now.day,
      prompt.hour,
      prompt.minute,
    );
    if (poll?.closedAt case final closed? when poll!.isManual) {
      final late = closed.add(const Duration(minutes: 90));
      if (late.isAfter(promptAt)) promptAt = late;
    }
    final askRating =
        ratings != null &&
        !absent &&
        phase == TodayPhase.closed &&
        poll != null &&
        poll.isClosed &&
        poll.outcome == PollOutcome.outside &&
        poll.winnerPlaceId != null &&
        !now.isBefore(promptAt);

    final children = <Widget>[
      ?header,
      if (phase == TodayPhase.loading && controller.error != null)
        _LoadError(onRetry: controller.load)
      else if (phase == TodayPhase.loading)
        const _Skeleton(),
      if (absent && phase != TodayPhase.loading && phase != TodayPhase.noPoll)
        _AbsentBanner(onImIn: () => onSetAbsent(false)),
      if (watching && phase == TodayPhase.open)
        _WatcherBanner(onJoin: () => onSetAbsent(false))
      else if (controller.isWatcherJoined && phase == TodayPhase.open)
        const _WatcherJoinedCard(),
      if (phase == TodayPhase.before) _BeforeCard(controller: controller),
      if (phase == TodayPhase.scheduled)
        _ScheduledCard(controller: controller, onCancel: onCancelScheduled),
      if (phase == TodayPhase.opening)
        _InfoCard(
          icon: Icons.hourglass_top,
          eyebrow: l10n.beforeEyebrow,
          title: l10n.openingTitle,
          body: l10n.openingBody,
        ),
      if ((phase == TodayPhase.before ||
              phase == TodayPhase.opening ||
              phase == TodayPhase.scheduled) &&
          menuCard != null)
        menuCard,
      if (phase == TodayPhase.noPoll)
        _NoPollCard(controller: controller, onOpenPoll: onOpenPoll),
      if (phase == TodayPhase.open) ...[
        if ((poll?.theme, controller.themePlace) case (
          final day?,
          final place?,
        ))
          ThemeCard(day: day, placeName: place.name),
        if (controller.snapshot!.poll!.weather?.lunch != null)
          WeatherCard(
            weather: controller.snapshot!.poll!.weather!,
            bad: controller.snapshot!.poll!.isBadWeather,
          ),
        _Step1(controller: controller, repository: repository, onVote: onVote),
        ?menuCard,
        Step2Section(
          controller: controller,
          repository: repository,
          actions: step2,
        ),
      ],
      if (phase == TodayPhase.closed)
        if (controller.snapshot!.poll!.isClosed)
          ResultView(
            controller: controller,
            repository: repository,
            isAdmin: isAdmin,
            onOpenTransport: onOpenTransport,
          )
        else
          _ResultCard(controller: controller),
      if (askRating)
        RatingCard(
          key: ValueKey(poll.id),
          pollId: poll.id,
          repository: ratings!,
        ),
      if (phase == TodayPhase.closed && showMenuAfterClose)
        MenuCard(menu: menu, onChange: onAddMenu),
      if (canMarkAway)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _AwayButton(onTap: () => onSetAbsent(true)),
        ),
    ];

    final side = 20 + contentInset(context);
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(side, 4, side, 24),
      itemCount: children.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (_, i) => children[i],
    );
  }
}

class _Step1 extends StatelessWidget {
  const _Step1({
    required this.controller,
    required this.repository,
    required this.onVote,
  });

  final TodayController controller;
  final GroupRepository repository;
  final ValueChanged<Step1Choice> onVote;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final mine = controller.isAbsent ? null : controller.myVote;

    final tiles = [
      for (final choice in Step1Choice.values)
        _ChoiceTile(
          choice: choice,
          selected: mine == choice,
          muted: controller.isAbsent,
          pending: mine == choice && controller.step1Pending,
          voters: controller.votersFor(choice),
          repository: repository,
          onTap: () => onVote(choice),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            l10n.step1Heading,
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.88,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (isLargeText(context))
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            tile,
          ]
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, tile) in tiles.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: tile),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.choice,
    required this.selected,
    required this.voters,
    required this.repository,
    required this.onTap,
    this.pending = false,
    this.muted = false,
  });

  final Step1Choice choice;
  final bool selected;

  /// The vote was made offline and hasn't reached the server yet.
  final bool pending;

  /// Can't be voted for (I'm out today): looks flat, its text stays readable.
  final bool muted;
  final List<Profile> voters;
  final GroupRepository repository;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final label = choice == Step1Choice.cafeteria
        ? l10n.choiceCafeteria
        : l10n.choiceOutside;
    final bg = selected
        ? c.accentSoft
        : muted
        ? c.bg
        : c.surface;
    final radius = BorderRadius.circular(20);

    return Semantics(
      button: true,
      selected: selected,
      label:
          '$label, ${voters.length} ${l10n.votesUnit(voters.length)}'
          '${pending ? ', ${l10n.notSynced}' : ''}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 148),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: Border.all(color: selected ? c.accent : c.border, width: 2),
          boxShadow: selected
              ? c.accentShadows
              : muted
              ? null
              : c.shadows,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: selected ? c.accent : c.surface2,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          choice == Step1Choice.cafeteria
                              ? Icons.restaurant
                              : Icons.directions_walk,
                          size: 20,
                          color: selected
                              ? c.onAccent
                              : muted
                              ? c.ink3
                              : c.ink,
                        ),
                      ),
                      if (pending) const NotSyncedMark(),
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
                  const SizedBox(height: 12),
                  Text(
                    label,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${voters.length}',
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1,
                              ),
                            ),
                            TextSpan(
                              text: ' ${l10n.votesUnit(voters.length)}',
                              style: TextStyle(
                                color: c.ink3,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: AvatarStack(
                            people: voters,
                            max: 4,
                            repository: repository,
                            size: 16,
                            ring: bg,
                          ),
                        ),
                      ),
                    ],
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

class _AbsentBanner extends StatelessWidget {
  const _AbsentBanner({
    required this.onImIn,
    this.icon = Icons.event_busy,
    this.title,
    this.body,
    this.action,
  });

  final VoidCallback onImIn;
  final IconData icon;
  final String? title;
  final String? body;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: c.ink2),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title ?? l10n.absentBannerTitle,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    body ?? l10n.absentBannerBody,
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: onImIn,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      backgroundColor: c.accentSoft,
                      foregroundColor: c.accentInk,
                      textStyle: const TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(action ?? l10n.imIn),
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

/// A watcher who hasn't joined today (design frame 154). Voting also joins.
class _WatcherBanner extends StatelessWidget {
  const _WatcherBanner({required this.onJoin});

  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _AbsentBanner(
      onImIn: onJoin,
      icon: Icons.visibility_outlined,
      title: l10n.watcherBannerTitle,
      body: l10n.watcherBannerBody,
      action: l10n.joiningToday,
    );
  }
}

/// A watcher who joined today (design frame 155).
class _WatcherJoinedCard extends StatelessWidget {
  const _WatcherJoinedCard();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: c.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: c.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check, size: 18, color: c.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.watcherJoinedTitle,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.watcherJoinedBody,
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
      ),
    );
  }
}

/// Big card with an icon, a small line, a title, and optional body/extra.
class _InfoCard extends StatelessWidget {
  const _InfoCard({
    this.icon,
    this.mark = false,
    required this.eyebrow,
    required this.title,
    this.body,
    this.extra,
    this.iconColor,
    this.iconBg,
  }) : assert(mark != (icon != null), 'an icon or the mark');

  final IconData? icon;

  /// Shows the grey logo at rest in place of [icon].
  final bool mark;
  final String eyebrow;
  final String title;
  final String? body;
  final Widget? extra;
  final Color? iconColor;
  final Color? iconBg;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(24),
        boxShadow: c.shadows,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: mark ? c.surface2 : iconBg ?? c.accentSoft,
              shape: BoxShape.circle,
            ),
            child: mark
                ? const LunchlyBowl()
                : Icon(icon, color: iconColor ?? c.accent),
          ),
          const SizedBox(height: 12),
          Text(
            eyebrow,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: 12),
            Text(
              body!,
              style: TextStyle(
                color: c.ink2,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ],
          if (extra != null) ...[const SizedBox(height: 16), extra!],
        ],
      ),
    );
  }
}

class _BeforeCard extends StatelessWidget {
  const _BeforeCard({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = controller.clock();
    final open = controller.group.pollOpen;
    final at = DateTime(now.year, now.month, now.day, open.hour, open.minute);
    return _InfoCard(
      icon: Icons.notifications_none,
      eyebrow: l10n.beforeEyebrow,
      title: l10n.beforeIn(
        formatDuration(l10n, minutesUntil(now, at)),
        hhmm(open),
      ),
      body: l10n.beforeBody,
    );
  }
}

class _NoPollCard extends StatelessWidget {
  const _NoPollCard({required this.controller, this.onOpenPoll});

  final TodayController controller;
  final VoidCallback? onOpenPoll;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final skip = controller.todaySkip;
    final next = controller.nextPollAt;
    final manual = !controller.group.autoPolls;
    final admin = onOpenPoll != null;

    final String eyebrow;
    final String title;
    final String? body;
    if (manual) {
      // Design boards 107/108: a group whose polls are opened by hand.
      eyebrow = skip != null ? l10n.holidayEyebrow : l10n.manualPollsEyebrow;
      title = l10n.noPollOpenedTitle;
      body = admin ? l10n.manualNoPollAdminBody : l10n.manualNoPollMemberBody;
    } else {
      eyebrow = skip != null ? l10n.holidayEyebrow : l10n.notWorkdayEyebrow;
      title = skip != null
          ? (skip.name(languageCode) ?? l10n.holidayFallbackTitle)
          : l10n.statusNoPoll;
      body = admin ? l10n.noPollAdminHint : null;
    }

    final nextRow = next == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule, size: 20, color: c.ink2),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${l10n.nextPoll} '),
                        TextSpan(
                          text: l10n.nextPollAt(
                            DateFormat(
                              'EEEE d MMMM',
                              Localizations.localeOf(context).toLanguageTag(),
                            ).format(next),
                            hhmmOf(next),
                          ),
                          style: TextStyle(
                            color: c.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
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

    final extras = <Widget>[
      if (onOpenPoll case final open?)
        PrimaryCtaButton(
          label: l10n.openPollCta,
          icon: Icons.add,
          onPressed: open,
        ),
      ?nextRow,
    ];

    return _InfoCard(
      icon: skip != null
          ? null
          : manual
          ? Icons.calendar_today_outlined
          : Icons.weekend_outlined,
      mark: skip != null,
      iconColor: skip != null ? null : (manual ? c.ink2 : c.gold),
      iconBg: skip != null
          ? null
          : (manual ? c.surface2 : c.gold.withValues(alpha: 0.14)),
      eyebrow: eyebrow,
      title: title,
      body: body,
      extra: extras.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, w) in extras.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  w,
                ],
              ],
            ),
    );
  }
}

/// A poll an admin opened by hand for later today (design board 115).
class _ScheduledCard extends StatelessWidget {
  const _ScheduledCard({required this.controller, this.onCancel});

  final TodayController controller;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final now = controller.clock();
    final poll = controller.snapshot!.poll!;
    final opener = controller.memberById(poll.openedBy);
    final places = [for (final cand in controller.candidates) cand.place.name];
    final facts = [
      (l10n.scheduledPlaces, places.isEmpty ? '—' : places.join(', ')),
      (
        l10n.scheduledMenu,
        controller.snapshot!.menu != null
            ? l10n.scheduledMenuAdded
            : l10n.scheduledMenuMissing,
      ),
    ];
    return _InfoCard(
      icon: Icons.notifications_none,
      eyebrow: opener == null
          ? l10n.beforeEyebrow
          : l10n.scheduledEyebrow(opener.displayName),
      title: l10n.beforeIn(
        formatDuration(l10n, minutesUntil(now, poll.opensAt)),
        hhmmOf(poll.opensAt),
      ),
      body: l10n.scheduledBody(hhmmOf(poll.closesAt)),
      extra: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                for (final (i, (label, value)) in facts.indexed)
                  Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: i == 0
                          ? null
                          : Border(top: BorderSide(color: c.border)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            value,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: c.ink,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (onCancel case final cancel?) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: cancel,
              style: TextButton.styleFrom(
                foregroundColor: c.veto,
                minimumSize: const Size.fromHeight(44),
              ),
              child: Text(
                l10n.scheduledCancel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final poll = controller.snapshot!.poll!;
    final caf = controller.votersFor(Step1Choice.cafeteria).length;
    final out = controller.votersFor(Step1Choice.outside).length;

    // Past the deadline but the schedule hasn't closed it yet.
    if (!poll.isClosed) {
      return _InfoCard(
        icon: Icons.hourglass_bottom,
        eyebrow: l10n.resultEyebrow,
        title: l10n.closingTitle,
      );
    }

    final (icon, title) = switch (poll.outcome) {
      PollOutcome.cafeteria => (Icons.restaurant, l10n.outcomeCafeteria),
      PollOutcome.outside => (Icons.directions_walk, l10n.outcomeOutside),
      _ => (null, l10n.outcomeNoDecision),
    };
    final reason = switch (poll.closeReason) {
      CloseReason.allVoted => l10n.closedEarlyAllVoted,
      CloseReason.forced => l10n.closedEarlyForced,
      _ => null,
    };
    final counts = caf + out == 0
        ? l10n.noVotesBody
        : l10n.resultCounts(caf, out);

    return _InfoCard(
      icon: icon,
      mark: icon == null,
      eyebrow: l10n.resultEyebrow,
      title: title,
      body: reason == null ? counts : '$counts\n$reason',
    );
  }
}

class _AwayButton extends StatelessWidget {
  const _AwayButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.event_busy, size: 16),
      label: Text(AppLocalizations.of(context).absentToday),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
        backgroundColor: c.surface,
        foregroundColor: c.ink2,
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

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        const SizedBox(height: 48),
        Icon(Icons.cloud_off, color: c.ink3, size: 32),
        const SizedBox(height: 12),
        Text(
          l10n.loadFailed,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.ink2,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: onRetry, child: Text(l10n.retry)),
      ],
    );
  }
}

/// The design's loading skeleton.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    Widget block(double height, {double? width, double radius = 16}) =>
        Container(
          height: height,
          width: width,
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(radius),
          ),
        );
    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            block(64),
            const SizedBox(height: 24),
            block(12, width: 160, radius: 999),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: block(148, radius: 20)),
                const SizedBox(width: 12),
                Expanded(child: block(148, radius: 20)),
              ],
            ),
            const SizedBox(height: 16),
            block(96),
          ],
        ),
      ),
    );
  }
}
