import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../group/group_repository.dart';
import '../onboarding/onboarding_widgets.dart';
import 'group_settings_screen.dart';

/// "1" for 1.0, "0.5" for 0.5.
String formatThreshold(double v) =>
    v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

/// Bad-weather thresholds (F-92): when a day counts as bad weather, and how
/// far people walk on such a day.
class WeatherSettingsPage extends StatefulWidget {
  const WeatherSettingsPage({
    super.key,
    required this.groupName,
    required this.initial,
    required this.onSave,
  });

  final String groupName;
  final WeatherThresholds initial;

  /// Saves; returns whether it worked (errors are shown by the caller).
  final Future<bool> Function(WeatherThresholds) onSave;

  @override
  State<WeatherSettingsPage> createState() => _WeatherSettingsPageState();
}

class _WeatherSettingsPageState extends State<WeatherSettingsPage> {
  late WeatherThresholds _w = widget.initial;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy || !_w.isValid) return;
    if (_w == widget.initial) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _busy = true);
    final ok = await widget.onSave(_w);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final w = _w;
    // From the current value, so quick taps before a rebuild all count.
    void set(WeatherThresholds Function(WeatherThresholds) change) =>
        setState(() => _w = change(_w));

    return SettingsScaffold(
      title: l10n.settingsBadWeatherRow,
      subtitle: widget.groupName,
      footer: PrimaryCtaButton(
        label: l10n.settingsSave,
        busy: _busy,
        dimmed: !w.isValid,
        onPressed: _save,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.weatherSettingsIntro,
            style: TextStyle(
              color: c.ink2,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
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
                  label: l10n.weatherSettingsCold,
                  hint: l10n.weatherSettingsColdHint,
                  value: '${formatThreshold(w.feelsLikeMin)}°',
                  onDown: w.feelsLikeMin > -30
                      ? () => set(
                          (w) => w.copyWith(feelsLikeMin: w.feelsLikeMin - 1),
                        )
                      : null,
                  onUp:
                      w.feelsLikeMin + 1 < w.feelsLikeMax && w.feelsLikeMin < 30
                      ? () => set(
                          (w) => w.copyWith(feelsLikeMin: w.feelsLikeMin + 1),
                        )
                      : null,
                  downLabel: l10n.weatherSettingsLower(
                    l10n.weatherSettingsCold,
                  ),
                  upLabel: l10n.weatherSettingsRaise(l10n.weatherSettingsCold),
                ),
                const SizedBox(height: 16),
                StepperRow(
                  label: l10n.weatherSettingsHot,
                  hint: l10n.weatherSettingsHotHint,
                  value: '${formatThreshold(w.feelsLikeMax)}°',
                  onDown:
                      w.feelsLikeMax - 1 > w.feelsLikeMin && w.feelsLikeMax > 15
                      ? () => set(
                          (w) => w.copyWith(feelsLikeMax: w.feelsLikeMax - 1),
                        )
                      : null,
                  onUp: w.feelsLikeMax < 50
                      ? () => set(
                          (w) => w.copyWith(feelsLikeMax: w.feelsLikeMax + 1),
                        )
                      : null,
                  downLabel: l10n.weatherSettingsLower(l10n.weatherSettingsHot),
                  upLabel: l10n.weatherSettingsRaise(l10n.weatherSettingsHot),
                ),
                const SizedBox(height: 16),
                StepperRow(
                  label: l10n.weatherSettingsRain,
                  hint: l10n.weatherSettingsRainHint,
                  value: l10n.weatherSettingsRainValue(
                    formatThreshold(w.precipMmH),
                  ),
                  onDown: w.precipMmH > 0.5
                      ? () =>
                            set((w) => w.copyWith(precipMmH: w.precipMmH - 0.5))
                      : null,
                  onUp: w.precipMmH < 20
                      ? () =>
                            set((w) => w.copyWith(precipMmH: w.precipMmH + 0.5))
                      : null,
                  downLabel: l10n.weatherSettingsLower(
                    l10n.weatherSettingsRain,
                  ),
                  upLabel: l10n.weatherSettingsRaise(l10n.weatherSettingsRain),
                ),
                const SizedBox(height: 16),
                StepperRow(
                  label: l10n.weatherSettingsWalk,
                  hint: l10n.weatherSettingsWalkHint,
                  value: l10n.weatherSettingsWalkValue(w.maxWalkMinutes),
                  onDown: w.maxWalkMinutes > 1
                      ? () => set(
                          (w) =>
                              w.copyWith(maxWalkMinutes: w.maxWalkMinutes - 1),
                        )
                      : null,
                  onUp: w.maxWalkMinutes < 60
                      ? () => set(
                          (w) =>
                              w.copyWith(maxWalkMinutes: w.maxWalkMinutes + 1),
                        )
                      : null,
                  downLabel: l10n.weatherSettingsLower(
                    l10n.weatherSettingsWalk,
                  ),
                  upLabel: l10n.weatherSettingsRaise(l10n.weatherSettingsWalk),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.weatherSettingsFootnote,
            style: TextStyle(
              color: c.ink3,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// A label with a − value + control (design: schedule editor).
class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.onDown,
    required this.onUp,
    required this.downLabel,
    required this.upLabel,
  });

  final String label;
  final String hint;
  final String value;
  final VoidCallback? onDown;
  final VoidCallback? onUp;
  final String downLabel;
  final String upLabel;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    Widget button(String text, String semantics, VoidCallback? onTap) =>
        Semantics(
          button: true,
          enabled: onTap != null,
          label: semantics,
          excludeSemantics: true,
          child: Material(
            color: c.surface,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox.square(
                dimension: 40,
                child: Center(
                  child: Text(
                    text,
                    style: TextStyle(
                      color: onTap == null ? c.ink3 : c.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    return Row(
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
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              button('−', downLabel, onDown),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 72),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    value,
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
              button('+', upLabel, onUp),
            ],
          ),
        ),
      ],
    );
  }
}
