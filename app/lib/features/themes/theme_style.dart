import 'package:material_ui/material_ui.dart';

import 'theme_day.dart';

/// The pattern along the top of the theme card and the "Tema" option (F-45).
/// The comment says which colours [ThemePalette.edge] holds, in order.
enum ThemeEdge {
  // Woven bands for Turkish regions: band, large motif, small motif, accents.
  lozenge,
  stepped,
  zigzag,
  hourglass,
  comb,
  eyes,

  /// Small flags for countries: string, outline of white flags, then two or
  /// three flag colours.
  bunting,

  /// Nori, rice, salmon, avocado.
  maki,

  /// Cheese, crust, pepperoni, basil.
  pizza,

  /// Patty, cheese, lettuce, bun, seeds.
  burger,

  /// Back wave, front wave, foam and fish.
  waves,

  /// Cloth, checks.
  tablecloth,

  /// Three leaf greens, blossom, string.
  leaves;

  bool get isWoven => index <= eyes.index;
}

/// A theme's colours in light or dark mode.
class ThemePalette {
  const ThemePalette({
    required this.ground,
    required this.line,
    required this.chipBg,
    required this.chipFg,
    required this.edge,
  });

  /// The card's background and border.
  final Color ground, line;

  /// The "Tema · Antep mutfağı" label on the option.
  final Color chipBg, chipFg;

  /// See [ThemeEdge].
  final List<Color> edge;
}

/// How a theme looks: its edge, colours and dish (design frames 164–179).
class ThemeStyle {
  const ThemeStyle({
    required this.art,
    required this.edge,
    required this.light,
    required this.dark,
  });

  /// The dish drawing: `assets/themes/<art>.svg`.
  final String art;
  final ThemeEdge edge;
  final ThemePalette light, dark;

  String get asset => 'assets/themes/$art.svg';

  ThemePalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// Null when this build has no drawing for the theme (a cuisine added on
  /// the server later): it's then shown without decoration.
  static ThemeStyle? forDay(ThemeDay? day) => day == null
      ? null
      : themeStyles[day.isVegetarian ? 'vegetarian' : day.cuisineKey];
}

