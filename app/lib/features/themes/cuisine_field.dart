import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/onboarding_widgets.dart';
import 'cuisine.dart';
import 'cuisine_sheet.dart';

/// "Tema mutfağı" on the place edit screen (design frames 168–169): the
/// cuisines a themed day can pick the place for.
class CuisineField extends StatelessWidget {
  const CuisineField({super.key, required this.keys, required this.onChanged});

  final List<String> keys;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final full = keys.length >= Cuisine.maxPerPlace;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(l10n.placeFieldThemeCuisine),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in keys)
              if (Cuisine.fromKey(key) case final cuisine?)
                _PickedChip(
                  label: cuisine.label(l10n),
                  onRemove: () => onChanged([
                    for (final k in keys)
                      if (k != key) k,
                  ]),
                ),
            Semantics(
              button: true,
              label: full
                  ? l10n.themeCuisineChangeLabel
                  : l10n.themeCuisineAddLabel,
              excludeSemantics: true,
              child: Material(
                color: c.surface,
                shape: StadiumBorder(side: BorderSide(color: c.border2)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => CuisineSheet.show(
                    context,
                    keys: keys,
                    onChanged: onChanged,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 36),
                    child: Padding(
                      padding: EdgeInsets.only(left: full ? 14 : 12, right: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!full) ...[
                            Icon(Icons.add, size: 16, color: c.accentInk),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            full
                                ? l10n.themeCuisineChange
                                : l10n.themeCuisineAdd,
                            style: TextStyle(
                              color: c.accentInk,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A chosen cuisine with an × to take it off.
class _PickedChip extends StatelessWidget {
  const _PickedChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Material(
      color: c.ink,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: c.bg,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Tooltip(
            message: AppLocalizations.of(context).themeCuisineRemove(label),
            child: InkWell(
              onTap: onRemove,
              child: SizedBox.square(
                dimension: 36,
                child: Icon(Icons.close, size: 16, color: c.bg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
