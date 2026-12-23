import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import '../themes/cuisine_field.dart';
import 'place_widgets.dart';
import 'places_repository.dart';

/// Edit a place, or add one by hand (design board 46). Any member can edit
/// (F-43). Pops with the saved place, or null.
class PlaceEditScreen extends StatefulWidget {
  const PlaceEditScreen({
    super.key,
    required this.group,
    required this.repository,
    this.place,
    this.initialName,
  });

  final Group group;
  final PlacesRepository repository;

  /// The place to edit; null to add a new one.
  final Place? place;

  /// Prefills the name when adding (e.g. from a search with no results).
  final String? initialName;

  static Future<Place?> push(
    BuildContext context, {
    required Group group,
    required PlacesRepository repository,
    Place? place,
    String? initialName,
  }) => Navigator.of(context).push<Place>(
    MaterialPageRoute(
      builder: (_) => PlaceEditScreen(
        group: group,
        repository: repository,
        place: place,
        initialName: initialName,
      ),
    ),
  );

  @override
  State<PlaceEditScreen> createState() => _PlaceEditScreenState();
}

class _PlaceEditScreenState extends State<PlaceEditScreen> {
  static const _maxMinutes = 120;

  late final _name = TextEditingController(
    text: widget.place?.name ?? widget.initialName ?? '',
  );
  late final _cuisine = TextEditingController(text: widget.place?.cuisine);
  late final _note = TextEditingController(text: widget.place?.notes);
  late int _walk = widget.place?.walkMinutes ?? 5;
  late int? _drive = widget.place?.driveMinutes;
  late TravelMode? _mode = widget.place?.fixedTravelMode;
  late int? _price = widget.place?.priceLevel;
  late final Set<PlaceTag> _tags = {...?widget.place?.tags};

  /// "Tema mutfağı"; null until the user changes it.
  List<String>? _cuisineKeys;
  String? _nameError;
  bool _busy = false;

  bool get _isNew => widget.place == null;

  @override
  void dispose() {
    _name.dispose();
    _cuisine.dispose();
    _note.dispose();
    super.dispose();
  }

