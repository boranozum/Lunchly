import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import 'group_settings_screen.dart';
import 'weather_settings_screen.dart' show StepperRow;

/// Travel limits (F-40, F-92): how far the group walks before taking the
/// car, and how far it drives at most for a place to make the list.
class TravelSettingsPage extends StatefulWidget {
  const TravelSettingsPage({
    super.key,
    required this.groupName,
    required this.initial,
    required this.onSave,
    this.carSeatsEnabled = true,
    this.onCarSeatsChanged,
  });

  final String groupName;
  final TravelLimits initial;

  /// Saves; returns whether it worked (errors are shown by the caller).
  final Future<bool> Function(TravelLimits) onSave;

  /// "Araba ve koltuk seçimi" (F-35); saved right away by
  /// [onCarSeatsChanged], which returns whether it worked. Null hides it.
  final bool carSeatsEnabled;
  final Future<bool> Function(bool)? onCarSeatsChanged;

  @override
  State<TravelSettingsPage> createState() => _TravelSettingsPageState();
}

class _TravelSettingsPageState extends State<TravelSettingsPage> {
  static const _max = 60;

  late TravelLimits _t = widget.initial;
  late bool _cars = widget.carSeatsEnabled;
  bool _busy = false;

  Future<void> _setCars(bool on) async {
    final before = _cars;
    setState(() => _cars = on);
    final ok = await widget.onCarSeatsChanged!(on);
    if (!ok && mounted) setState(() => _cars = before);
  }

  Future<void> _save() async {
    if (_busy || !_t.isValid) return;
    if (_t == widget.initial) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _busy = true);
    final ok = await widget.onSave(_t);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final t = _t;
    // From the current value, so quick taps before a rebuild all count.
    void set(TravelLimits Function(TravelLimits) change) =>
        setState(() => _t = change(_t));
    final note = TextStyle(
      color: c.ink3,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.5,
    );

    return SettingsScaffold(
      title: l10n.settingsTravelRow,
      subtitle: widget.groupName,
      footer: PrimaryCtaButton(
        label: l10n.settingsSave,
        busy: _busy,
        dimmed: !t.isValid,
        onPressed: _save,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.travelSettingsIntro, style: note.copyWith(color: c.ink2)),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: c.border),
            ),
            child: Column(
              children: [
                StepperRow(
                  label: l10n.travelSettingsWalk,
                  hint: l10n.travelSettingsWalkHint,
                  value: l10n.durationMinutes(t.maxWalkMinutes),
                  onDown: t.maxWalkMinutes > 1
                      ? () => set(
                          (t) =>
                              t.copyWith(maxWalkMinutes: t.maxWalkMinutes - 1),
                        )
                      : null,
                  onUp: t.maxWalkMinutes < _max
                      ? () => set(
                          (t) =>
                              t.copyWith(maxWalkMinutes: t.maxWalkMinutes + 1),
                        )
                      : null,
                  downLabel: l10n.weatherSettingsLower(l10n.travelSettingsWalk),
                  upLabel: l10n.weatherSettingsRaise(l10n.travelSettingsWalk),
                ),
                const SizedBox(height: 16),
                StepperRow(
                  label: l10n.travelSettingsDrive,
                  hint: l10n.travelSettingsDriveHint,
                  value: l10n.durationMinutes(t.maxDriveMinutes),
                  onDown: t.maxDriveMinutes > 1
                      ? () => set(
                          (t) => t.copyWith(
                            maxDriveMinutes: t.maxDriveMinutes - 1,
                          ),
                        )
                      : null,
                  onUp: t.maxDriveMinutes < _max
                      ? () => set(
                          (t) => t.copyWith(
                            maxDriveMinutes: t.maxDriveMinutes + 1,
                          ),
                        )
                      : null,
                  downLabel: l10n.weatherSettingsLower(
                    l10n.travelSettingsDrive,
                  ),
                  upLabel: l10n.weatherSettingsRaise(l10n.travelSettingsDrive),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(l10n.travelSettingsFootnote, style: note),
          if (widget.onCarSeatsChanged != null) ...[
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: c.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                toggled: _cars,
                child: InkWell(
                  onTap: () => _setCars(!_cars),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.carSeatsSetting,
                                style: TextStyle(
                                  color: c.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(l10n.carSeatsSettingBody, style: note),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ExcludeSemantics(
                          child: Switch(value: _cars, onChanged: _setCars),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
