import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../home/car_sheet.dart';
import 'poll_repository.dart';
import 'score_format.dart';
import 'today_controller.dart';
import 'today_view.dart' show AvatarStack, hhmmOf;

/// "Can’ın", "Ayşe’nin": the Turkish genitive of a name, by vowel harmony.
String turkishGenitive(String name) {
  const vowels = 'aeıioöuü';
  final lower = name.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  String? last;
  for (final ch in lower.split('').reversed) {
    if (vowels.contains(ch)) {
      last = ch;
      break;
    }
  }
  final v = switch (last) {
    'a' || 'ı' => 'ı',
    'o' || 'u' => 'u',
    'ö' || 'ü' => 'ü',
    _ => 'i',
  };
  final endsInVowel =
      lower.isNotEmpty && vowels.contains(lower[lower.length - 1]);
  return '$name’${endsInVowel ? 'n$v' : v}n';
}

/// "Can’ın arabası" / "Can's car"; "Senin araban" for the user.
String carTitle(AppLocalizations l10n, String name, {required bool mine}) {
  if (mine) return l10n.carOfYou;
  return l10n.carOf(
    l10n.localeName.startsWith('tr') ? turkishGenitive(name) : "$name's",
  );
}

/// Why closing picked [car]; null when every car was needed (F-35: no
/// reason when there was no choice).
String? driverReason(
  AppLocalizations l10n,
  CarDriver car,
  DateTime today, {
  required bool mine,
}) {
  final days = car.lastDrove == null
      ? null
      : dateOnly(today).difference(dateOnly(car.lastDrove!)).inDays;
  return switch (car.rule) {
    DriverRule.onlyCars => null,
    DriverRule.lastDrove when days == null =>
      mine ? l10n.driverReasonNever : l10n.carReasonNever,
    DriverRule.lastDrove =>
      mine ? l10n.driverReasonDays(days!) : l10n.carReasonDays(days!),
    DriverRule.fewestDrives =>
      mine ? l10n.driverReasonFewest : l10n.carReasonFewest,
    DriverRule.random => mine ? l10n.driverReasonRandom : l10n.carReasonRandom,
  };
}

/// The compact winner on a day the group drives (design 119): "BUGÜN
/// DIŞARIDAYIZ · ARABAYLA", the place, minutes by car and points.
class CarDayHero extends StatelessWidget {
  const CarDayHero({super.key, required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final poll = controller.snapshot!.poll!;
    final place = controller.candidateFor(poll.winnerPlaceId ?? -1)?.place;
    final minutes = place?.driveMinutes;
    return CompactHero(
      icon: Icons.directions_car_filled_outlined,
      eyebrow: l10n.resultDriveEyebrow,
      title: place?.name ?? '—',
      sub: [
        if (minutes != null) l10n.carDriveMinutes(minutes),
        pointsText(l10n, controller.scoreOf(poll.winnerPlaceId ?? -1)),
      ].join(' · '),
    );
  }
}

/// A one-row result card: an icon in an accent circle, an eyebrow, a title
/// and a line under it (design 119, 121).
class CompactHero extends StatelessWidget {
  const CompactHero({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.sub,
  });

  final IconData icon;
  final String eyebrow, title, sub;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            child: Icon(icon, size: 24, color: c.onAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  style: TextStyle(
                    color: c.accentInk,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.88,
                  ),
                ),
                const SizedBox(height: 2),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub,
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
        ],
      ),
    );
  }
}

/// The cars on the result of a day the group drives (F-35, design 119–128):
/// the driver's banner, "Yola çıkıyoruz" once pressed, a seat map per car in
/// two columns (tap a free seat to sit, yours to get up), the legend, who has
/// no seat yet, and "Bugün gelmiyorum". Drivers act from [CarDriverFooter].
class CarsSection extends StatefulWidget {
  const CarsSection({
    super.key,
    required this.controller,
    required this.repository,
    this.isAdmin = false,
  });

  final TodayController controller;
  final GroupRepository repository;
  final bool isAdmin;

