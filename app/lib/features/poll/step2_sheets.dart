import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../places/place_widgets.dart';
import '../places/places_repository.dart';
import 'score_format.dart';

/// Confirms a veto (design board 1, veto sheet). Pops with true to veto.
class VetoSheet extends StatelessWidget {
  const VetoSheet({super.key, required this.place, required this.points});

  final Place place;

  /// The place's score now; the sheet shows it with the veto's -2.
  final int points;

  static Future<bool> show(
    BuildContext context, {
    required Place place,
    required int points,
  }) async =>
      await showLunchlySheet<bool>(
        context,
        builder: (_) => VetoSheet(place: place, points: points),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: c.vetoSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.block, color: c.veto),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              l10n.vetoTitle(place.name),
              style: TextStyle(
                color: c.ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.48,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.vetoBody(scoreText(points), scoreText(points - 2)),
            style: TextStyle(
              color: c.ink2,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final rule in [
                  l10n.vetoRuleWeekly,
                  l10n.vetoRuleNoSuper,
                  l10n.vetoRuleFinal,
                ]) ...[
                  if (rule != l10n.vetoRuleWeekly) const SizedBox(height: 8),
                  Text(
                    '• $rule',
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
              backgroundColor: c.veto,
              foregroundColor: c.onVeto,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.vetoConfirm),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: c.ink2,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }
}

/// The result of the propose sheet.
sealed class ProposeChoice {
  const ProposeChoice();
}

class ProposePlace extends ProposeChoice {
  const ProposePlace(this.place);
  final Place place;
}

class ProposeSearch extends ProposeChoice {
  const ProposeSearch();
}

/// "Bugün için yer öner" (design board 50): the group's places, those not
/// visited lately first; one proposal a day.
class ProposeSheet extends StatefulWidget {
  const ProposeSheet({
    super.key,
    required this.groupId,
    required this.repository,
    required this.onToday,
    required this.myProposal,
    required this.now,
  });

  final String groupId;
  final PlacesRepository repository;

  /// Place ids already on today's list.
  final Set<int> onToday;

  /// The place the user proposed today, if any.
  final int? myProposal;
  final DateTime now;

  static Future<ProposeChoice?> show(
    BuildContext context, {
    required String groupId,
    required PlacesRepository repository,
    required Set<int> onToday,
    required int? myProposal,
    required DateTime now,
  }) => showLunchlySheet<ProposeChoice>(
    context,
    builder: (_) => ProposeSheet(
      groupId: groupId,
      repository: repository,
      onToday: onToday,
      myProposal: myProposal,
      now: now,
    ),
  );

  @override
  State<ProposeSheet> createState() => _ProposeSheetState();
}

class _ProposeSheetState extends State<ProposeSheet> {
  List<Place>? _places;
  Map<int, PlaceStats> _stats = const {};
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final results = await Future.wait([
        widget.repository.fetchPlaces(widget.groupId),
        widget.repository.fetchStats(widget.groupId),
      ]);
      if (!mounted) return;
      setState(() {
        _places = [
          for (final p in results[0] as List<Place>)
            if (!p.isArchived) p,
        ];
        _stats = results[1] as Map<int, PlaceStats>;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final places = _places;
    final used = widget.myProposal != null;
    final usedName = places
        ?.where((p) => p.id == widget.myProposal)
        .firstOrNull
        ?.name;

    final longAgo = <Place>[];
    final others = <Place>[];
    for (final p in places ?? const <Place>[]) {
      final last = _stats[p.id]?.lastVisit;
      if (!widget.onToday.contains(p.id) && isLongAgo(last, widget.now)) {
        longAgo.add(p);
      } else {
        others.add(p);
      }
    }
    // Longest ago first; never visited at the top.
    longAgo.sort((a, b) {
      final la = _stats[a.id]?.lastVisit, lb = _stats[b.id]?.lastVisit;
      if (la == null) return lb == null ? 0 : -1;
      if (lb == null) return 1;
      return la.compareTo(lb);
    });

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              l10n.proposeTitle,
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
            l10n.proposeBody,
            style: TextStyle(
              color: c.ink2,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          if (used && usedName != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 20, color: c.ink2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.proposeUsedNote(usedName),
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
          ],
          const SizedBox(height: 16),
          if (_failed)
            Column(
              children: [
                Text(
                  l10n.placesLoadFailed,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.ink2),
                ),
                TextButton(onPressed: _load, child: Text(l10n.retry)),
                const SizedBox(height: 8),
              ],
            )
          else if (places == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: LunchlyLoader(size: 72)),
            )
          else if (places.isEmpty)
            Text(
              l10n.proposeNoPlaces,
              style: TextStyle(color: c.ink2, fontSize: 13),
            )
          else
            for (final (title, group) in [
              (l10n.proposeGroupLongAgo, longAgo),
              (l10n.proposeGroupOthers, others),
            ])
              if (group.isNotEmpty) ...[
                SectionLabel(title),
                const SizedBox(height: 8),
                RowsCard(
                  children: [
                    for (final p in group)
                      _ProposeRow(
                        place: p,
                        stats: _stats[p.id],
                        onToday: widget.onToday.contains(p.id),
                        mine: widget.myProposal == p.id,
                        used: used,
                        now: widget.now,
                        onPick: () => Navigator.pop(context, ProposePlace(p)),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, const ProposeSearch()),
            icon: const Icon(Icons.search, size: 18),
            label: Text(l10n.proposeSearchGoogle),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
              side: BorderSide(color: c.border2),
              foregroundColor: c.ink,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProposeRow extends StatelessWidget {
  const _ProposeRow({
    required this.place,
    required this.stats,
    required this.onToday,
    required this.mine,
    required this.used,
    required this.now,
    required this.onPick,
  });

  final Place place;
  final PlaceStats? stats;
  final bool onToday;
  final bool mine;
  final bool used;
  final DateTime now;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final disabled = onToday || used;
    final meta = onToday && !mine
        ? l10n.placeOnTodaysList
        : [
            if (place.cuisine != null) place.cuisine!,
            ?travelText(l10n, place),
            lastVisitText(l10n, stats?.lastVisit, now),
          ].join(' · ');

    return Opacity(
      opacity: onToday && !mine ? 0.55 : 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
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
                    meta,
                    style: TextStyle(
                      color: onToday && !mine ? c.warn : c.ink3,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              label: l10n.proposeRowLabel(place.name),
              button: true,
              enabled: !disabled,
              excludeSemantics: true,
              child: FilledButton(
                onPressed: disabled ? null : onPick,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(72, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: const StadiumBorder(),
                  backgroundColor: c.accentSoft,
                  foregroundColor: c.accentInk,
                  disabledBackgroundColor: mine ? c.accent : c.surface2,
                  disabledForegroundColor: mine ? c.onAccent : c.ink3,
                  textStyle: const TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(mine ? l10n.proposedAction : l10n.proposeAction),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
