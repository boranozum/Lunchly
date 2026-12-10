import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand.dart';
import '../../core/result_route.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import 'place_edit_screen.dart';
import 'place_widgets.dart';
import 'places_repository.dart';

/// Add a place from Google (design boards 47–48): search near the office,
/// then confirm in a sheet with tags and "propose for today". Falls back to
/// adding by hand. Pops with true if anything was added, also when closed
/// by swipe-back.
class PlaceSearchScreen extends StatefulWidget {
  const PlaceSearchScreen({
    super.key,
    required this.group,
    required this.repository,
    required this.googleIdsInList,
    required this.today,
    this.closeOnPropose = false,
  });

  final Group group;
  final PlacesRepository repository;
  final Set<String> googleIdsInList;
  final TodayShortlist today;

  /// Opened from today's "Yer öner": go back to the poll once the place is
  /// proposed, since that was the point.
  final bool closeOnPropose;

  static Future<bool> push(
    BuildContext context, {
    required Group group,
    required PlacesRepository repository,
    required Set<String> googleIdsInList,
    required TodayShortlist today,
    bool closeOnPropose = false,
  }) async =>
      await Navigator.of(context).push<bool>(
        ResultPageRoute(
          pendingResult: false,
          builder: (_) => PlaceSearchScreen(
            group: group,
            repository: repository,
            googleIdsInList: googleIdsInList,
            today: today,
            closeOnPropose: closeOnPropose,
          ),
        ),
      ) ??
      false;