  @override
  State<CarsSection> createState() => _CarsSectionState();
}

class _CarsSectionState extends State<CarsSection> {
  bool _busy = false;

  /// The row of cars; made on the first layout so it opens on the user's
  /// car (as driver or passenger) when that one is off screen.
  ScrollController? _carsScroll;

  @override
  void dispose() {
    _carsScroll?.dispose();
    super.dispose();
  }

  ScrollController _carsScrollFor(double cardWidth, double gap, double view) {
    final existing = _carsScroll;
    if (existing != null) return existing;
    final cars = _c.cars;
    final me = _c.myId;
    final index = cars.drivers.indexWhere(
      (d) => d.userId == me || cars.seatOf(me)?.driverId == d.userId,
    );
    final n = cars.drivers.length;
    final max = math.max(0.0, n * cardWidth + (n - 1) * gap - view);
    // Already in view: stay at the start.
    final visible = index >= 0 && (index + 1) * cardWidth + index * gap <= view;
    final offset = index < 0 || visible
        ? 0.0
        : math.min(max, index * (cardWidth + gap));
    return _carsScroll = ScrollController(initialScrollOffset: offset);
  }

  TodayController get _c => widget.controller;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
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
    final cars = _c.cars;
    final me = _c.myId;
    final myCar = cars.driver(me);
    final going = cars.isGoing(me);
    final poll = _c.snapshot!.poll!;
    String nameOf(String? id) =>
        id == me ? l10n.you : _c.memberById(id)?.displayName ?? '—';
    final unseated = cars.unseated;
    final departed = poll.departedAt;
    final autoSeated = [
      for (final s in cars.seats)
        if (s.auto) s.userId,
    ];

    // Every car is drawn as long as the longest one today, with room for the
    // same number of reason lines, so the cards line up.
    final bodyRows = cars.drivers.fold(1, (m, d) => math.max(m, d.rows.length));
    final today = _c.clock();
    final reasonLines = cars.drivers.any(
      (d) =>
          d.userId != me && driverReason(l10n, d, today, mine: false) != null,
    );
    final carCards = [
      for (final car in cars.drivers)
        _CarCard(
          car: car,
          bodyRows: bodyRows,
          reserveReason: reasonLines,
          controller: _c,
          repository: widget.repository,
          onSeat: myCar != null || _busy
              ? null
              : (seat) => _run(() => _c.takeSeat(car.userId, seat)),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (myCar != null) ...[
          _Banner(
            icon: Icons.directions_car_filled_outlined,
            title: l10n.driverBannerTitle,
            titleSize: 16,
            body: [
              ?driverReason(l10n, myCar, _c.clock(), mine: true),
              _driverStatus(l10n, cars, myCar),
            ].join(' '),
            bg: c.accentSoft,
            fg: c.accentInk,
          ),
          const SizedBox(height: 12),
        ],
        if (departed != null) ...[
          _Banner(
            icon: Icons.info_outline,
            title: poll.departedBy == me
                ? l10n.carDepartedYou(hhmmOf(departed))
                : l10n.carDeparted(nameOf(poll.departedBy), hhmmOf(departed)),
            body: autoSeated.isEmpty
                ? l10n.carDepartPlaced(0)
                : l10n.carDepartedAuto(autoSeated.map(nameOf).join(', ')),
            bg: c.accentSoft,
            fg: c.accentInk,
          ),
          const SizedBox(height: 12),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.carsHeading,
                    style: TextStyle(
                      color: c.ink3,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.88,
                    ),
                  ),
                ),
              ),
              Text(
                l10n.carsGoingLine(cars.goingCount, cars.totalSeats),
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Two cars fill the width; with more, the row scrolls sideways and
        // the next car peeks in from the right.
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 12.0;
            final half = (constraints.maxWidth - gap) / 2;
            final width = carCards.length > 2 ? half - 16 : half;
            return SingleChildScrollView(
              controller: _carsScrollFor(width, gap, constraints.maxWidth),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              physics: carCards.length > 2
                  ? null
                  : const NeverScrollableScrollPhysics(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, card) in carCards.indexed) ...[
                    if (i > 0) const SizedBox(width: gap),
                    SizedBox(width: width, child: card),
                  ],
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        const _Legend(),
        if (unseated.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AvatarStack(
                      people: [for (final id in unseated) ?_c.memberById(id)],
                      repository: widget.repository,
                      size: 24,
                      ring: c.surface,
                      max: 4,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.carsUnseated(unseated.map(nameOf).join(', ')),
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  unseated.contains(me) ? l10n.carsHint : l10n.carsUnseatedNote,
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
        if (widget.isAdmin &&
            myCar == null &&
            (departed == null || unseated.isNotEmpty)) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run(() => departNow(context, _c)),
            icon: const Icon(Icons.arrow_forward, size: 20),
            label: Text(l10n.carDepart),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
              foregroundColor: c.ink,
              side: BorderSide(color: c.border),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        if (myCar == null && departed == null) ...[
          if (!going && cars.going.containsKey(me))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                l10n.carNotGoingNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.ink3,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          Center(
            child: TextButton(
              onPressed: _busy ? null : () => _run(() => _c.setGoing(!going)),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                foregroundColor: c.ink2,
                textStyle: const TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
              child: Text(going ? l10n.carNotGoing : l10n.carComingBack),
            ),
          ),
        ],
      ],
    );
  }

