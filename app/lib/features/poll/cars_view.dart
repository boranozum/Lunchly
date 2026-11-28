import 'package:material_ui/material_ui.dart';

import '../../core/avatars.dart';
import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../home/car_sheet.dart';
import 'poll_repository.dart';
import 'today_controller.dart';
import 'today_view.dart' show hhmmOf;

/// "ARABALAR" on the result of a day the group drives (F-35, design
/// 119–128): the driver's banner, a seat map per car (tap a free seat to sit,
/// your own to get up), who has no seat yet, "Yola çıkıyoruz" for drivers and
/// admins, and "Bugün gelmiyorum".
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

  Future<void> _depart() => _run(() async {
    final placed = await _c.depart();
    if (mounted) {
      showMessage(
        context,
        AppLocalizations.of(context).carDepartPlaced(placed),
      );
    }
  });

  Future<void> _drop() async {
    final mine = _c.cars.seats.where((s) => s.driverId == _c.myId).length;
    final ok = await DropCarSheet.show(context, passengers: mine);
    if (ok && mounted) await _run(_c.dropCar);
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
    final today = dateOnly(_c.clock());
    String nameOf(String? id) =>
        id == me ? l10n.you : _c.memberById(id)?.displayName ?? '—';
    final unseated = cars.unseated;
    final canDepart = myCar != null || widget.isAdmin;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (myCar != null) ...[
          _DriverBanner(
            reason: _reason(l10n, myCar, today, mine: true),
            onDrop: _busy ? null : _drop,
          ),
          const SizedBox(height: 16),
        ],
        Semantics(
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
        const SizedBox(height: 8),
        Text(
          myCar != null ? l10n.carsHintDriver : l10n.carsHint,
          style: TextStyle(
            color: c.ink2,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
        for (final car in cars.drivers) ...[
          const SizedBox(height: 12),
          _CarCard(
            car: car,
            controller: _c,
            repository: widget.repository,
            title: l10n.carTitle(nameOf(car.userId), car.seats),
            reason: car.userId == me
                ? null
                : _reason(l10n, car, today, mine: false),
            onSeat: myCar != null || _busy
                ? null
                : (seat) => _run(() => _c.takeSeat(car.userId, seat)),
          ),
        ],
        if (unseated.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.carsUnseated(unseated.map(nameOf).join(', ')),
            style: TextStyle(
              color: c.ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.carsUnseatedNote,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
        if (poll.departedAt case final at?) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.directions_car_filled, size: 16, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  poll.departedBy == me
                      ? l10n.carDepartedYou(hhmmOf(at))
                      : l10n.carDeparted(nameOf(poll.departedBy), hhmmOf(at)),
                  style: TextStyle(
                    color: c.accentInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (canDepart && (poll.departedAt == null || unseated.isNotEmpty)) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _depart,
            icon: const Icon(Icons.directions_car_filled, size: 20),
            label: Text(l10n.carDepart),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        if (myCar == null) ...[
          const SizedBox(height: 8),
          if (!going && cars.going.containsKey(me))
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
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
          TextButton(
            onPressed: _busy ? null : () => _run(() => _c.setGoing(!going)),
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              foregroundColor: going ? c.ink3 : c.accentInk,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(going ? l10n.carNotGoing : l10n.carComingBack),
          ),
        ],
      ],
    );
  }

  /// Why closing picked [car]; null when every car was needed.
  static String? _reason(
    AppLocalizations l10n,
    CarDriver car,
    DateTime today, {
    required bool mine,
  }) {
    final days = car.lastDrove == null
        ? null
        : today.difference(dateOnly(car.lastDrove!)).inDays;
    return switch (car.rule) {
      DriverRule.onlyCars => null,
      DriverRule.lastDrove when days == null =>
        mine ? l10n.driverReasonNever : l10n.carReasonNever,
      DriverRule.lastDrove =>
        mine ? l10n.driverReasonDays(days!) : l10n.carReasonDays(days!),
      DriverRule.fewestDrives =>
        mine ? l10n.driverReasonFewest : l10n.carReasonFewest,
      DriverRule.random =>
        mine ? l10n.driverReasonRandom : l10n.carReasonRandom,
    };
  }
}

class _DriverBanner extends StatelessWidget {
  const _DriverBanner({required this.reason, required this.onDrop});

  final String? reason;
  final VoidCallback? onDrop;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.directions_car_filled, size: 20, color: c.accentInk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.driverBannerTitle,
                    style: TextStyle(
                      color: c.accentInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (reason != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      reason!,
                      style: TextStyle(
                        color: c.ink2,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: onDrop,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const StadiumBorder(),
                      foregroundColor: c.accentInk,
                      side: BorderSide(color: c.accentInk),
                      textStyle: const TextStyle(
                        fontFamily: fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(l10n.driverDrop),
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

class _CarCard extends StatelessWidget {
  const _CarCard({
    required this.car,
    required this.controller,
    required this.repository,
    required this.title,
    required this.reason,
    required this.onSeat,
  });

  final CarDriver car;
  final TodayController controller;
  final GroupRepository repository;
  final String title;
  final String? reason;

  /// Null when the user can't pick seats (they drive).
  final ValueChanged<int>? onSeat;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final columns = car.rows.fold(0, (m, r) => r.length > m ? r.length : m);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(20),
        boxShadow: c.shadows,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              color: c.ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (reason != null) ...[
            const SizedBox(height: 2),
            Text(
              reason!,
              style: TextStyle(
                color: c.ink3,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 12),
          for (final (i, row) in car.rows.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                for (final (j, seat) in row.indexed) ...[
                  if (j > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _SeatTile(
                      car: car,
                      seat: seat,
                      controller: controller,
                      repository: repository,
                      onTap: onSeat,
                    ),
                  ),
                ],
                // Short rows keep seat widths even.
                for (var k = row.length; k < columns; k++) ...[
                  const SizedBox(width: 8),
                  const Expanded(child: SizedBox()),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One seat: the driver's, a taken one, the user's own, or a free one.
class _SeatTile extends StatelessWidget {
  const _SeatTile({
    required this.car,
    required this.seat,
    required this.controller,
    required this.repository,
    required this.onTap,
  });

  final CarDriver car;
  final int seat;
  final TodayController controller;
  final GroupRepository repository;
  final ValueChanged<int>? onTap;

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
    final name = mine ? l10n.you : person?.displayName ?? '—';
    final seatName = seat == 1 ? l10n.carSeatFront : l10n.carSeatNumber(seat);
    final free = who == null;
    final tappable = !isDriver && onTap != null && (free || mine);

    final label = isDriver
        ? l10n.carSeatDriverLabel(name)
        : free
        ? l10n.carSeatFreeLabel(seatName)
        : mine
        ? l10n.carSeatMineLabel(seatName)
        : l10n.carSeatTakenLabel(seatName, name);

    final bg = mine
        ? c.accent
        : free
        ? c.surface
        : c.surface2;
    final fg = mine ? c.onAccent : c.ink;

    return Semantics(
      button: tappable,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: tappable ? () => onTap!(seat) : null,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: mine
                    ? c.accent
                    : free
                    ? c.border2
                    : c.border,
                width: free ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                if (free)
                  Icon(Icons.event_seat_outlined, size: 20, color: c.ink3)
                else if (person != null)
                  ProfileAvatar(
                    profile: person,
                    repository: repository,
                    size: 24,
                  )
                else
                  Icon(Icons.person, size: 20, color: c.ink3),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        free ? l10n.carSeatFree : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: free ? c.ink3 : fg,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isDriver || taken?.auto == true)
                        Text(
                          isDriver ? l10n.carSeatDriver : l10n.carSeatAuto,
                          style: TextStyle(
                            color: mine ? c.onAccent : c.ink3,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                if (isDriver)
                  Icon(
                    Icons.trip_origin,
                    size: 14,
                    color: mine ? c.onAccent : c.ink3,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