  PlaceDraft get _draft => PlaceDraft(
    name: _name.text,
    cuisine: _cuisine.text,
    walkMinutes: _walk,
    driveMinutes: _drive,
    fixedTravelMode: _mode,
    priceLevel: _price,
    tags: _tags,
    cuisineKeys: _cuisineKeys,
    notes: _note.text,
  );

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = l10n.fieldRequired);
      return;
    }
    setState(() => _busy = true);
    try {
      final saved = _isNew
          ? await widget.repository.add(widget.group.id, _draft)
          : await widget.repository.update(widget.place!.id, _draft);
      if (!mounted) return;
      showMessage(
        context,
        _isNew ? l10n.placeAddedToast(saved.name) : l10n.placeSavedToast,
      );
      Navigator.pop(context, saved);
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleArchived() async {
    final place = widget.place!;
    final l10n = AppLocalizations.of(context);
    final archive = !place.isArchived;
    setState(() => _busy = true);
    try {
      await widget.repository.setArchived(place.id, archive);
      if (!mounted) return;
      showMessage(
        context,
        archive
            ? l10n.placeArchivedToast(place.name)
            : l10n.placeRestoredToast(place.name),
      );
      Navigator.pop(
        context,
        Place(
          id: place.id,
          name: place.name,
          cuisine: place.cuisine,
          walkMinutes: place.walkMinutes,
          driveMinutes: place.driveMinutes,
          fixedTravelMode: place.fixedTravelMode,
          travelMode: place.travelMode,
          priceLevel: place.priceLevel,
          tags: place.tags,
          cuisineKeys: place.cuisineKeys,
          googlePlaceId: place.googlePlaceId,
          lat: place.lat,
          lng: place.lng,
          notes: place.notes,
          isArchived: archive,
        ),
      );
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final place = widget.place;
    final fromGoogle = place?.googlePlaceId != null;

    return OnboardingScaffold(
      topBar: PlacesHeader(
        title: _isNew ? l10n.placeNewTitle : l10n.placeEditTitle,
        subtitle: l10n.placeEditSubtitle,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(l10n.placeFieldName),
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
            decoration: InputDecoration(errorText: _nameError, counterText: ''),
          ),
          const SizedBox(height: 16),
          FieldLabel(l10n.placeFieldCuisine),
          const SizedBox(height: 8),
          TextField(
            controller: _cuisine,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(counterText: ''),
          ),
          if (widget.group.themesEnabled) ...[
            const SizedBox(height: 16),
            CuisineField(
              keys: _cuisineKeys ?? place?.cuisineKeys ?? const [],
              onChanged: (keys) => setState(() => _cuisineKeys = keys),
            ),
          ],
          const SizedBox(height: 16),
          _MinutesRow(
            label: l10n.placeFieldWalk,
            hint: !fromGoogle
                ? null
                : _walk == place!.walkMinutes
                ? l10n.placeWalkAuto
                : l10n.placeWalkManual,
            minutes: _walk,
            lessTooltip: l10n.placeWalkLess,
            moreTooltip: l10n.placeWalkMore,
            onLess: _walk > 0 ? () => setState(() => _walk--) : null,
            onMore: _walk < _maxMinutes ? () => setState(() => _walk++) : null,
          ),
          const SizedBox(height: 16),
          _MinutesRow(
            label: l10n.placeFieldDrive,
            hint: !fromGoogle || _drive == null
                ? null
                : _drive == place!.driveMinutes
                ? l10n.placeWalkAuto
                : l10n.placeWalkManual,
            minutes: _drive,
            lessTooltip: l10n.placeDriveLess,
            moreTooltip: l10n.placeDriveMore,
            onLess: (_drive ?? 0) > 1
                ? () => setState(() => _drive = _drive! - 1)
                : null,
            onMore: (_drive ?? 0) < _maxMinutes
                ? () => setState(() => _drive = (_drive ?? 4) + 1)
                : null,
          ),
          const SizedBox(height: 16),
          FieldLabel(l10n.placeFieldTravelMode),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (mode, label) in [
                (null, l10n.placeTravelAuto),
                (TravelMode.walk, l10n.placeTravelWalk),
                (TravelMode.drive, l10n.placeTravelDrive),
              ])
                PlaceChip(
                  label: label,
                  selected: _mode == mode,
                  radio: true,
                  onTap: () => setState(() => _mode = mode),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            switch (_mode) {
              null => l10n.placeTravelAutoHint,
              TravelMode.walk => l10n.placeTravelWalkHint,
              TravelMode.drive => l10n.placeTravelDriveHint,
            },
            style: TextStyle(
              color: c.ink3,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: FieldLabel(l10n.placeFieldPrice)),
              for (var level = 1; level <= 4; level++) ...[
                if (level > 1) const SizedBox(width: 6),
                PlaceChip(
                  label: priceLabel(level),
                  selected: _price == level,
                  radio: true,
                  onTap: () =>
                      setState(() => _price = _price == level ? null : level),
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
          const SizedBox(height: 16),
          FieldLabel(l10n.placeFieldNote),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 5,
            maxLength: 300,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textCapitalization: TextCapitalization.sentences,
          ),
          if (fromGoogle) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.link, color: c.ink2, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.placeLinkedToGoogle,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          l10n.placeLinkedToGoogleHint,
                          style: TextStyle(
                            color: c.ink3,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (place != null) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _busy ? null : _toggleArchived,
                style: TextButton.styleFrom(
                  foregroundColor: place.isArchived ? c.ink2 : c.veto,
                  textStyle: const TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(
                  place.isArchived ? l10n.placeUnarchive : l10n.placeArchive,
                ),
              ),
            ),
          ],
        ],
      ),
      footer: PrimaryCtaButton(
        label: l10n.placeSave,
        busy: _busy,
        onPressed: _save,
      ),
    );
  }
}

/// A label with − minutes + (walking and driving time).
class _MinutesRow extends StatelessWidget {
  const _MinutesRow({
    required this.label,
    required this.hint,
    required this.minutes,
    required this.lessTooltip,
    required this.moreTooltip,
    required this.onLess,
    required this.onMore,
  });

  final String label;
  final String? hint;

  /// Null shows a dash (not known yet).
  final int? minutes;
  final String lessTooltip;
  final String moreTooltip;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FieldLabel(label),
              if (hint != null) ...[
                const SizedBox(height: 2),
                Text(
                  hint!,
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
        _StepButton(icon: Icons.remove, tooltip: lessTooltip, onTap: onLess),
        SizedBox(
          width: 64,
          child: Semantics(
            liveRegion: true,
            child: Text(
              minutes == null ? '—' : l10n.durationMinutes(minutes!),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        _StepButton(icon: Icons.add, tooltip: moreTooltip, onTap: onMore),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        side: BorderSide(color: c.border),
        backgroundColor: c.surface,
      ),
      icon: Icon(icon, size: 20, color: c.ink),
    );
  }
}
