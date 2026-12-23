import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import '../poll/poll_repository.dart' show dateOnly;
import 'place_detail_screen.dart';
import 'place_import_screen.dart';
import 'place_search_screen.dart';
import 'place_widgets.dart';
import 'places_repository.dart';
import '../rating/rating_format.dart';

enum _Filter { all, longAgo, favourites, vegetarian, near, noCuisine }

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

  /// The user's other groups with places to copy (F-44); empty until loaded
  /// or when there are none.
  List<ImportSource> _sources = const [];

  /// Places copied in this visit ("Yeni"), and those still waiting for
  /// routed travel times.
  final _justImported = <int>{};
  final _pendingTravel = <int>{};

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
      if (first) {
        unawaited(_fillTravelTimes());
        unawaited(_loadSources());
      }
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

  /// Other groups to import from; failing here only hides the option.
  Future<void> _loadSources() async {
    try {
      final sources = await _repo.fetchImportSources(widget.group.id);
      if (mounted) setState(() => _sources = sources);
    } catch (_) {}
  }

  /// "Mekân ekle": Google search, or a choice when other groups have places.
  Future<void> _openAdd() async {
    if (_sources.isEmpty) return _openSearch();
    final choice = await showLunchlySheet<bool>(
      context,
      builder: (_) => const _AddChoiceSheet(),
    );
    if (!mounted || choice == null) return;
    choice ? await _openImport() : await _openSearch();
  }

  Future<void> _openImport([String? sourceId]) async {
    final l10n = AppLocalizations.of(context);
    final result = await PlaceImportScreen.push(
      context,
      group: widget.group,
      repository: _repo,
      sources: _sources,
      targetPlaces: _places ?? const [],
      initialSourceId: sourceId,
    );
    if (result == null || !mounted) return;
    showMessage(
      context,
      result.added == 0
          ? l10n.placesImportNothingNew
          : [
              l10n.placesImportAdded(result.added),
              if (result.skipped > 0) l10n.placesImportSkipped(result.skipped),
            ].join(' '),
    );
    _justImported.addAll([...result.imported, ...result.restored]);
    await _load();
    if (!mounted) return;
    final places = _places ?? const <Place>[];
    if (places.where((p) => !p.isArchived).length >= 5) {
      setState(() => _starter = false);
    }
    unawaited(_loadSources());

    // Copied from a group with another office: work out times from ours.
    final needTimes = [
      for (final p in places)
        if (result.imported.contains(p.id) &&
            p.lat != null &&
            p.lng != null &&
            p.walkMinutes == null &&
            p.driveMinutes == null)
          p.id,
    ];
    if (needTimes.isEmpty) return;
    setState(() => _pendingTravel.addAll(needTimes));
    await _repo.refreshTravelTimesInBatches(widget.group.id, needTimes);
    if (!mounted) return;
    setState(() => _pendingTravel.removeAll(needTimes));
    await _load();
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
              _Filter.favourites => (_stats[p.id]?.averageStars ?? 0) >= 4,
              _Filter.vegetarian => p.tags.contains(
                PlaceTag.vegetarianFriendly,
              ),
              _Filter.near => !p.isDriven && (p.walkMinutes ?? 999) <= 5,
              _Filter.noCuisine => p.cuisineKeys.isEmpty,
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
          (a, b) => (_stats[b.id]?.averageStars ?? -1).compareTo(
            _stats[a.id]?.averageStars ?? -1,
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
        sources: _sources,
        targetPlaces: places,
        onOpenSource: (s) => _openImport(s.groupId),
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
        onPressed: _starter ? _openSearch : _openAdd,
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
                // Places no theme can pick yet (F-45).
                if (widget.group.themesEnabled)
                  (_Filter.noCuisine, l10n.placesFilterNoCuisine),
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
                  isNew: _justImported.contains(p.id),
                  travelPending: _pendingTravel.contains(p.id),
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
    this.isNew = false,
    this.travelPending = false,
  });

  final Place place;
  final PlaceStats? stats;
  final bool onToday;

  /// Just copied from another group.
  final bool isNew;

  /// Routed travel times are being worked out.
  final bool travelPending;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final stars = stats?.averageStars;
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
                      if (isNew) ...[
                        const SizedBox(width: 8),
                        PlaceBadge(label: l10n.placeBadgeNew),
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
                      if (travelPending)
                        Text(
                          l10n.placeTravelPending,
                          style: small.copyWith(color: c.ink3),
                        )
                      else if (travelText(l10n, place) case final travel?)
                        _Fact(
                          icon: travelIcon(place),
                          text: travel,
                          style: small,
                        ),
                      _Fact(
                        icon: Icons.star_outline_rounded,
                        text: stars == null
                            ? l10n.placeLikeNew
                            : formatStarAverage(l10n, stars),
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
    this.sources = const [],
    this.targetPlaces = const [],
    this.onOpenSource,
  });

  final List<ImportSource> sources;
  final List<Place> targetPlaces;
  final ValueChanged<ImportSource>? onOpenSource;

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
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 24),
          SectionLabel(l10n.placesImportSection),
          const SizedBox(height: 12),
          RowsCard(
            children: [
              for (final s in sources)
                _SourceRow(
                  source: s,
                  missing: s.places
                      .where(
                        (p) => !targetPlaces.any(
                          (t) => !t.isArchived && samePlace(t, p),
                        ),
                      )
                      .length,
                  onTap: () => onOpenSource?.call(s),
                ),
            ],
          ),
        ],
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

/// One of the user's other groups in the starter's "Diğer gruplarından".
class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.source,
    required this.missing,
    required this.onTap,
  });

  final ImportSource source;
  final int missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.placesImportPickLabel(source.name),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              PlaceInitial(name: source.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.name,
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
                      '${l10n.placeCount(source.places.length)} · '
                      '${l10n.placesImportMissing(missing)}',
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
              ExcludeSemantics(child: PlaceBadge(label: l10n.placesImportPick)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Mekân ekle" when other groups have places (design board 102): pops with
/// true for importing, false for Google search.
class _AddChoiceSheet extends StatelessWidget {
  const _AddChoiceSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    Widget option({
      required IconData icon,
      required String title,
      required String body,
      required bool value,
    }) => Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(value),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: c.accentInk, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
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
                      body,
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
      ),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.border2,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                l10n.placesAdd,
                style: TextStyle(
                  color: c.ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.48,
                ),
              ),
            ),
            const SizedBox(height: 16),
            option(
              icon: Icons.search,
              title: l10n.placesAddChoiceSearch,
              body: l10n.placesAddChoiceSearchBody,
              value: false,
            ),
            const SizedBox(height: 8),
            option(
              icon: Icons.copy_all_outlined,
              title: l10n.placesAddChoiceImport,
              body: l10n.placesAddChoiceImportBody,
              value: true,
            ),
          ],
        ),
      ),
    );
  }
}