  static String _driverStatus(
    AppLocalizations l10n,
    CarDay cars,
    CarDriver car,
  ) {
    final passengers = cars.seats.where((s) => s.driverId == car.userId).length;
    final free = car.seats - 1 - passengers;
    return free <= 0
        ? l10n.carDriverFull
        : l10n.carDriverStatus(passengers, free);
  }
}

/// "Yola çıkıyoruz": seats everyone without one and says how many.
Future<void> departNow(BuildContext context, TodayController controller) async {
  final l10n = AppLocalizations.of(context);
  final placed = await controller.depart();
  if (context.mounted) showMessage(context, l10n.carDepartPlaced(placed));
}

/// The result footer for today's drivers (design 122): "Bugün alamam" and
/// "Yola çıkıyoruz". Once everyone has left with a seat, the usual
/// directions footer comes back ([applies] is false).
class CarDriverFooter extends StatefulWidget {
  const CarDriverFooter({super.key, required this.controller});

  final TodayController controller;

  static bool applies(TodayController controller) {
    if (!controller.isCarDay) return false;
    if (controller.cars.driver(controller.myId) == null) return false;
    final poll = controller.snapshot!.poll!;
    return poll.departedAt == null || controller.cars.unseated.isNotEmpty;
  }

  @override
  State<CarDriverFooter> createState() => _CarDriverFooterState();
}

class _CarDriverFooterState extends State<CarDriverFooter> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e, st) {
      if (mounted) showError(context, e, st);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _drop() async {
    final c = widget.controller;
    final mine = c.cars.seats.where((s) => s.driverId == c.myId).length;
    final ok = await DropCarSheet.show(context, passengers: mine);
    if (ok && mounted) await _run(c.dropCar);
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    const text = TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );
    return Row(
      children: [
        OutlinedButton(
          onPressed: _busy ? null : _drop,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: const StadiumBorder(),
            backgroundColor: c.surface,
            foregroundColor: c.ink,
            side: BorderSide(color: c.border),
            textStyle: text,
          ),
          child: Text(l10n.driverDrop),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _run(() => departNow(context, widget.controller)),
            icon: const Icon(Icons.arrow_forward, size: 20),
            label: Text(l10n.carDepart),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: const StadiumBorder(),
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
              textStyle: text,
            ),
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.title,
    required this.body,
    required this.bg,
    required this.fg,
    this.titleSize = 13,
  });

  final IconData icon;
  final String title, body;
  final Color bg, fg;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 22, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: fg,
                      fontSize: titleSize,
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

