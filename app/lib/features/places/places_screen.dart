import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import '../poll/poll_repository.dart' show dateOnly;
import 'place_detail_screen.dart';
import 'place_search_screen.dart';
import 'place_widgets.dart';
import 'places_repository.dart';

enum _Filter { all, longAgo, favourites, vegetarian, near }

enum _Sort { walk, last, like }

/// The group's places (design board 44): search, filters, sort, archive, and
/// a first-places start for a new group.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({
    super.key,
    required this.group,
    required this.repository,
    this.clock = DateTime.now,
  });

  final Group group;
  final PlacesRepository repository;
  final DateTime Function() clock;

  static Future<void> push(
    BuildContext context, {
    required Group group,
    required PlacesRepository repository,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlacesScreen(group: group, repository: repository),
    ),
  );

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  List<Place>? _places;
  Map<int, PlaceStats> _stats = const {};
  TodayShortlist _today = const TodayShortlist();
  Object? _error;

  /// A group with no places starts with suggestions near the office; it stays
  /// in that view while the user adds a few.
  bool _starter = false;
  List<GooglePlace>? _nearby;
  bool _nearbyFailed = false;
  final _addedNearby = <String>{};

  String _query = '';
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.walk;
  bool _showArchived = false;

  PlacesRepository get _repo => widget.repository;
  DateTime get _now => widget.clock();

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  Future<void> _load({bool first = false}) async {
    try {
      final results = await Future.wait([
        _repo.fetchPlaces(widget.group.id),
        _repo.fetchStats(widget.group.id),
        _repo.fetchTodayShortlist(widget.group.id, dateOnly(_now)),
      ]);
      if (!mounted) return;
      setState(() {
        _places = results[0] as List<Place>;
        _stats = results[1] as Map<int, PlaceStats>;
        _today = results[2] as TodayShortlist;
        _error = null;
        if (first && _places!.every((p) => p.isArchived)) _starter = true;
      });
      if (_starter && _nearby == null) _loadNearby();
      if (first) unawaited(_fillTravelTimes());
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Places saved before driving times existed get them once; reload if any
  /// changed.
  Future<void> _fillTravelTimes() async {
    final changed = await _repo.fillMissingTravelTimes(
      widget.group.id,
      _places ?? const [],
    );
    if (changed && mounted) await _load();
  }

  Future<void> _loadNearby() async {
    try {
      final lang = Localizations.localeOf(context).languageCode;
      final results = await _repo.nearby(widget.group.id, lang);
      if (mounted) setState(() => _nearby = results);
    } catch (_) {
      if (mounted) setState(() => _nearbyFailed = true);
    }
  }

  Set<String> get _googleIds => {
    for (final p in _places ?? const <Place>[])
      if (p.googlePlaceId != null) p.googlePlaceId!,
  };

  Future<void> _addNearby(GooglePlace g) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _addedNearby.add(g.googlePlaceId));
    try {
      await _repo.add(widget.group.id, g.toDraft());
      if (mounted) showMessage(context, l10n.placeAddedToast(g.name));
      await _load();
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _addedNearby.remove(g.googlePlaceId));
      showError(context, e, st);
    }
  }

  Future<void> _openSearch() async {
    final added = await PlaceSearchScreen.push(
      context,
      group: widget.group,
      repository: _repo,
      googleIdsInList: _googleIds,
      today: _today,
    );
    if (added) await _load();
  }

  Future<void> _openDetail(Place place) async {
    final changed = await PlaceDetailScreen.push(
      context,
      group: widget.group,
      place: place,
      stats: _stats[place.id] ?? const PlaceStats(),
      today: _today,
      repository: _repo,
      now: _now,
    );
    if (changed) await _load();
  }

  List<Place> _visible() {
    final today = _now;
    final q = _query.trim().toLowerCase();
    final rows = [
      for (final p in _places ?? const <Place>[])
        if (!p.isArchived)
          if (q.isEmpty ||
              p.name.toLowerCase().contains(q) ||
              (p.cuisine ?? '').toLowerCase().contains(q))
            if (switch (_filter) {
              _Filter.all => true,
              _Filter.longAgo => isLongAgo(_stats[p.id]?.lastVisit, today),
              _Filter.favourites => (_stats[p.id]?.likePercent ?? 0) >= 80,
              _Filter.vegetarian => p.tags.contains(
                PlaceTag.vegetarianFriendly,
              ),
              _Filter.near => !p.isDriven && (p.walkMinutes ?? 999) <= 5,
            })
              p,
    ];
    int byWalk(Place a, Place b) =>
        (a.walkMinutes ?? 999).compareTo(b.walkMinutes ?? 999);
    switch (_sort) {
      case _Sort.walk:
        rows.sort(byWalk);
      case _Sort.last:
        // Longest ago first; never visited before everything else.
        rows.sort((a, b) {
          final la = _stats[a.id]?.lastVisit, lb = _stats[b.id]?.lastVisit;
          if (la == null && lb == null) return byWalk(a, b);
          if (la == null) return -1;
          if (lb == null) return 1;
          return la.compareTo(lb);
        });
      case _Sort.like:
        rows.sort(
          (a, b) => (_stats[b.id]?.likePercent ?? -1).compareTo(
            _stats[a.id]?.likePercent ?? -1,
          ),
        );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final places = _places;

    final Widget body;
    if (places == null && _error != null) {
      body = Padding(
        padding: const EdgeInsets.only(top: 48),
        child: Column(
          children: [
            Text(
              l10n.errorGeneric,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.ink2, fontSize: 16),
            ),
            TextButton(onPressed: _load, child: Text(l10n.retry)),
          ],
        ),
      );
    } else if (places == null) {
      body = const Padding(
        padding: EdgeInsets.only(top: 48),
        child: Center(child: LunchlyLoader(size: 72)),
      );
    } else if (_starter) {
      body = _StarterView(
        addedCount: places.where((p) => !p.isArchived).length,
        nearby: _nearby,
        failed: _nearbyFailed,
        isAdded: (g) =>
            _addedNearby.contains(g.googlePlaceId) ||
            _googleIds.contains(g.googlePlaceId),
        onAdd: _addNearby,
      );
    } else {
      body = _listView(places);
    }

    return OnboardingScaffold(
      topBar: PlacesHeader(
        title: l10n.placesTitle,
        subtitle: widget.group.name,
      ),
      body: body,
      footer: PrimaryCtaButton(
        label: _starter ? l10n.placesSearchElsewhere : l10n.placesAdd,
        icon: _starter ? Icons.search : Icons.add,
        onPressed: _openSearch,
      ),
    );
  }

  Widget _listView(List<Place> places) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final rows = _visible();
    final archived = [
      for (final p in places)
        if (p.isArchived) p,
    ];
    final sortLabel = switch (_sort) {
      _Sort.walk => l10n.placesSortWalk,
      _Sort.last => l10n.placesSortLast,
      _Sort.like => l10n.placesSortLike,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.placesSearchList,
            prefixIcon: Icon(Icons.search, color: c.ink3),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (f, label) in [
                (_Filter.all, l10n.placesFilterAll),
                (_Filter.longAgo, l10n.placesFilterLongAgo),
                (_Filter.favourites, l10n.placesFilterFavourites),
                (_Filter.vegetarian, l10n.placeTagVegetarian),
                (_Filter.near, l10n.placesFilterNear),
              ]) ...[
                PlaceChip(
                  label: label,
                  selected: _filter == f,
                  radio: true,
                  onTap: () => setState(() => _filter = f),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.placeCount(rows.length),
                style: TextStyle(
                  color: c.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _sort = _Sort.values[(_sort.index + 1) % 3]),
              icon: const Icon(Icons.swap_vert, size: 18),
              label: Text(
                sortLabel,
                semanticsLabel: l10n.placesSortTooltip(sortLabel),
              ),
              style: TextButton.styleFrom(
                foregroundColor: c.ink2,
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              l10n.placesNoMatches,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.ink3, fontSize: 13),
            ),
          )
        else
          RowsCard(
            children: [
              for (final p in rows)
                _PlaceRow(
                  place: p,
                  stats: _stats[p.id],
                  onToday: _today.placeIds.contains(p.id),
                  now: _now,
                  onTap: () => _openDetail(p),
                ),
            ],
          ),
        if (archived.isNotEmpty) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => setState(() => _showArchived = !_showArchived),
              style: TextButton.styleFrom(
                foregroundColor: c.ink3,
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(
                _showArchived
                    ? l10n.placesHideArchived
                    : l10n.placesShowArchived(archived.length),
              ),
            ),
          ),
          if (_showArchived)
            RowsCard(
              children: [
                for (final p in archived)
                  _PlaceRow(
                    place: p,
                    stats: _stats[p.id],
                    onToday: false,
                    now: _now,
                    onTap: () => _openDetail(p),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.place,
    required this.stats,
    required this.onToday,
    required this.now,
    required this.onTap,
  });

  final Place place;
  final PlaceStats? stats;
  final bool onToday;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final like = stats?.likePercent;
    final last = stats?.lastVisit;
    final meta = placeMeta(l10n, place);
    final small = TextStyle(
      color: c.ink2,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            PlaceInitial(name: place.name, muted: place.isArchived),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (onToday) ...[
                        const SizedBox(width: 8),
                        PlaceBadge(label: l10n.placeOnTodaysList),
                      ],
                      if (place.isArchived) ...[
                        const SizedBox(width: 8),
                        PlaceBadge(label: l10n.placeArchivedBadge, muted: true),
                      ],
                    ],
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    children: [
                      if (travelText(l10n, place) case final travel?)
                        _Fact(
                          icon: travelIcon(place),
                          text: travel,
                          style: small,
                        ),
                      _Fact(
                        icon: Icons.thumb_up_alt_outlined,
                        text: like == null
                            ? l10n.placeLikeNew
                            : l10n.placeLikePercent(like),
                        style: small,
                      ),
                      _Fact(
                        icon: Icons.history,
                        text: lastVisitText(l10n, last, now),
                        style: small.copyWith(
                          color: isLongAgo(last, now) ? c.accentInk : c.ink2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: c.ink3),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text, required this.style});

  final IconData icon;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 12, color: style.color),
      const SizedBox(width: 4),
      Text(text, style: style),
    ],
  );
}

