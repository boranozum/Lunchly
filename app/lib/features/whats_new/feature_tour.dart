import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import 'release_notes.dart';

/// What the tour's main buttons open. Each completes when the user comes
/// back, and the tour then goes on.
class TourActions {
  const TourActions({
    required this.onTransport,
    required this.onCarProfile,
    this.onGroupSheet,
  });

  /// Group settings › Ulaşım (admins). Each gets the tour's own context.
  final Future<void> Function(BuildContext context) onTransport;

  /// Profile › Araba.
  final Future<void> Function(BuildContext context) onCarProfile;

  /// The active group's sheet ("Genelde katılmıyorum").
  final Future<void> Function(BuildContext context)? onGroupSheet;
}

/// The pages of [notes]' tours that apply here: for this role, minus the
/// ones whose `skip_if` already holds. Oldest build first.
List<TourPage> tourPagesFor(
  List<ReleaseNote> notes, {
  required bool admin,
  required bool carSeatsEnabled,
  required bool hasCar,
}) => [
  for (final n in notes.reversed)
    for (final p in n.tour)
      if (p.isFor(admin: admin) &&
          !(p.skipIf == 'car_seats_enabled' && carSeatsEnabled) &&
          !(p.skipIf == 'has_car' && hasCar))
        p,
];

/// A big feature's tour (design 136–140): full-screen pages shown once after
/// an update, before the "Yenilikler" sheet. "Geç" skips straight to the
/// sheet; every page's main button does something.
class FeatureTourScreen extends StatefulWidget {
  const FeatureTourScreen({
    super.key,
    required this.pages,
    required this.note,
    required this.actions,
    required this.myName,
    this.group,
  });

  final List<TourPage> pages;

  /// The newest build being introduced, for the header.
  final ReleaseNote note;
  final TourActions actions;

  /// For the profile illustration.
  final String myName;

  /// The active group, for the watcher illustration.
  final Group? group;

  static Future<void> show(
    BuildContext context, {
    required List<TourPage> pages,
    required ReleaseNote note,
    required TourActions actions,
    required String myName,
    Group? group,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => FeatureTourScreen(
        pages: pages,
        note: note,
        actions: actions,
        myName: myName,
        group: group,
      ),
    ),
  );

  @override
  State<FeatureTourScreen> createState() => _FeatureTourScreenState();
}

class _FeatureTourScreenState extends State<FeatureTourScreen> {
  int _index = 0;
  bool _busy = false;

  TourPage get _page => widget.pages[_index];
  bool get _last => _index == widget.pages.length - 1;

  void _next() {
    if (_last) {
      Navigator.of(context).pop();
    } else {
      setState(() => _index++);
    }
  }

