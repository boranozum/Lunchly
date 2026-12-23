import '../../l10n/app_localizations.dart';
import 'theme_day.dart';

enum CuisineGroup { turkiye, world, food }

/// What a place can be themed on ("Tema mutfağı"). The database only accepts
/// these keys (`places_cuisine_keys_known`).
enum Cuisine {
  adana('adana', CuisineGroup.turkiye),
  afyon('afyon', CuisineGroup.turkiye),
  ankara('ankara', CuisineGroup.turkiye),
  antep('antep', CuisineGroup.turkiye),
  bursa('bursa', CuisineGroup.turkiye),
  edirne('edirne', CuisineGroup.turkiye),
  erzurum('erzurum', CuisineGroup.turkiye),
  eskisehir('eskisehir', CuisineGroup.turkiye),
  hatay('hatay', CuisineGroup.turkiye),
  izmir('izmir', CuisineGroup.turkiye),
  karadeniz('karadeniz', CuisineGroup.turkiye),
  kars('kars', CuisineGroup.turkiye),
  kayseri('kayseri', CuisineGroup.turkiye),
  mersin('mersin', CuisineGroup.turkiye),
  sivas('sivas', CuisineGroup.turkiye),
  tekirdag('tekirdag', CuisineGroup.turkiye),
  urfa('urfa', CuisineGroup.turkiye),
  van('van', CuisineGroup.turkiye),
  chinese('chinese', CuisineGroup.world),
  french('french', CuisineGroup.world),
  georgian('georgian', CuisineGroup.world),
  indian('indian', CuisineGroup.world),
  italian('italian', CuisineGroup.world),
  japanese('japanese', CuisineGroup.world),
  korean('korean', CuisineGroup.world),
  lebanese('lebanese', CuisineGroup.world),
  mexican('mexican', CuisineGroup.world),
  thai('thai', CuisineGroup.world),
  fish('fish', CuisineGroup.food),
  homeCooking('home_cooking', CuisineGroup.food),
  burger('burger', CuisineGroup.food),
  pizza('pizza', CuisineGroup.food);

  const Cuisine(this.key, this.group);

  final String key;
  final CuisineGroup group;

  /// At most this many per place (as the database checks).
  static const maxPerPlace = 3;

  static Cuisine? fromKey(String? key) {
    for (final c in values) {
      if (c.key == key) return c;
    }
    return null;
  }

  String label(AppLocalizations l10n) => l10n.cuisineName(name);

  /// Dishes the search also finds it by.
  List<String> dishes(AppLocalizations l10n) => [
    for (final d in l10n.cuisineDishes(name).split(','))
      if (d.trim().isNotEmpty) d.trim(),
  ];
}

/// "Tema · Antep mutfağı", "Tema · Pizza", "Tema · Vejetaryen".
String themeLabel(AppLocalizations l10n, ThemeDay? day) {
  if (day == null) return l10n.sourceTheme;
  if (day.isVegetarian) return l10n.sourceThemeNamed(l10n.themeVegetarian);
  final cuisine = Cuisine.fromKey(day.cuisineKey);
  if (cuisine == null) return l10n.sourceTheme;
  return cuisine.group == CuisineGroup.food
      ? l10n.sourceThemeNamed(cuisine.label(l10n))
      : l10n.sourceThemeCuisine(cuisine.label(l10n));
}

const _plain = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u'};

/// Lower case without Turkish letters, so "cig" finds "çiğ".
String foldTurkish(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'i')
    .toLowerCase()
    .replaceAllMapped(RegExp('[çğıöşü]'), (m) => _plain[m[0]]!);

/// Whether a word of [text] starts with [query] (already folded).
bool wordStartsWith(String text, String query) =>
    ' ${foldTurkish(text)}'.contains(' $query');