/// "Boş · dokun, otur", "Senin koltuğun", "Şoför".
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final style = TextStyle(
      color: c.ink3,
      fontSize: 11,
      fontWeight: FontWeight.w500,
    );
    Widget item(Widget mark, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 6),
        Text(text, style: style),
      ],
    );
    const seatRadius = BorderRadius.only(
      topLeft: Radius.circular(4),
      topRight: Radius.circular(4),
      bottomLeft: Radius.circular(3),
      bottomRight: Radius.circular(3),
    );
    return ExcludeSemantics(
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        children: [
          item(
            CustomPaint(
              painter: _DashedBorder(
                color: c.ink3,
                radius: seatRadius,
                width: 1.5,
              ),
              child: const SizedBox(width: 12, height: 14),
            ),
            l10n.carLegendFree,
          ),
          item(
            Container(
              width: 12,
              height: 14,
              decoration: BoxDecoration(
                color: c.accentSoft,
                border: Border.all(color: c.accent, width: 1.5),
                borderRadius: seatRadius,
              ),
            ),
            l10n.carLegendMine,
          ),
          item(
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
            ),
            l10n.carSeatDriver,
          ),
        ],
      ),
    );
  }
}

class _CarCard extends StatelessWidget {
  const _CarCard({
    required this.car,
    required this.bodyRows,
    required this.reserveReason,
    required this.controller,
    required this.repository,
    required this.onSeat,
  });

  final CarDriver car;
  final TodayController controller;
  final GroupRepository repository;

  /// Seat rows to draw the car for: the longest car today, so a 2-seater
  /// is as long as the others.
  final int bodyRows;

  /// Whether to keep room for two lines of reason (some car has one).
  final bool reserveReason;

  /// Null when the user can't pick seats (they drive).
  final ValueChanged<int>? onSeat;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final me = controller.myId;
    final cars = controller.cars;
    final passengers = cars.seats.where((s) => s.driverId == car.userId);
    final filled = 1 + passengers.length;
    final mineCar = car.userId == me || passengers.any((s) => s.userId == me);
    final name = controller.memberById(car.userId)?.displayName ?? '—';
    final title = carTitle(l10n, name, mine: car.userId == me);
    final reason = car.userId == me
        ? null
        : driverReason(l10n, car, controller.clock(), mine: false);
    final columns = car.rows.fold(0, (m, r) => math.max(m, r.length));