/// By cuisine key, plus `vegetarian` for the day that goes by a tag.
const themeStyles = <String, ThemeStyle>{
  'adana': ThemeStyle(
    art: 'adana',
    edge: ThemeEdge.zigzag,
    light: ThemePalette(
      ground: Color(0xFFF8EAE1),
      line: Color(0xFFEEC7B2),
      chipBg: Color(0xFFF4DCCF),
      chipFg: Color(0xFF743A1A),
      edge: [
        Color(0xFFBF4E17),
        Color(0xFFFBE2B4),
        Color(0xFF5A2A14),
        Color(0xFFF0B04A),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF362419),
      line: Color(0xFF5B3119),
      chipBg: Color(0xFF512D19),
      chipFg: Color(0xFFEBBDA4),
      edge: [
        Color(0xFFAF4917),
        Color(0xFFE5CEA4),
        Color(0xFF5A2A14),
        Color(0xFFF0B04A),
      ],
    ),
  ),
  'afyon': ThemeStyle(
    art: 'afyon',
    edge: ThemeEdge.eyes,
    light: ThemePalette(
      ground: Color(0xFFEEE9F3),
      line: Color(0xFFD3C4E1),
      chipBg: Color(0xFFE4DBEC),
      chipFg: Color(0xFF5C3E74),
      edge: [
        Color(0xFF70469A),
        Color(0xFFF3E8F6),
        Color(0xFFC9362F),
        Color(0xFFA9CC6B),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2B222D),
      line: Color(0xFF3F2E4B),
      chipBg: Color(0xFF392B43),
      chipFg: Color(0xFFCBBADB),
      edge: [
        Color(0xFF68428D),
        Color(0xFFDED3E0),
        Color(0xFFC9362F),
        Color(0xFFA9CC6B),
      ],
    ),
  ),
  'ankara': ThemeStyle(
    art: 'ankara',
    edge: ThemeEdge.comb,
    light: ThemePalette(
      ground: Color(0xFFE4E9F0),
      line: Color(0xFFBAC5D9),
      chipBg: Color(0xFFD4DBE7),
      chipFg: Color(0xFF2D4671),
      edge: [
        Color(0xFF263F6B),
        Color(0xFFF3E5C0),
        Color(0xFFD29A34),
        Color(0xFF9DB2D3),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1F232A),
      line: Color(0xFF242F43),
      chipBg: Color(0xFF232C3C),
      chipFg: Color(0xFFADBBD2),
      edge: [
        Color(0xFF445679),
        Color(0xFFDED1AF),
        Color(0xFFD29A34),
        Color(0xFF9DB2D3),
      ],
    ),
  ),
  'antep': ThemeStyle(
    art: 'antep',
    edge: ThemeEdge.stepped,
    light: ThemePalette(
      ground: Color(0xFFFCEFDF),
      line: Color(0xFFEBCFAE),
      chipBg: Color(0xFFF9E1C8),
      chipFg: Color(0xFF7C2D1E),
      edge: [
        Color(0xFFA23B2C),
        Color(0xFFF6E3BE),
        Color(0xFF2C4C7C),
        Color(0xFF8FA83F),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2B1D14),
      line: Color(0xFF4C3423),
      chipBg: Color(0xFF45281A),
      chipFg: Color(0xFFF3BE9E),
      edge: [
        Color(0xFF96382B),
        Color(0xFFEFD9AE),
        Color(0xFF2C4C7C),
        Color(0xFF94AD45),
      ],
    ),
  ),
  'bursa': ThemeStyle(
    art: 'bursa',
    edge: ThemeEdge.eyes,
    light: ThemePalette(
      ground: Color(0xFFE2EFE9),
      line: Color(0xFFB3D4C4),
      chipBg: Color(0xFFD0E5DB),
      chipFg: Color(0xFF1E5337),
      edge: [
        Color(0xFF1C754A),
        Color(0xFFEEF5DF),
        Color(0xFF1F4E79),
        Color(0xFFDDB04A),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1C2921),
      line: Color(0xFF1D3F2D),
      chipBg: Color(0xFF1D3929),
      chipFg: Color(0xFFA5CDBA),
      edge: [
        Color(0xFF1C6C45),
        Color(0xFFD9DFCB),
        Color(0xFF1F4E79),
        Color(0xFFDDB04A),
      ],
    ),
  ),
  'edirne': ThemeStyle(
    art: 'edirne',
    edge: ThemeEdge.lozenge,
    light: ThemePalette(
      ground: Color(0xFFF7E3E4),
      line: Color(0xFFE9B5B9),
      chipBg: Color(0xFFF1D1D4),
      chipFg: Color(0xFF852027),
      edge: [
        Color(0xFFB01F2B),
        Color(0xFFF9E9CA),
        Color(0xFF1E5A4A),
        Color(0xFFEBB548),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF341B1C),
      line: Color(0xFF561E21),
      chipBg: Color(0xFF4D1D1F),
      chipFg: Color(0xFFE8B2B7),
      edge: [
        Color(0xFFA11F29),
        Color(0xFFE3D4B8),
        Color(0xFF1E5A4A),
        Color(0xFFEBB548),
      ],
    ),
  ),
  'erzurum': ThemeStyle(
    art: 'erzurum',
    edge: ThemeEdge.hourglass,
    light: ThemePalette(
      ground: Color(0xFFEBEAED),
      line: Color(0xFFCAC7D0),
      chipBg: Color(0xFFDEDCE2),
      chipFg: Color(0xFF4D4758),
      edge: [
        Color(0xFF37323F),
        Color(0xFFE9DDC8),
        Color(0xFFC1502F),
        Color(0xFFA79BBD),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF262426),
      line: Color(0xFF353139),
      chipBg: Color(0xFF312D34),
      chipFg: Color(0xFFC0BDC7),
      edge: [
        Color(0xFF504D56),
        Color(0xFFD5CAB6),
        Color(0xFFC1502F),
        Color(0xFFA79BBD),
      ],
    ),
  ),
  'eskisehir': ThemeStyle(
    art: 'eskisehir',
    edge: ThemeEdge.lozenge,
    light: ThemePalette(
      ground: Color(0xFFE8EEF2),
      line: Color(0xFFC2D3DC),
      chipBg: Color(0xFFD9E4EA),
      chipFg: Color(0xFF36515E),
      edge: [
        Color(0xFF44738C),
        Color(0xFFF7F4EB),
        Color(0xFFD98324),
        Color(0xFFB9D6E2),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF23292B),
      line: Color(0xFF2D3E46),
      chipBg: Color(0xFF2A383F),
      chipFg: Color(0xFFB7CBD6),
      edge: [
        Color(0xFF406A80),
        Color(0xFFE1DED6),
        Color(0xFFD98324),
        Color(0xFFB9D6E2),
      ],
    ),
  ),
  'hatay': ThemeStyle(
    art: 'hatay',
    edge: ThemeEdge.zigzag,
    light: ThemePalette(
      ground: Color(0xFFEBEFE3),
      line: Color(0xFFCAD6B7),
      chipBg: Color(0xFFDEE5D2),
      chipFg: Color(0xFF405020),
      edge: [
        Color(0xFF587824),
        Color(0xFFF8EFCB),
        Color(0xFFC4551F),
        Color(0xFFE3BE45),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF272A1B),
      line: Color(0xFF36411E),
      chipBg: Color(0xFF323A1D),
      chipFg: Color(0xFFC1CEAA),
      edge: [
        Color(0xFF526F23),
        Color(0xFFE2DAB9),
        Color(0xFFC4551F),
        Color(0xFFE3BE45),
      ],
    ),
  ),
  'izmir': ThemeStyle(
    art: 'izmir',
    edge: ThemeEdge.zigzag,
    light: ThemePalette(
      ground: Color(0xFFE0F1F4),
      line: Color(0xFFAED9E3),
      chipBg: Color(0xFFCDE8EE),
      chipFg: Color(0xFF175562),
      edge: [
        Color(0xFF0F819B),
        Color(0xFFFFF4D8),
        Color(0xFFE2703A),
        Color(0xFFF5CB55),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1A2C2E),
      line: Color(0xFF18444D),
      chipBg: Color(0xFF193D44),
      chipFg: Color(0xFFA0D3DE),
      edge: [
        Color(0xFF10778E),
        Color(0xFFE8DEC5),
        Color(0xFFE2703A),
        Color(0xFFF5CB55),
      ],
    ),
  ),
  'karadeniz': ThemeStyle(
    art: 'karadeniz',
    edge: ThemeEdge.comb,
    light: ThemePalette(
      ground: Color(0xFFF3E3E5),
      line: Color(0xFFE0B5BB),
      chipBg: Color(0xFFECD1D5),
      chipFg: Color(0xFF812330),
      edge: [
        Color(0xFF8A1F2D),
        Color(0xFFF6EBD5),
        Color(0xFFE0A83C),
        Color(0xFF1D1B1B),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF301C1D),
      line: Color(0xFF4D1E24),
      chipBg: Color(0xFF441E22),
      chipFg: Color(0xFFDAA8AF),
      edge: [
        Color(0xFF7F1F2B),
        Color(0xFFE0D6C2),
        Color(0xFFE0A83C),
        Color(0xFF1D1B1B),
      ],
    ),
  ),
  'kars': ThemeStyle(
    art: 'kars',
    edge: ThemeEdge.zigzag,
    light: ThemePalette(
      ground: Color(0xFFE4EDEB),
      line: Color(0xFFB8D0CC),
      chipBg: Color(0xFFD3E2DF),
      chipFg: Color(0xFF265048),
      edge: [
        Color(0xFF28685D),
        Color(0xFFF7ECD0),
        Color(0xFFB23A2E),
        Color(0xFFE8B54A),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1F2824),
      line: Color(0xFF223A35),
      chipBg: Color(0xFF213530),
      chipFg: Color(0xFFABC7C3),
      edge: [
        Color(0xFF276056),
        Color(0xFFE1D7BE),
        Color(0xFFB23A2E),
        Color(0xFFE8B54A),
      ],
    ),
  ),
  'kayseri': ThemeStyle(
    art: 'kayseri',
    edge: ThemeEdge.hourglass,
    light: ThemePalette(
      ground: Color(0xFFF9F0E1),
      line: Color(0xFFEFD7B2),
      chipBg: Color(0xFFF5E6CF),
      chipFg: Color(0xFF644719),
      edge: [
        Color(0xFFC27C12),
        Color(0xFFFFF5DB),
        Color(0xFF7C2E1E),
        Color(0xFF2F6E8C),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF372B19),
      line: Color(0xFF5D4219),
      chipBg: Color(0xFF523C19),
      chipFg: Color(0xFFEFD6B0),
      edge: [
        Color(0xFFB17213),
        Color(0xFFE8DFC8),
        Color(0xFF7C2E1E),
        Color(0xFF2F6E8C),
      ],
    ),
  ),
  'mersin': ThemeStyle(
    art: 'mersin',
    edge: ThemeEdge.eyes,
    light: ThemePalette(
      ground: Color(0xFFE0EFEE),
      line: Color(0xFFAED6D2),
      chipBg: Color(0xFFCDE5E3),
      chipFg: Color(0xFF16554D),
      edge: [
        Color(0xFF0F766E),
        Color(0xFFFBE3A6),
        Color(0xFFD9622B),
        Color(0xFFF2A93B),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1A2A27),
      line: Color(0xFF18413B),
      chipBg: Color(0xFF193A35),
      chipFg: Color(0xFFA0CECA),
      edge: [
        Color(0xFF106D65),
        Color(0xFFE5CF98),
        Color(0xFFD9622B),
        Color(0xFFF2A93B),
      ],
    ),
  ),
  'sivas': ThemeStyle(
    art: 'sivas',
    edge: ThemeEdge.hourglass,
    light: ThemePalette(
      ground: Color(0xFFF2E9E4),
      line: Color(0xFFDDC4B9),
      chipBg: Color(0xFFEADBD4),
      chipFg: Color(0xFF6F3E27),
      edge: [
        Color(0xFF8A4526),
        Color(0xFFF2DFBC),
        Color(0xFF27406B),
        Color(0xFFD9A95C),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2F221C),
      line: Color(0xFF4A2E21),
      chipBg: Color(0xFF422B1F),
      chipFg: Color(0xFFD7BAAC),
      edge: [
        Color(0xFF7F4125),
        Color(0xFFDDCBAC),
        Color(0xFF27406B),
        Color(0xFFD9A95C),
      ],
    ),
  ),
  'tekirdag': ThemeStyle(
    art: 'tekirdag',
    edge: ThemeEdge.zigzag,
    light: ThemePalette(
      ground: Color(0xFFF0E5EC),
      line: Color(0xFFD9BCCD),
      chipBg: Color(0xFFE7D6E0),
      chipFg: Color(0xFF723256),
      edge: [
        Color(0xFF7B2D5B),
        Color(0xFFF7E5D4),
        Color(0xFFE09A3A),
        Color(0xFFB9C96C),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2D1F24),
      line: Color(0xFF452636),
      chipBg: Color(0xFF3E2431),
      chipFg: Color(0xFFD2B0C4),
      edge: [
        Color(0xFF722B54),
        Color(0xFFE1D1C1),
        Color(0xFFE09A3A),
        Color(0xFFB9C96C),
      ],
    ),
  ),
  'urfa': ThemeStyle(
    art: 'urfa',
    edge: ThemeEdge.hourglass,
    light: ThemePalette(
      ground: Color(0xFFF5EFE1),
      line: Color(0xFFE6D6B1),
      chipBg: Color(0xFFEFE5CF),
      chipFg: Color(0xFF614A18),
      edge: [
        Color(0xFFA87A12),
        Color(0xFFFFF1CB),
        Color(0xFF7A2318),
        Color(0xFF3F6B4C),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF332A18),
      line: Color(0xFF534119),
      chipBg: Color(0xFF4A3A19),
      chipFg: Color(0xFFE1CEA3),
      edge: [
        Color(0xFF9A7013),
        Color(0xFFE8DCB9),
        Color(0xFF7A2318),
        Color(0xFF3F6B4C),
      ],
    ),
  ),
  'van': ThemeStyle(
    art: 'van',
    edge: ThemeEdge.lozenge,
    light: ThemePalette(
      ground: Color(0xFFE2EBF5),
      line: Color(0xFFB3CAE4),
      chipBg: Color(0xFFD0DEEE),
      chipFg: Color(0xFF1E497A),
      edge: [
        Color(0xFF1D569C),
        Color(0xFFF6E9C6),
        Color(0xFFC23B2E),
        Color(0xFFF1B63F),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1C252F),
      line: Color(0xFF1D344F),
      chipBg: Color(0xFF1D3046),
      chipFg: Color(0xFFA5C0DF),
      edge: [
        Color(0xFF1D508F),
        Color(0xFFE0D4B5),
        Color(0xFFC23B2E),
        Color(0xFFF1B63F),
      ],
    ),
  ),
  'burger': ThemeStyle(
    art: 'burger',
    edge: ThemeEdge.burger,
    light: ThemePalette(
      ground: Color(0xFFFBEEE2),
      line: Color(0xFFEAD0B8),
      chipBg: Color(0xFFF5DDC7),
      chipFg: Color(0xFF6E3415),
      edge: [
        Color(0xFF6B3A1E),
        Color(0xFFFFC93F),
        Color(0xFF62B143),
        Color(0xFFE3A04A),
        Color(0xFFFFF4D3),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF281C14),
      line: Color(0xFF483324),
      chipBg: Color(0xFF402A1B),
      chipFg: Color(0xFFF0BF98),
      edge: [
        Color(0xFF85492A),
        Color(0xFFF6C140),
        Color(0xFF5CA83F),
        Color(0xFFDB9640),
        Color(0xFFFFF4D3),
      ],
    ),
  ),
  'chinese': ThemeStyle(
    art: 'chinese',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFFDECE4),
      line: Color(0xFFF1CDBF),
      chipBg: Color(0xFFFADCD0),
      chipFg: Color(0xFF8E1F14),
      edge: [
        Color(0xFF8A3B2A),
        Color(0xFFF2B824),
        Color(0xFFD0281E),
        Color(0xFFF2B824),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2C1815),
      line: Color(0xFF4E2A24),
      chipBg: Color(0xFF47231D),
      chipFg: Color(0xFFF7B3A3),
      edge: [
        Color(0xFFB98479),
        Color(0xFFF4C445),
        Color(0xFFDC4338),
        Color(0xFFF4C445),
      ],
    ),
  ),
  'fish': ThemeStyle(
    art: 'fish',
    edge: ThemeEdge.waves,
    light: ThemePalette(
      ground: Color(0xFFE5F4F8),
      line: Color(0xFFBCDDE6),
      chipBg: Color(0xFFD0EAF1),
      chipFg: Color(0xFF0F5468),
      edge: [Color(0xFF8CCADD), Color(0xFF2C86A8), Color(0xFFFFFFFF)],
    ),
    dark: ThemePalette(
      ground: Color(0xFF12242B),
      line: Color(0xFF24434F),
      chipBg: Color(0xFF193945),
      chipFg: Color(0xFF9AD8EA),
      edge: [Color(0xFF1D5063), Color(0xFF2F7E9C), Color(0xFFDFF1F6)],
    ),
  ),
  'french': ThemeStyle(
    art: 'french',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFE8F1FB),
      line: Color(0xFFC3D7EE),
      chipBg: Color(0xFFD6E6F8),
      chipFg: Color(0xFF174A86),
      edge: [
        Color(0xFF5A7192),
        Color(0xFFC3D0E0),
        Color(0xFF1F55A5),
        Color(0xFFFFFFFF),
        Color(0xFFD8343F),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF15212F),
      line: Color(0xFF2A3F58),
      chipBg: Color(0xFF1F3551),
      chipFg: Color(0xFFA6CCF5),
      edge: [
        Color(0xFF8CA3BF),
        Color(0xFFF1EEE6),
        Color(0xFF4B86DA),
        Color(0xFFF1EEE6),
        Color(0xFFE5525B),
      ],
    ),
  ),
  'georgian': ThemeStyle(
    art: 'georgian',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFF9EAF0),
      line: Color(0xFFE8C7D4),
      chipBg: Color(0xFFF3D8E2),
      chipFg: Color(0xFF7D1B3F),
      edge: [
        Color(0xFF8B5569),
        Color(0xFFDDBFCA),
        Color(0xFFFFFFFF),
        Color(0xFFD02B36),
        Color(0xFFFFFFFF),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2A171F),
      line: Color(0xFF4B2A38),
      chipBg: Color(0xFF432232),
      chipFg: Color(0xFFF5B5CB),
      edge: [
        Color(0xFFBB8A9D),
        Color(0xFFF1EEE6),
        Color(0xFFF1EEE6),
        Color(0xFFE04A55),
        Color(0xFFF1EEE6),
      ],
    ),
  ),
  'home_cooking': ThemeStyle(
    art: 'home_cooking',
    edge: ThemeEdge.tablecloth,
    light: ThemePalette(
      ground: Color(0xFFFAF3E6),
      line: Color(0xFFE6D8BC),
      chipBg: Color(0xFFF8DFD6),
      chipFg: Color(0xFF7C2D1E),
      edge: [Color(0xFFFFFFFF), Color(0xFFCF4436)],
    ),
    dark: ThemePalette(
      ground: Color(0xFF262019),
      line: Color(0xFF443A2D),
      chipBg: Color(0xFF46271F),
      chipFg: Color(0xFFF4B7A5),
      edge: [Color(0xFFEFE6D6), Color(0xFFC5402F)],
    ),
  ),
  'indian': ThemeStyle(
    art: 'indian',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFFFF0DE),
      line: Color(0xFFF0D3AE),
      chipBg: Color(0xFFFCE0BF),
      chipFg: Color(0xFF7E3F05),
      edge: [
        Color(0xFF8A6A45),
        Color(0xFFE3CFB4),
        Color(0xFFF28C1E),
        Color(0xFFFFFFFF),
        Color(0xFF1E8436),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2C2012),
      line: Color(0xFF4D3820),
      chipBg: Color(0xFF46301A),
      chipFg: Color(0xFFF6C48D),
      edge: [
        Color(0xFFB59B7C),
        Color(0xFFF1EEE6),
        Color(0xFFF59A34),
        Color(0xFFF1EEE6),
        Color(0xFF3FA457),
      ],
    ),
  ),
  'italian': ThemeStyle(
    art: 'italian',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFEAF4EA),
      line: Color(0xFFC6DEC9),
      chipBg: Color(0xFFDDEFDF),
      chipFg: Color(0xFF17603A),
      edge: [
        Color(0xFF5B6B5C),
        Color(0xFFC9D3C6),
        Color(0xFF1C8A4B),
        Color(0xFFFFFFFF),
        Color(0xFFCE3A2F),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF17261D),
      line: Color(0xFF2C4634),
      chipBg: Color(0xFF1E3A2A),
      chipFg: Color(0xFFA3DDB8),
      edge: [
        Color(0xFF8FA592),
        Color(0xFFF1EEE6),
        Color(0xFF2FA560),
        Color(0xFFF1EEE6),
        Color(0xFFE25546),
      ],
    ),
  ),
  'japanese': ThemeStyle(
    art: 'japanese',
    edge: ThemeEdge.maki,
    light: ThemePalette(
      ground: Color(0xFFEDF3E6),
      line: Color(0xFFCFDDBE),
      chipBg: Color(0xFFDDEACD),
      chipFg: Color(0xFF3B5518),
      edge: [
        Color(0xFF24382F),
        Color(0xFFFFFEF9),
        Color(0xFFF77F45),
        Color(0xFF7FB243),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1C2415),
      line: Color(0xFF35432A),
      chipBg: Color(0xFF2C3B20),
      chipFg: Color(0xFFC6DFA3),
      edge: [
        Color(0xFF56796A),
        Color(0xFFF1EEE6),
        Color(0xFFF58A55),
        Color(0xFF86B84C),
      ],
    ),
  ),
  'korean': ThemeStyle(
    art: 'korean',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFF0F1F2),
      line: Color(0xFFD3D6DA),
      chipBg: Color(0xFFE2E5E9),
      chipFg: Color(0xFF333B47),
      edge: [
        Color(0xFF6B7280),
        Color(0xFFCDD1D6),
        Color(0xFFD02F42),
        Color(0xFF2059A8),
        Color(0xFFFFFFFF),
        Color(0xFF2E3036),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF212326),
      line: Color(0xFF3C4046),
      chipBg: Color(0xFF33383F),
      chipFg: Color(0xFFD3D9E1),
      edge: [
        Color(0xFF9AA1AB),
        Color(0xFFF1EEE6),
        Color(0xFFE4515F),
        Color(0xFF5088DA),
        Color(0xFFF1EEE6),
        Color(0xFF7D828C),
      ],
    ),
  ),
  'lebanese': ThemeStyle(
    art: 'lebanese',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFE3F3F1),
      line: Color(0xFFBBDDD9),
      chipBg: Color(0xFFCFE9E6),
      chipFg: Color(0xFF11555B),
      edge: [
        Color(0xFF1F7A44),
        Color(0xFFBFD8D4),
        Color(0xFFCF2A2E),
        Color(0xFFFFFFFF),
        Color(0xFFCF2A2E),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF142625),
      line: Color(0xFF274643),
      chipBg: Color(0xFF1D3A3A),
      chipFg: Color(0xFF9EDDD8),
      edge: [
        Color(0xFF4FAE73),
        Color(0xFFF1EEE6),
        Color(0xFFE04C4E),
        Color(0xFFF1EEE6),
        Color(0xFFE04C4E),
      ],
    ),
  ),
  'mexican': ThemeStyle(
    art: 'mexican',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFFBF2D6),
      line: Color(0xFFE8D8A2),
      chipBg: Color(0xFFF6E6B4),
      chipFg: Color(0xFF6A4A06),
      edge: [
        Color(0xFF7A6A3A),
        Color(0xFFD8CFB0),
        Color(0xFFCE2B37),
        Color(0xFFFFFFFF),
        Color(0xFF0B7A4B),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF28220F),
      line: Color(0xFF463C1D),
      chipBg: Color(0xFF3D3316),
      chipFg: Color(0xFFF0D483),
      edge: [
        Color(0xFFA99B6E),
        Color(0xFFF1EEE6),
        Color(0xFFE4505A),
        Color(0xFFF1EEE6),
        Color(0xFF1E9A63),
      ],
    ),
  ),
  'pizza': ThemeStyle(
    art: 'pizza',
    edge: ThemeEdge.pizza,
    light: ThemePalette(
      ground: Color(0xFFFFF2D9),
      line: Color(0xFFF0D6A4),
      chipBg: Color(0xFFFCE3B4),
      chipFg: Color(0xFF7A3D05),
      edge: [
        Color(0xFFFBC943),
        Color(0xFFC98234),
        Color(0xFFD2402F),
        Color(0xFF3B9A56),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF2B2010),
      line: Color(0xFF4C3A1C),
      chipBg: Color(0xFF45311A),
      chipFg: Color(0xFFF7CE82),
      edge: [
        Color(0xFFF6C64B),
        Color(0xFFCF8A3C),
        Color(0xFFD2402F),
        Color(0xFF3B9A56),
      ],
    ),
  ),
  'thai': ThemeStyle(
    art: 'thai',
    edge: ThemeEdge.bunting,
    light: ThemePalette(
      ground: Color(0xFFEFEDFA),
      line: Color(0xFFD3CEEE),
      chipBg: Color(0xFFE1DDF6),
      chipFg: Color(0xFF3A2F82),
      edge: [
        Color(0xFF6A6690),
        Color(0xFFCFCBE4),
        Color(0xFFD02A3A),
        Color(0xFFFFFFFF),
        Color(0xFF322F6E),
        Color(0xFFFFFFFF),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF1D1B2E),
      line: Color(0xFF363256),
      chipBg: Color(0xFF2F2A50),
      chipFg: Color(0xFFC8BFF5),
      edge: [
        Color(0xFF9A96BE),
        Color(0xFFF1EEE6),
        Color(0xFFE04C5A),
        Color(0xFFF1EEE6),
        Color(0xFF6C68C4),
        Color(0xFFF1EEE6),
      ],
    ),
  ),
  'vegetarian': ThemeStyle(
    art: 'vegetarian',
    edge: ThemeEdge.leaves,
    light: ThemePalette(
      ground: Color(0xFFE8F5E0),
      line: Color(0xFFC4E0B4),
      chipBg: Color(0xFFD5ECC8),
      chipFg: Color(0xFF28591A),
      edge: [
        Color(0xFF3C9447),
        Color(0xFF7DB84A),
        Color(0xFF2F7F3A),
        Color(0xFFF2B21C),
        Color(0xFF5D7F45),
      ],
    ),
    dark: ThemePalette(
      ground: Color(0xFF182513),
      line: Color(0xFF2F4626),
      chipBg: Color(0xFF25401C),
      chipFg: Color(0xFFB5DF9F),
      edge: [
        Color(0xFF4FAE5B),
        Color(0xFF93C95C),
        Color(0xFF3B8F49),
        Color(0xFFF7CB4D),
        Color(0xFF86A872),
      ],
    ),
  ),
};
