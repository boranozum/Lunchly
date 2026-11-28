import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/ui_helpers.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';

/// Profile › Araba (F-35, design 126): whether the user has a car, its seats
/// including the driver, and "Bugün arabam yok" for today only. The same in
/// every group. Pops with the saved profile, or null when nothing changed.
class CarSheet extends StatefulWidget {
  const CarSheet({
    super.key,
    required this.profile,
    required this.repository,
    required this.today,
  });

  final Profile profile;
  final GroupRepository repository;

  /// The user's local today, for "Bugün arabam yok".
  final DateTime today;

  static const seatOptions = [2, 4, 5, 7];

  static Future<Profile?> show(
    BuildContext context, {
    required Profile profile,
    required GroupRepository repository,
    DateTime? today,
  }) => showLunchlySheet<Profile>(
    context,
    builder: (_) => CarSheet(
      profile: profile,
      repository: repository,
      today: today ?? DateTime.now(),
    ),
  );

  @override
  State<CarSheet> createState() => _CarSheetState();
}

class _CarSheetState extends State<CarSheet> {
  late bool _has = widget.profile.carSeats != null;
  late int _seats = widget.profile.carSeats ?? 5;
  late final bool _awayBefore =
      widget.profile.carSeats != null && !widget.profile.hasCarOn(widget.today);
  late bool _away = _awayBefore;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    final before = widget.profile.carSeats;
    final seats = _has ? _seats : null;
    final away = _has && _away;
    if (seats == before && away == _awayBefore) {
      Navigator.pop(context);
      return;
    }
    setState(() => _busy = true);
    try {
      if (seats != before) await widget.repository.setCar(seats);
      if (away != _awayBefore) {
        await widget.repository.setNoCarToday(widget.today, away);
      }
      if (!mounted) return;
      final p = widget.profile;
      Navigator.pop(
        context,
        Profile(
          id: p.id,
          displayName: p.displayName,
          locale: p.locale,
          avatarColor: p.avatarColor,
          avatarPath: p.avatarPath,
          carSeats: seats,
          noCarOn: away
              ? widget.today
              : (p.hasCarOn(widget.today) ? p.noCarOn : null),
        ),
      );
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e, st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(
              l10n.carSheetTitle,
              style: TextStyle(
                color: c.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 16),
          _SwitchRow(
            label: l10n.carHave,
            hint: l10n.carHaveBody,
            value: _has,
            onChanged: (on) => setState(() => _has = on),
          ),
          if (_has) ...[
            const SizedBox(height: 16),
            Text(
              l10n.carSeatsLabel,
              style: TextStyle(
                color: c.ink3,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.88,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: PillSegmented(
                label: l10n.carSeatsLabel,
                minOptionWidth: 56,
                options: [for (final n in CarSheet.seatOptions) ('$n', '$n')],
                selected: '$_seats',
                onSelected: (v) => setState(() => _seats = int.parse(v)),
              ),
            ),
            const SizedBox(height: 16),
            _SwitchRow(
              label: l10n.carNoCarToday,
              hint: l10n.carNoCarTodayBody,
              value: _away,
              onChanged: (on) => setState(() => _away = on),
            ),
          ],
          const SizedBox(height: 24),
          PrimaryCtaButton(label: l10n.carSave, busy: _busy, onPressed: _save),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String label, hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    return Semantics(
      toggled: value,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      style: TextStyle(
                        color: c.ink3,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ExcludeSemantics(
                child: Switch(value: value, onChanged: onChanged),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Bugün arabayı alamıyor musun?" (design 124): confirms dropping the car.
class DropCarSheet extends StatelessWidget {
  const DropCarSheet({super.key, required this.passengers});

  /// People in the driver's car who'll lose their seat.
  final int passengers;

  static Future<bool> show(BuildContext context, {required int passengers}) =>
      showLunchlySheet<bool>(
        context,
        builder: (_) => DropCarSheet(passengers: passengers),
      ).then((ok) => ok ?? false);

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(
              l10n.dropSheetTitle,
              style: TextStyle(
                color: c.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final item in [
            if (passengers > 0) l10n.dropSheetSeats(passengers),
            l10n.dropSheetNext,
            l10n.dropSheetStay,
          ]) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 20, color: c.ink2),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item,
                    style: TextStyle(
                      color: c.ink2,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: const StadiumBorder(),
              backgroundColor: c.veto,
              foregroundColor: Colors.white,
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.dropSheetConfirm),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: const StadiumBorder(),
              backgroundColor: c.surface,
              foregroundColor: c.ink,
              side: BorderSide(color: c.border),
              textStyle: const TextStyle(
                fontFamily: fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }
}
