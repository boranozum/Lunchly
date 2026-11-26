import 'package:material_ui/material_ui.dart';

import '../../core/result_route.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import 'place_widgets.dart';
import 'places_repository.dart';

/// Copy places from another of the user's groups (F-44, design boards
/// 103–106): pick the source group, untick what you don't want, add. Places
/// the group already has are shown as "Listede". Pops with the
/// [ImportResult], or null when closed without importing.
class PlaceImportScreen extends StatefulWidget {
  const PlaceImportScreen({
    super.key,
    required this.group,
    required this.repository,
    required this.sources,
    required this.targetPlaces,
    this.initialSourceId,
  });

  final Group group;
  final PlacesRepository repository;
  final List<ImportSource> sources;

  /// The group's own places, archived ones included (those can come back).
  final List<Place> targetPlaces;
  final String? initialSourceId;

  static Future<ImportResult?> push(
    BuildContext context, {
    required Group group,
    required PlacesRepository repository,
    required List<ImportSource> sources,
    required List<Place> targetPlaces,
    String? initialSourceId,
  }) => Navigator.of(context).push<ImportResult>(
    ResultPageRoute(
      builder: (_) => PlaceImportScreen(
        group: group,
        repository: repository,
        sources: sources,
        targetPlaces: targetPlaces,
        initialSourceId: initialSourceId,
      ),
    ),
  );

  @override
  State<PlaceImportScreen> createState() => _PlaceImportScreenState();
}

class _PlaceImportScreenState extends State<PlaceImportScreen> {
  late ImportSource _source =
      widget.sources
          .where((s) => s.groupId == widget.initialSourceId)
          .firstOrNull ??
      widget.sources.first;
  late Set<int> _selected = _allOf(_source);
  bool _busy = false;

  /// Already in this group's list (an archived match can be brought back,
  /// so it doesn't count).
  bool _inList(Place p) =>
      widget.targetPlaces.any((t) => !t.isArchived && samePlace(t, p));

  Set<int> _allOf(ImportSource s) => {
    for (final p in s.places)
      if (!_inList(p)) p.id,
  };

  void _pickSource(ImportSource s) => setState(() {
    _source = s;
    _selected = _allOf(s);
  });

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context);
    if (_selected.isEmpty) {
      showMessage(context, l10n.placesImportChooseFirst);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await widget.repository.importPlaces(
        widget.group.id,
        _selected.toList()..sort(),
      );
      if (mounted) Navigator.of(context).pop(result);
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e, st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final selectable = [
      for (final p in _source.places)
        if (!_inList(p)) p,
    ];
    final inList = [
      for (final p in _source.places)
        if (_inList(p)) p,
    ];
    final allSelected =
        selectable.isNotEmpty && _selected.length == selectable.length;

    return OnboardingScaffold(
      topBar: PlacesHeader(
        title: l10n.placesImportTitle,
        subtitle: l10n.placesImportSubtitle(widget.group.name),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.sources.length > 1) ...[
            Semantics(
              label: l10n.placesImportSourcesLabel,
              container: true,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in widget.sources) ...[
                      _SourceChip(
                        source: s,
                        selected: s.groupId == _source.groupId,
                        onTap: () => _pickSource(s),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          _OfficeNote(source: _source),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.placesImportSelected(
                    _selected.length,
                    selectable.length,
                  ),
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (selectable.isNotEmpty)
                TextButton(
                  onPressed: () => setState(
                    () => _selected = allSelected ? {} : _allOf(_source),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: c.accentInk,
                    textStyle: const TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(
                    allSelected
                        ? l10n.placesImportSelectNone
                        : l10n.placesImportSelectAll,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          RowsCard(
            children: [
              for (final p in selectable)
                _PickRow(
                  place: p,
                  showTime: _source.sameOffice,
                  selected: _selected.contains(p.id),
                  onChanged: (on) => setState(() {
                    _selected = {..._selected};
                    on ? _selected.add(p.id) : _selected.remove(p.id);
                  }),
                ),
              for (final p in inList)
                _PickRow(place: p, showTime: _source.sameOffice),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.placesImportFootnote,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
      footer: PrimaryCtaButton(
        label: _selected.isEmpty
            ? l10n.placesImportChooseCta
            : l10n.placesImportCta(_selected.length),
        dimmed: _selected.isEmpty,
        busy: _busy,
        onPressed: _import,
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.source,
    required this.selected,
    required this.onTap,
  });

  final ImportSource source;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? c.ink : c.surface,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? c.ink : c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  source.name,
                  style: TextStyle(
                    color: selected ? c.bg : c.ink2,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? c.bg : c.surface2,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${source.places.length}',
                    style: TextStyle(
                      color: selected ? c.ink : c.ink3,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

/// Whether travel times come along or get worked out again.
class _OfficeNote extends StatelessWidget {
  const _OfficeNote({required this.source});

  final ImportSource source;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final same = source.sameOffice;
    final distance = source.officeDistanceMeters;
    final title = same
        ? l10n.placesImportSameOfficeTitle
        : distance == null
        ? l10n.placesImportOtherOfficeTitle
        : l10n.placesImportFarOfficeTitle(distanceLabel(context, distance));
    final body = same
        ? l10n.placesImportSameOfficeBody
        : l10n.placesImportFarOfficeBody;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.place_outlined, size: 20, color: same ? c.live : c.warn),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: c.ink,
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

/// A source place: a checkbox row, or a greyed "Listede" row when the group
/// already has it ([onChanged] null).
class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.place,
    required this.showTime,
    this.selected = false,
    this.onChanged,
  });

  final Place place;
  final bool showTime;
  final bool selected;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = LunchlyColors.of(context);
    final inList = onChanged == null;
    final meta = [
      ?place.cuisine,
      if (showTime) ?travelText(l10n, place),
      if (place.priceLevel != null) priceLabel(place.priceLevel!),
      if (place.googlePlaceId == null) l10n.placesImportManual,
    ].join(' · ');

    final text = Expanded(
      child: Opacity(
        opacity: inList ? 0.6 : 1,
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
          ],
        ),
      ),
    );

    if (inList) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const SizedBox(width: 24),
            const SizedBox(width: 12),
            text,
            const SizedBox(width: 8),
            PlaceBadge(label: l10n.placesImportInList, muted: true),
          ],
        ),
      );
    }

    return Semantics(
      checked: selected,
      button: true,
      child: InkWell(
        onTap: () => onChanged!(!selected),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: selected ? c.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected ? c.accent : c.border2,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check, size: 16, color: c.onAccent)
                    : null,
              ),
              const SizedBox(width: 12),
              text,
            ],
          ),
        ),
      ),
    );
  }
}
