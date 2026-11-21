import 'package:material_ui/material_ui.dart';

/// Design tokens from the Lunchly design canvas (light + dark).
@immutable
class LunchlyColors extends ThemeExtension<LunchlyColors> {
  const LunchlyColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.border,
    required this.border2,
    required this.accent,
    required this.accentSoft,
    required this.accentInk,
    required this.onAccent,
    required this.accentGlow,
    required this.veto,
    required this.gold,
    required this.goldSoft,
    required this.vetoSoft,
    required this.onVeto,
    required this.warn,
    required this.warnSoft,
    required this.live,
    required this.scrim,
    required this.shadows,
    required this.accentShadows,
  });

  final Color bg, surface, surface2, ink, ink2, ink3, border, border2;
  final Color accent, accentSoft, accentInk, onAccent, accentGlow, veto, gold;

  /// Super-like, veto and warning backgrounds (Step 2 and the result).
  final Color goldSoft, vetoSoft, onVeto, warn, warnSoft;

  /// "Live" status dot, and the backdrop behind bottom sheets.
  final Color live, scrim;
  final List<BoxShadow> shadows, accentShadows;

  static const light = LunchlyColors(
    bg: Color(0xFFF7F5F0),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF0EDE6),
    ink: Color(0xFF1C1A17),
    ink2: Color(0xFF4A463F),
    ink3: Color(0xFF6B665D),
    border: Color(0xFFE6E1D7),
    border2: Color(0xFFCFC8BA),
    accent: Color(0xFFC2410C),
    accentSoft: Color(0xFFFBEBDF),
    accentInk: Color(0xFF9A3412),
    onAccent: Color(0xFFFFFFFF),
    accentGlow: Color(0x47C2410C),
    veto: Color(0xFFB42318),
    gold: Color(0xFFA16207),
    goldSoft: Color(0xFFFDF3D3),
    vetoSoft: Color(0xFFFDE8E6),
    onVeto: Color(0xFFFFFFFF),
    warn: Color(0xFF92400E),
    warnSoft: Color(0xFFFEF3C7),
    live: Color(0xFF15803D),
    scrim: Color(0x731C1A17),
    shadows: [
      BoxShadow(color: Color(0x0D785A3C), offset: Offset(0, 1), blurRadius: 2),
      BoxShadow(color: Color(0x14785A3C), offset: Offset(0, 8), blurRadius: 24),
    ],
    accentShadows: [
      BoxShadow(
        color: Color(0x24C2410C),
        offset: Offset(0, 12),
        blurRadius: 32,
      ),
    ],
  );

  static const dark = LunchlyColors(
    bg: Color(0xFF121110),
    surface: Color(0xFF1C1A18),
    surface2: Color(0xFF272421),
    ink: Color(0xFFF3F0EA),
    ink2: Color(0xFFD2CCC2),
    ink3: Color(0xFFA39C91),
    border: Color(0xFF33302B),
    border2: Color(0xFF4A4540),
    accent: Color(0xFFFF7A45),
    accentSoft: Color(0xFF3A2117),
    accentInk: Color(0xFFFFB08F),
    onAccent: Color(0xFF1E0C04),
    accentGlow: Color(0x40FF7A45),
    veto: Color(0xFFFF7B6E),
    gold: Color(0xFFF2C14E),
    goldSoft: Color(0xFF382C10),
    vetoSoft: Color(0xFF3B1714),
    onVeto: Color(0xFF1E0806),
    warn: Color(0xFFFBBF24),
    warnSoft: Color(0xFF3A2C0E),
    live: Color(0xFF4ADE80),
    scrim: Color(0x99000000),
    shadows: [],
    accentShadows: [],
  );

  static LunchlyColors of(BuildContext context) =>
      Theme.of(context).extension<LunchlyColors>()!;

  @override
  LunchlyColors copyWith() => this;

  @override
  LunchlyColors lerp(LunchlyColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

const fontFamily = 'PlusJakartaSans';

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark
      ? LunchlyColors.dark
      : LunchlyColors.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: c.accent,
        brightness: brightness,
      ).copyWith(
        primary: c.accent,
        onPrimary: c.onAccent,
        primaryContainer: c.accentSoft,
        onPrimaryContainer: c.accentInk,
        surface: c.bg,
        onSurface: c.ink,
        onSurfaceVariant: c.ink2,
        surfaceContainerHighest: c.surface2,
        outline: c.border2,
        outlineVariant: c.border,
        error: c.veto,
      );

  OutlineInputBorder border(Color color, [double width = 1.5]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: fontFamily,
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
    // The design's toast: dark on light, light on dark, rounded, floating.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: c.bg,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.5,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      insetPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      hintStyle: TextStyle(color: c.border2, fontWeight: FontWeight.w500),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: border(c.border2),
      focusedBorder: border(c.accent, 2),
      errorBorder: border(c.veto),
      focusedErrorBorder: border(c.veto, 2),
      disabledBorder: border(c.border),
      border: border(c.border2),
      errorStyle: TextStyle(
        color: c.veto,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}

/// Avatar colors offered in profile setup. [key] is what `profiles.avatar_color`
/// stores (see the profile_avatar_color migration).
enum AvatarColor {
  terracotta(Color(0xFFC2410C)),
  blue(Color(0xFF1D4ED8)),
  green(Color(0xFF0F766E)),
  purple(Color(0xFF7C3AED)),
  pink(Color(0xFFBE185D)),
  slate(Color(0xFF475569));

  const AvatarColor(this.color);

  final Color color;

  String get key => name;

  static AvatarColor fromKey(String? key) =>
      values.firstWhere((c) => c.key == key, orElse: () => terracotta);
}