  @override
  State<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends State<PlaceSearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  String _searched = '';
  List<GooglePlace>? _results;
  bool _loading = false;
  bool _unavailable = false;
  late final Set<String> _inList = {...widget.googleIdsInList};
  late TodayShortlist _today = widget.today;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _search);
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.length < 2 || q == _searched) return;
    final lang = Localizations.localeOf(context).languageCode;
    setState(() {
      _loading = true;
      _searched = q;
    });
    try {
      final results = await widget.repository.searchGoogle(
        widget.group.id,
        q,
        lang,
      );
      if (!mounted || q != _searched) return;
      setState(() {
        _results = results;
        _unavailable = false;
      });
    } catch (_) {
      if (mounted) setState(() => _unavailable = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _import(GooglePlace g) async {
    final l10n = AppLocalizations.of(context);
    final canPropose = _today.openPollId != null && _today.myProposal == null;
    final choice = await showLunchlySheet<_ImportChoice>(
      context,
      builder: (_) => _ImportSheet(place: g, canPropose: canPropose),
    );
    if (choice == null || !mounted) return;
    try {
      final place = await widget.repository.add(
        widget.group.id,
        g.toDraft(tags: choice.tags),
      );
      if (!mounted) return;
      setPendingResult(context, true);
      setState(() => _inList.add(g.googlePlaceId));
      if (choice.propose && _today.openPollId != null) {
        await widget.repository.propose(_today.openPollId!, place.id);
        _today = TodayShortlist(
          openPollId: _today.openPollId,
          placeIds: {..._today.placeIds, place.id},
          myProposal: place.id,
        );
        if (!mounted) return;
        showMessage(context, l10n.placeProposedToast(place.name));
        if (widget.closeOnPropose) Navigator.pop(context, true);
      } else if (mounted) {
        showMessage(context, l10n.placeAddedToast(place.name));
      }
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    }
  }

  Future<void> _addManually() async {
    final place = await PlaceEditScreen.push(
      context,
      group: widget.group,
      repository: widget.repository,
      initialName: _query.text.trim(),
    );
    if (place != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final results = _results;

    return OnboardingScaffold(
      topBar: PlacesHeader(
        title: l10n.placesSearchTitle,
        subtitle: l10n.placesSearchSubtitle,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _query,
            autofocus: true,
            onChanged: _onChanged,
            onSubmitted: (_) => _search(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: l10n.placesSearchHint,
              prefixIcon: Icon(Icons.search, color: c.ink3),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: LunchlyLoader(size: 72)),
            )
          else if (_unavailable)
            Text(
              l10n.placesSearchUnavailable,
              style: TextStyle(color: c.ink2, fontSize: 13, height: 1.5),
            )
          else if (results != null && results.isEmpty)
            Text(
              l10n.placesSearchNone(_searched),
              style: TextStyle(color: c.ink3, fontSize: 13),
            )
          else if (results != null) ...[
            Text(
              l10n.placesSearchResults(_searched, results.length),
              style: TextStyle(
                color: c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            RowsCard(
              children: [
                for (final g in results)
                  _ResultRow(
                    place: g,
                    inList: _inList.contains(g.googlePlaceId),
                    onAdd: () => _import(g),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.placesSearchFooter,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
      footer: QuietTextButton(
        label: l10n.placesAddManually,
        prominent: true,
        onPressed: _addManually,
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.place,
    required this.inList,
    required this.onAdd,
  });

  final GooglePlace place;
  final bool inList;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  googleMeta(context, place),
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (place.address != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    place.address!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.ink3,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (inList)
            PlaceBadge(label: l10n.placeInList, muted: true)
          else
            IconButton.filled(
              tooltip: l10n.placeAddToListLabel(place.name),
              onPressed: onAdd,
              style: IconButton.styleFrom(
                backgroundColor: c.accentSoft,
                foregroundColor: c.accentInk,
              ),
              icon: const Icon(Icons.add),
            ),
        ],
      ),
    );
  }
}

class _ImportChoice {
  const _ImportChoice(this.tags, this.propose);
  final Set<PlaceTag> tags;
  final bool propose;
}

class _ImportSheet extends StatefulWidget {
  const _ImportSheet({required this.place, required this.canPropose});

  final GooglePlace place;
  final bool canPropose;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  final _tags = <PlaceTag>{};
  late bool _propose = widget.canPropose;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final g = widget.place;
    final rating = g.rating == null
        ? '—'
        : NumberFormat(
            '0.0',
            Localizations.localeOf(context).toLanguageTag(),
          ).format(g.rating);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(
            g.name,
            style: TextStyle(
              color: c.ink,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [l10n.placeImportFromGoogle, ?g.address].join(' · '),
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (i, (value, label)) in [
                // One travel tile, the way the group would go: a 36-minute
                // walk is beside the point when the place is over the
                // walking limit and the group drives.
                if (g.isDriven)
                  (
                    g.driveMinutes == null
                        ? '—'
                        : l10n.durationMinutes(g.driveMinutes!),
                    l10n.placeFactDrive,
                  )
                else
                  (
                    g.walkMinutes == null
                        ? '—'
                        : l10n.durationMinutes(g.walkMinutes!),
                    l10n.placeFactWalk,
                  ),
                (
                  g.priceLevel == null ? '—' : priceLabel(g.priceLevel!),
                  l10n.placeFactPrice,
                ),
                (rating, l10n.placeFactRating),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          label,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          FieldLabel(l10n.placeFieldTags),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in PlaceTag.values)
                PlaceChip(
                  label: tagLabel(l10n, t),
                  selected: _tags.contains(t),
                  onTap: () => setState(
                    () => _tags.contains(t) ? _tags.remove(t) : _tags.add(t),
                  ),
                ),
            ],
          ),
          if (widget.canPropose) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.placeAlsoPropose,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        l10n.placeAlsoProposeHint,
                        style: TextStyle(
                          color: c.ink3,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _propose,
                  onChanged: (v) => setState(() => _propose = v),
                  activeTrackColor: c.accent,
                  activeThumbColor: Colors.white,
                  inactiveTrackColor: c.border2,
                  inactiveThumbColor: Colors.white,
                  trackOutlineColor: const WidgetStatePropertyAll(
                    Colors.transparent,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          PrimaryCtaButton(
            label: l10n.placeAddToList,
            onPressed: () => Navigator.pop(
              context,
              _ImportChoice({..._tags}, widget.canPropose && _propose),
            ),
          ),
        ],
      ),
    );
  }
}