class _StarterView extends StatelessWidget {
  const _StarterView({
    required this.addedCount,
    required this.nearby,
    required this.failed,
    required this.isAdded,
    required this.onAdd,
  });

  final int addedCount;
  final List<GooglePlace>? nearby;
  final bool failed;
  final bool Function(GooglePlace) isAdded;
  final ValueChanged<GooglePlace> onAdd;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final count = addedCount.clamp(0, 5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(Icons.storefront_outlined, color: c.accent),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            l10n.placesEmptyTitle,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.placesEmptyBody,
          style: TextStyle(
            color: c.ink2,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.placesStarterProgress(count),
          style: TextStyle(
            color: c.ink,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: l10n.placesStarterProgress(count),
          excludeSemantics: true,
          child: Row(
            children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < count ? c.accent : c.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!failed && (nearby == null || nearby!.isNotEmpty)) ...[
          const SizedBox(height: 24),
          SectionLabel(l10n.placesStarterHeading),
          const SizedBox(height: 12),
          if (nearby == null)
            const Center(child: LunchlyLoader(size: 72))
          else
            RowsCard(
              children: [
                for (final g in nearby!)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                g.name,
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
                                googleMeta(context, g),
                                style: TextStyle(
                                  color: c.ink3,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _AddButton(
                          added: isAdded(g),
                          label: l10n.placeAddToListLabel(g.name),
                          onTap: () => onAdd(g),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.added,
    required this.label,
    required this.onTap,
  });

  final bool added;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: label,
      button: true,
      enabled: !added,
      excludeSemantics: true,
      child: OutlinedButton.icon(
        onPressed: added ? null : onTap,
        icon: Icon(added ? Icons.check : Icons.add, size: 16),
        label: Text(added ? l10n.placeAdded : l10n.placeAdd),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(80, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
          foregroundColor: c.accentInk,
          disabledForegroundColor: c.onAccent,
          backgroundColor: added ? c.accent : c.surface,
          side: BorderSide(color: added ? c.accent : c.border2, width: 1.5),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
