import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import 'places_repository.dart';

/// Opens directions to a place in the maps app (or the browser): walking,
/// or driving for places the group drives to.
Future<void> openDirections(Place place) async {
  final query = place.lat != null && place.lng != null
      ? '${place.lat},${place.lng}'
      : place.name;
  final uri = Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': query,
    'travelmode': place.isDriven ? 'driving' : 'walking',
    if (place.googlePlaceId != null)
      'destination_place_id': place.googlePlaceId!,
  });
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// "6 dk" for a walk, "8 dk araba" for a drive, "Arabayla" for a drive of
/// unknown length; null when nothing is known.
String? travelText(AppLocalizations l10n, Place p) {
  final minutes = p.travelMinutes;
  if (!p.isDriven) {
    return minutes == null ? null : l10n.durationMinutes(minutes);
  }
  return minutes == null ? l10n.travelByCar : l10n.travelDriveMinutes(minutes);
}

/// Walking or car icon for how the group gets to [p].
IconData travelIcon(Place p) =>
    p.isDriven ? Icons.directions_car_outlined : Icons.directions_walk;

/// The word under a travel time in stat tiles: "yürüme" or "araba".
String travelStatLabel(AppLocalizations l10n, Place p) =>
    p.isDriven ? l10n.placeStatDrive : l10n.placeStatWalk;

String priceLabel(int level) => '₺' * level.clamp(1, 4);

String tagLabel(AppLocalizations l10n, PlaceTag tag) => switch (tag) {
  PlaceTag.fast => l10n.placeTagFast,
  PlaceTag.vegetarianFriendly => l10n.placeTagVegetarian,
  PlaceTag.takeaway => l10n.placeTagTakeaway,
  PlaceTag.cozy => l10n.placeTagCozy,
};

/// "3 gün önce", "2 hafta önce", "hiç gidilmedi".
String lastVisitText(AppLocalizations l10n, DateTime? last, DateTime today) {
  if (last == null) return l10n.placeNeverVisited;
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(last.year, last.month, last.day)).inDays;
  if (days <= 0) return l10n.placeVisitedToday;
  if (days == 1) return l10n.placeVisitedYesterday;
  if (days < 14) return l10n.placeDaysAgo(days);
  return l10n.placeWeeksAgo((days / 7).round());
}

/// Not visited for two weeks or more (or never): the "rotation" idea, F-40.
bool isLongAgo(DateTime? last, DateTime today) =>
    last == null || today.difference(last).inDays >= 14;

/// "Köfte · ₺₺ · Hızlı, Paket"
String placeMeta(AppLocalizations l10n, Place p) => [
  if (p.cuisine != null) p.cuisine!,
  if (p.priceLevel != null) priceLabel(p.priceLevel!),
  if (p.tags.isNotEmpty)
    [
      for (final t in PlaceTag.values)
        if (p.tags.contains(t)) tagLabel(l10n, t),
    ].join(', '),
].join(' · ');

/// "650 m" / "1,4 km"
String distanceLabel(BuildContext context, int meters) {
  if (meters < 1000) return '$meters m';
  final km = NumberFormat(
    '0.0',
    Localizations.localeOf(context).toLanguageTag(),
  ).format(meters / 1000);
  return '$km km';
}

/// "Köfte · Google 4,6 · 650 m · 8 dk", or "… · 4,4 km · 15 dk araba" for a
/// place the group would drive to.
String googleMeta(BuildContext context, GooglePlace g) {
  final l10n = AppLocalizations.of(context);
  final rating = g.rating == null
      ? null
      : NumberFormat(
          '0.0',
          Localizations.localeOf(context).toLanguageTag(),
        ).format(g.rating);
  return [
    if (g.cuisine != null) g.cuisine!,
    if (rating != null) 'Google $rating',
    if (g.distanceMeters != null) distanceLabel(context, g.distanceMeters!),
    if (g.travelMode == TravelMode.drive && g.driveMinutes != null)
      l10n.travelDriveMinutes(g.driveMinutes!)
    else if (g.walkMinutes != null)
      l10n.durationMinutes(g.walkMinutes!),
  ].join(' · ');
}

/// Back button, centred title and subtitle, optional action (design header).
class PlacesHeader extends StatelessWidget {
  const PlacesHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 44,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.maybePop(context),
              icon: Icon(Icons.chevron_left, size: 26, color: c.ink2),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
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
          const SizedBox(width: 4),
          SizedBox.square(dimension: 44, child: action),
        ],
      ),
    );
  }
}

/// Rounded-square initial for a place.
class PlaceInitial extends StatelessWidget {
  const PlaceInitial({super.key, required this.name, this.muted = false});

  final String name;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final trimmed = name.trim();
    var first = trimmed.isEmpty ? '?' : trimmed.characters.first;
    if (Localizations.localeOf(context).languageCode == 'tr' && first == 'i') {
      first = 'İ';
    }
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: muted ? c.surface2 : c.accentSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        first.toUpperCase(),
        style: TextStyle(
          color: muted ? c.ink3 : c.accentInk,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Toggle chip (filters, tags).
class PlaceChip extends StatelessWidget {
  const PlaceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.radio = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Exclusive choice (filters) rather than a toggle (tags).
  final bool radio;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: radio,
      child: Material(
        color: selected ? c.ink : c.surface,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? c.ink : c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            // As wide as the label, also inside a Wrap.
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? c.bg : c.ink2,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small pill label ("Bugün listede", "Arşivde").
class PlaceBadge extends StatelessWidget {
  const PlaceBadge({super.key, required this.label, this.muted = false});

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: muted ? c.surface2 : c.accentSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: muted ? c.ink3 : c.accentInk,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Section heading in the design's small caps style.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: TextStyle(
        color: LunchlyColors.of(context).ink3,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.88,
      ),
    ),
  );
}

/// White rounded card holding rows separated by hairlines.
class RowsCard extends StatelessWidget {
  const RowsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}