  Future<void> _primary() async {
    if (_busy) return;
    final action = switch (_page.action) {
      'transport' => widget.actions.onTransport,
      'car_profile' => widget.actions.onCarProfile,
      'group_sheet' => widget.actions.onGroupSheet,
      _ => null,
    };
    if (action != null) {
      setState(() => _busy = true);
      try {
        await action(context);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    if (mounted) _next();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final page = _page;
    final total = widget.pages.length;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${l10n.whatsNewTitle} · '
                      '${l10n.appVersion(widget.note.version, '${widget.note.build}')}',
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: c.ink2,
                      textStyle: const TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Text(l10n.tourSkip),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Illustration(
                      art: page.art,
                      myName: widget.myName,
                      group: widget.group,
                    ),
                    const SizedBox(height: 28),
                    Text(
                      page.text(lang, 'eyebrow'),
                      style: TextStyle(
                        color: c.accentInk,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.88,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      header: true,
                      child: Text(
                        page.text(lang, 'title'),
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.56,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      page.text(lang, 'body'),
                      style: TextStyle(
                        color: c.ink2,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (total > 1) ...[
                    Semantics(
                      label: l10n.tourPage(_index + 1, total),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < total; i++)
                            Container(
                              width: i == _index ? 20 : 6,
                              height: 6,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i == _index ? c.accent : c.border2,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  PrimaryCtaButton(
                    label: page.text(lang, 'cta'),
                    busy: _busy,
                    onPressed: _primary,
                  ),
                  // "Devam" pages need no second button.
                  if (page.action != 'next') ...[
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _busy ? null : _next,
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        foregroundColor: c.ink2,
                        textStyle: const TextStyle(
                          fontFamily: fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(_last ? l10n.tourMoreNews : l10n.tourLater),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.art, required this.myName, this.group});

  final String art;
  final String myName;
  final Group? group;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final carSeats = art == 'car_seats';
    final watcher = art == 'watcher';
    return Semantics(
      image: true,
      label: watcher
          ? l10n.tourArtWatcher
          : carSeats
          ? l10n.tourArtCarSeats
          : l10n.tourArtCarProfile,
      child: ExcludeSemantics(
        child: Container(
          height: 300,
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(28),
          ),
          alignment: Alignment.center,
          child: watcher
              // Scales down with large text instead of overflowing the box.
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _WatcherArt(group: group),
                  ),
                )
              : carSeats
              ? const _CarArt()
              : _ProfileArt(name: myName),
        ),
      ),
    );
  }
}

/// A top-down car: the picked driver, two passengers, two free seats.
class _CarArt extends StatelessWidget {
  const _CarArt();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);

    Widget seat(
      double w,
      double h, {
      Color? color,
      String? init,
      Widget? icon,
    }) => Container(
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(10),
        border: color == null ? Border.all(color: c.border2, width: 2) : null,
      ),
      child:
          icon ??
          (init == null
              ? null
              : Text(
                  init,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                )),
    );

    Widget tag(String eyebrow, String title, String sub, {required bool hot}) =>
        Container(
          width: 128,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: hot ? c.accentSoft : c.surface2,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: TextStyle(
                  color: hot ? c.accentInk : c.ink3,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.66,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: TextStyle(
                  color: hot ? c.accentInk : c.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                style: TextStyle(
                  color: hot ? c.accentInk : c.ink2,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 130,
          height: 236,
          padding: const EdgeInsets.fromLTRB(14, 56, 14, 0),
          decoration: BoxDecoration(
            color: c.surface2,
            border: Border.all(color: c.border2, width: 2),
            borderRadius: BorderRadius.circular(44),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  seat(
                    44,
                    44,
                    color: c.accent,
                    icon: Icon(Icons.trip_origin, color: c.onAccent, size: 24),
                  ),
                  seat(44, 44, color: const Color(0xFF7C3AED), init: 'A'),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  seat(30, 40, color: const Color(0xFF0F766E), init: 'M'),
                  seat(30, 40),
                  seat(30, 40),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            tag(l10n.tourArtDriver, 'Can', l10n.tourArtDriverSince, hot: true),
            const SizedBox(height: 10),
            tag(l10n.tourArtFreeSeats, '2', l10n.tourArtTapToSit, hot: false),
          ],
        ),
      ],
    );
  }
}

/// The profile's car row with 5 seats picked.
/// The group sheet's two rows, "Genelde katılmıyorum" on (design 158).
class _WatcherArt extends StatelessWidget {
  const _WatcherArt({this.group});

  final Group? group;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final group = this.group;

    Widget toggle(bool on) => Container(
      width: 44,
      height: 26,
      padding: const EdgeInsets.all(3),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: on ? c.accent : c.border2,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Container(
        width: 20,
        height: 20,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
      ),
    );

    Widget row(String title, String hint, bool on) => Container(
      padding: const EdgeInsets.all(12),
      decoration: on
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.accent, width: 2),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          toggle(on),
        ],
      ),
    );

    return SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.bg,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (group != null) ...[
                  Row(
                    children: [
                      GroupBadge(group: group, size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          group.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      row(l10n.joiningToday, l10n.joiningTodayHint, false),
                      row(l10n.awayByDefault, l10n.tourArtWatcherHint, true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            margin: const EdgeInsets.only(left: 14),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.visibility_outlined, size: 16, color: c.accentInk),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.tourArtWatcherChip,
                    style: TextStyle(
                      color: c.accentInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileArt extends StatelessWidget {
  const _ProfileArt({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final choices = [l10n.tourArtNoCar, '2', '4', '5', '7'];
    return Container(
      width: 286,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.accent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                  style: TextStyle(
                    color: c.onAccent,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      l10n.tourArtProfile,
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
          const SizedBox(height: 14),
          Text(
            l10n.tourArtCar,
            style: TextStyle(
              color: c.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, label) in choices.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: label == '5' ? c.accentSoft : c.surface,
                      border: Border.all(
                        color: label == '5' ? c.accent : c.border,
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: label == '5' ? c.accentInk : c.ink2,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.tourArtSeatsHint,
            style: TextStyle(
              color: c.ink3,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