    return Semantics(
      container: true,
      label: title,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: mineCar ? c.accent : c.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '$filled/${car.seats}',
                  style: TextStyle(
                    color: filled >= car.seats ? c.ink3 : c.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // The car seen from above: windscreen, then rows of seats.
            Container(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
              decoration: BoxDecoration(
                color: c.surface2,
                border: Border.all(color: c.border),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(44),
                  topRight: Radius.circular(44),
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 6.0;
                  final seatW = math.min(
                    40.0,
                    (constraints.maxWidth - gap * (columns - 1)) / columns,
                  );
                  return Column(
                    children: [
                      SizedBox(
                        // Windscreen, then 10 + 46 per seat row.
                        height: 8 + 56.0 * bodyRows,
                        child: Column(
                          children: [
                            Container(
                              height: 8,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 22,
                              ),
                              decoration: BoxDecoration(
                                color: c.border2,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            for (final row in car.rows) ...[
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (final (j, seat) in row.indexed) ...[
                                    if (j > 0) const SizedBox(width: gap),
                                    _Seat(
                                      car: car,
                                      seat: seat,
                                      width: seatW,
                                      controller: controller,
                                      repository: repository,
                                      onTap: onSeat,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            if (reserveReason) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(11) * 1.4 * 2,
                child: Text(
                  reason ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One seat, shaped like one: the driver's (with a wheel badge), a taken one
/// (the person's avatar), the user's own (accent), or a free one (dashed,
/// "+"). "OTO" marks someone seated by "Yola çıkıyoruz".
class _Seat extends StatelessWidget {
  const _Seat({
    required this.car,
    required this.seat,
    required this.width,
    required this.controller,
    required this.repository,
    required this.onTap,
  });

  final CarDriver car;
  final int seat;
  final double width;
  final TodayController controller;
  final GroupRepository repository;
  final ValueChanged<int>? onTap;

  static const _radius = BorderRadius.only(
    topLeft: Radius.circular(14),
    topRight: Radius.circular(14),
    bottomLeft: Radius.circular(9),
    bottomRight: Radius.circular(9),
  );

  String _seatName(AppLocalizations l10n) => seat == 0
      ? l10n.carSeatDriverSeat
      : seat == 1
      ? l10n.carSeatFront
      : car.seats == 7 && seat <= 4
      ? l10n.carSeatMiddle
      : l10n.carSeatBack;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final me = controller.myId;
    final isDriver = seat == 0;
    final taken = isDriver ? null : controller.cars.at(car.userId, seat);
    final who = isDriver ? car.userId : taken?.userId;
    final mine = who == me;
    final person = controller.memberById(who);
    final free = who == null;
    final tappable = !isDriver && onTap != null && (free || mine);
    final label = l10n.carSeatAria(
      _seatName(l10n),
      free
          ? l10n.carSeatAriaFree
          : mine
          ? l10n.carSeatAriaMine
          : person?.displayName ?? '—',
    );
    const height = 46.0;
    final avatar = math.min(28.0, width - 8);

    final body = free
        ? CustomPaint(
            painter: _DashedBorder(color: c.ink3, radius: _radius, width: 2),
            child: SizedBox(
              width: width,
              height: height,
              child: Icon(Icons.add, size: 16, color: c.ink3),
            ),
          )
        : Container(
            width: width,
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: mine ? c.accentSoft : c.surface,
              border: Border.all(color: mine ? c.accent : c.border, width: 2),
              borderRadius: _radius,
              boxShadow: mine
                  ? [BoxShadow(color: c.accentSoft, spreadRadius: 3)]
                  : null,
            ),
            child: person == null
                ? Icon(Icons.person, size: 18, color: c.ink3)
                : ProfileAvatar(
                    profile: person,
                    repository: repository,
                    size: avatar,
                  ),
          );

    return Semantics(
      container: true,
      button: tappable,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tappable ? () => onTap!(seat) : null,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            body,
            if (isDriver)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: c.ink,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: CustomPaint(
                    size: const Size.square(12),
                    painter: _SteeringWheel(c.bg),
                  ),
                ),
              ),
            if (taken?.auto == true)
              Positioned(
                left: 0,
                right: 0,
                bottom: -8,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: c.accent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.carSeatAuto,
                      style: TextStyle(
                        color: c.onAccent,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A dashed rounded border (a free seat).
class _DashedBorder extends CustomPainter {
  _DashedBorder({
    required this.color,
    required this.radius,
    required this.width,
  });

  final Color color;
  final BorderRadius radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final path = Path()..addRRect(radius.toRRect(rect));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final dash = width * 2.5, gap = width * 2;
    for (final PathMetric metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.radius != radius || old.width != width;
}

/// The driver badge's steering wheel (as the design's icon): a rim, a hub
/// and three spokes.
class _SteeringWheel extends CustomPainter {
  _SteeringWheel(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24×24 grid, like the icon.
    final k = size.width / 24;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * k
      ..strokeCap = StrokeCap.round;
    const center = Offset(12, 12);
    canvas.drawCircle(center * k, 9 * k, paint);
    canvas.drawCircle(center * k, 2 * k, paint);
    canvas.drawLine(const Offset(12, 14) * k, const Offset(12, 21) * k, paint);
    canvas.drawLine(const Offset(10, 12) * k, const Offset(3, 12) * k, paint);
    canvas.drawLine(const Offset(14, 12) * k, const Offset(21, 12) * k, paint);
  }

  @override
  bool shouldRepaint(_SteeringWheel old) => old.color != color;
}
