import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import 'poll_repository.dart';

/// Short description of a WMO weather code.
String weatherCondition(AppLocalizations l10n, int code) => switch (code) {
  0 => l10n.weatherClear,
  1 => l10n.weatherMainlyClear,
  2 => l10n.weatherPartlyCloudy,
  3 => l10n.weatherOvercast,
  45 || 48 => l10n.weatherFog,
  >= 51 && <= 57 => l10n.weatherDrizzle,
  >= 61 && <= 67 => l10n.weatherRain,
  >= 71 && <= 77 || 85 || 86 => l10n.weatherSnow,
  >= 80 && <= 82 => l10n.weatherShowers,
  >= 95 => l10n.weatherThunder,
  _ => l10n.weatherPartlyCloudy,
};

/// "12:00 · 14°"
String weatherTitle(AppLocalizations l10n, PollWeather w) => l10n.weatherTitle(
  w.noon != null ? l10n.weatherNoon : l10n.weatherNow,
  w.lunch!.temp.round(),
);

/// Today's weather at the office (design board 1, F-12): the 12:00 forecast,
/// and on a bad-weather day what that changes.
class WeatherCard extends StatelessWidget {
  const WeatherCard({super.key, required this.weather, required this.bad});

  final PollWeather weather;
  final bool bad;

  @override
  Widget build(BuildContext context) {
    final c = LunchlyColors.of(context);
    final l10n = AppLocalizations.of(context);
    final s = weather.lunch!;
    final sub = [
      weatherCondition(l10n, s.code),
      if (s.precip > 0)
        l10n.weatherPrecip(
          NumberFormat('0.#', l10n.localeName).format(s.precip),
        ),
      l10n.weatherFeels(s.feelsLike.round()),
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bad ? c.warnSoft : c.surface,
        border: Border.all(color: bad ? Colors.transparent : c.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
            child: Icon(
              bad ? Icons.umbrella_outlined : Icons.wb_cloudy_outlined,
              color: bad ? c.warn : c.gold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        weatherTitle(l10n, weather),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (bad) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: c.warn,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.weatherBadBadge,
                          style: TextStyle(
                            color: c.surface,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  style: TextStyle(
                    color: c.ink3,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (bad && weather.maxWalkBad != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.weatherBadRule(weather.maxWalkBad!),
                    style: TextStyle(
                      color: c.warn,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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
