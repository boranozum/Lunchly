import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import 'place_edit_screen.dart';
import 'place_widgets.dart';
import 'places_repository.dart';

/// One place (design board 45): facts, note, recent visits; directions and
/// "propose for today". Pops with true when something changed.
class PlaceDetailScreen extends StatefulWidget {
  const PlaceDetailScreen({
    super.key,
    required this.group,
    required this.place,
    required this.stats,
    required this.today,
    required this.repository,
    required this.now,
  });

  final Group group;
  final Place place;
  final PlaceStats stats;
  final TodayShortlist today;
  final PlacesRepository repository;
  final DateTime now;

  static Future<bool> push(
    BuildContext context, {
    required Group group,
    required Place place,
    required PlaceStats stats,
    required TodayShortlist today,
    required PlacesRepository repository,
    required DateTime now,
  }) async =>
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PlaceDetailScreen(
            group: group,
            place: place,
            stats: stats,
            today: today,
            repository: repository,
            now: now,
          ),
        ),
      ) ??
      false;

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  late Place _place = widget.place;
  late TodayShortlist _today = widget.today;
  bool _changed = false;
  bool _busy = false;

  Future<void> _edit() async {
    final updated = await PlaceEditScreen.push(
      context,
      group: widget.group,
      repository: widget.repository,
      place: _place,
    );
    if (updated == null || !mounted) return;
    setState(() {
      _place = updated;
      _changed = true;
    });
  }

  Future<void> _propose() async {
    final pollId = _today.openPollId;
    if (pollId == null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await widget.repository.propose(pollId, _place.id);
      if (!mounted) return;
      setState(() {
        _today = TodayShortlist(
          openPollId: pollId,
          placeIds: {..._today.placeIds, _place.id},
          myProposal: _place.id,
        );
        _changed = true;
      });
      showMessage(context, l10n.placeProposedToast(_place.name));
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _directions() => openDirections(_place);

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final stats = widget.stats;
    final like = stats.likePercent;
    final onToday = _today.placeIds.contains(_place.id);
    final mine = _today.myProposal == _place.id;
    final used = _today.myProposal != null;
    final canPropose =
        _today.openPollId != null && !onToday && !used && !_place.isArchived;
    final dateFormat = DateFormat(
      'd MMMM EEEE',
      Localizations.localeOf(context).toLanguageTag(),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: OnboardingScaffold(
        topBar: PlacesHeader(
          title: '',
          action: IconButton(
            tooltip: l10n.edit,
            onPressed: _edit,
            icon: Icon(Icons.edit_outlined, color: c.ink2),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                _place.name,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.56,
                ),
              ),
            ),
            if (_place.cuisine != null) ...[
              const SizedBox(height: 4),
              Text(
                _place.cuisine!,
                style: TextStyle(
                  color: c.ink2,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            if (_place.tags.isNotEmpty || _place.isArchived) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_place.isArchived)
                    PlaceBadge(label: l10n.placeArchivedBadge, muted: true),
                  for (final t in PlaceTag.values)
                    if (_place.tags.contains(t))
                      PlaceBadge(label: tagLabel(l10n, t), muted: true),
                ],
              ),
            ],
            const SizedBox(height: 20),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.2,
              children: [
                _Stat(
                  value: _place.travelMinutes == null
                      ? '—'
                      : l10n.durationMinutes(_place.travelMinutes!),
                  label: travelStatLabel(l10n, _place),
                ),
                _Stat(
                  value: _place.priceLevel == null
                      ? '—'
                      : priceLabel(_place.priceLevel!),
                  label: l10n.placeStatPrice,
                ),
                _Stat(
                  value: like == null ? '—' : l10n.placeLikePercent(like),
                  label: l10n.placeStatRatings(stats.ratings),
                  color: like == null ? null : c.live,
                ),
                _Stat(
                  value: lastVisitText(l10n, stats.lastVisit, widget.now),
                  label: l10n.placeStatLastVisit,
                  small: true,
                ),
              ],
            ),
            if (_place.notes != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.sticky_note_2_outlined, size: 20, color: c.ink2),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _place.notes!,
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
            const SizedBox(height: 24),
            SectionLabel(l10n.placeRecentVisits),
            const SizedBox(height: 12),
            if (stats.visits.isEmpty)
              Text(
                l10n.placeNoVisits,
                style: TextStyle(color: c.ink3, fontSize: 13),
              )
            else
              RowsCard(
                children: [
                  for (final v in stats.visits.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              dateFormat.format(v),
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            lastVisitText(l10n, v, widget.now),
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
          ],
        ),
        footer: Row(
          children: [
            SizedBox.square(
              dimension: 56,
              child: IconButton.outlined(
                tooltip: l10n.placeDirections,
                onPressed: _directions,
                style: IconButton.styleFrom(
                  side: BorderSide(color: c.border),
                  backgroundColor: c.surface,
                ),
                icon: Icon(Icons.directions_outlined, color: c.ink),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _today.openPollId == null
                  ? const SizedBox.shrink()
                  : canPropose
                  ? PrimaryCtaButton(
                      label: l10n.placeProposeToday,
                      busy: _busy,
                      onPressed: _propose,
                    )
                  : FilledButton(
                      onPressed: null,
                      child: Text(
                        onToday && !mine
                            ? l10n.placeOnTodaysList
                            : mine
                            ? l10n.placeProposedToday
                            : l10n.placeProposalUsed,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.color,
    this.small = false,
  });

  final String value;
  final String label;
  final Color? color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color ?? c.ink,
              fontSize: small ? 16 : 20,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
