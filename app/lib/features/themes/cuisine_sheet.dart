import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import '../places/place_widgets.dart';
import 'cuisine.dart';

/// Picks a place's theme cuisines (design frames 170–172): all of them in
/// three groups, with a search that also knows dishes. Every tap counts right
/// away, so closing the sheet any way keeps the choice.
class CuisineSheet extends StatefulWidget {
  const CuisineSheet({super.key, required this.keys, required this.onChanged});

  final List<String> keys;
  final ValueChanged<List<String>> onChanged;

  static Future<void> show(
    BuildContext context, {
    required List<String> keys,
    required ValueChanged<List<String>> onChanged,
  }) => showLunchlySheet<void>(
    context,
    builder: (_) => CuisineSheet(keys: keys, onChanged: onChanged),
  );

  @override
  State<CuisineSheet> createState() => _CuisineSheetState();
}

class _CuisineSheetState extends State<CuisineSheet> {
  late List<String> _keys = widget.keys;
  String _query = '';

  bool get _full => _keys.length >= Cuisine.maxPerPlace;

  void _toggle(Cuisine cuisine) {
    final on = _keys.contains(cuisine.key);
    if (!on && _full) {
      showMessage(
        context,
        AppLocalizations.of(context).themeCuisineLimit(Cuisine.maxPerPlace),
      );
      return;
    }
    setState(
      () => _keys = [
        for (final k in _keys)
          if (k != cuisine.key) k,
        if (!on) cuisine.key,
      ],
    );
    widget.onChanged(_keys);
  }

  /// What the chip says while searching: the name, with the dish that
  /// matched ("Mersin · tantuni"); null when nothing matches.
  String? _match(AppLocalizations l10n, Cuisine cuisine, String query) {
    final label = cuisine.label(l10n);
    if (query.isEmpty || wordStartsWith(label, query)) return label;
    for (final dish in cuisine.dishes(l10n)) {
      if (wordStartsWith(dish, query)) return '$label · $dish';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final query = foldTurkish(_query.trim());
    final groups = [
      for (final (group, title) in [
        (CuisineGroup.turkiye, l10n.themeCuisineGroupTurkiye),
        (CuisineGroup.world, l10n.themeCuisineGroupWorld),
        (CuisineGroup.food, l10n.themeCuisineGroupFood),
      ])
        (
          title,
          [
            for (final cuisine in Cuisine.values)
              if (cuisine.group == group)
                if (_match(l10n, cuisine, query) case final label?)
                  (cuisine, label),
          ],
        ),
    ];
    final none = groups.every((g) => g.$2.isEmpty);

    final heading = Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.placeFieldThemeCuisine,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.48,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  '${_keys.length}/${Cuisine.maxPerPlace}',
                  style: TextStyle(
                    color: _full ? c.accentInk : c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _full
                ? l10n.themeCuisineSheetFull(Cuisine.maxPerPlace)
                : l10n.themeCuisineSheetHint(Cuisine.maxPerPlace),
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: l10n.themeCuisineSearch,
              prefixIcon: Icon(Icons.search, color: c.ink3),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
    final list = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (none) ...[
            const SizedBox(height: 24),
            Text(
              l10n.themeCuisineNotFound(_query.trim()),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.themeCuisineNotFoundHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ],
          for (final (title, cuisines) in groups)
            if (cuisines.isNotEmpty) ...[
              SectionLabel(title),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (cuisine, label) in cuisines)
                    Opacity(
                      opacity: _full && !_keys.contains(cuisine.key) ? 0.45 : 1,
                      child: PlaceChip(
                        label: label,
                        selected: _keys.contains(cuisine.key),
                        onTap: () => _toggle(cuisine),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
        ],
      ),
    );
    final done = Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: PrimaryCtaButton(
        label: l10n.done,
        onPressed: () => Navigator.pop(context),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      // Always full height: searching must not make the sheet jump.
      child: Column(
        children: [
          // At accessibility sizes the heading would leave no room for the
          // list, so it scrolls along.
          if (!isLargeText(context)) heading,
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: isLargeText(context)
                  ? Column(children: [heading, list])
                  : list,
            ),
          ),
          done,
        ],
      ),
    );
  }
}
