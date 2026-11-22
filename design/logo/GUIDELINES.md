# Lunchly — Logo Guidelines

## 1. The logo
- **Idea:** a steaming bowl whose steam is the "…" typing dots — lunch, being discussed. The bowl doubles as a
  speech bubble (the tail at lower left).
- **Versions:** horizontal (primary) · stacked · symbol only · wordmark only.
- **Masters** (`final/`):

| File | Use |
|---|---|
| `lunchly-horizontal.svg` | Primary lockup on light backgrounds (headers, sign-in, emails) |
| `lunchly-horizontal-reversed.svg` | On dark backgrounds / dark mode |
| `lunchly-stacked.svg`, `-reversed.svg` | Square-ish spaces (splash, onboarding, posters) |
| `lunchly-symbol.svg` | Symbol from 32 px up |
| `lunchly-symbol-small.svg` | Symbol **below 32 px** (bigger, wider-spaced dots) — favicon, notification icon |
| `lunchly-wordmark.svg` | Wordmark alone, where the symbol already appears nearby |
| `symbol/`, `horizontal/`, `stacked/` | Black, white, one-colour and PNG exports; app icon; web icon set |

## 2. Clear space
Keep empty space of **2 × the dot diameter** (one steam dot) around the logo on every side. It scales with the logo.

## 3. Minimum size
| Version | Screen | Print |
|---|---|---|
| Horizontal | 96 px wide | 25 mm wide |
| Stacked | 64 px wide | 18 mm wide |
| Symbol | 32 px (master) · 16 px (small cut) | 6 mm (small cut) |

## 4. Colour
| Name | HEX | RGB | CMYK (approx.) | Where |
|---|---|---|---|---|
| Lunchly Orange | `#C2410C` | 194 65 12 | 0 66 94 24 | Symbol, app-icon tile (light) — app `accent` |
| Lunchly Orange (dark) | `#FF7A45` | 255 122 69 | 0 52 73 0 | Symbol on dark backgrounds — app dark `accent` |
| Ink | `#1C1A17` | 28 26 23 | 0 7 18 89 | Wordmark on light |
| Cream | `#F7F5F0` | 247 245 240 | 0 1 3 3 | Preferred light background — app `bg` |
| Cream (dark-mode ink) | `#F3F0EA` | 243 240 234 | 0 1 4 5 | Wordmark on dark |

No Pantone has been matched yet; check `#C2410C` against a physical swatch book before any spot-colour print.

**Approved pairs:** orange + ink on white/cream · orange-dark + cream on `#121110` · white on Lunchly Orange (app icon) ·
all-black on white · all-white on dark or photos (calm area only).

## 5. Typography
- Wordmark: **Plus Jakarta Sans Bold**, converted to outlines, tracking −1.5 %. Never retype it.
- UI and supporting text: Plus Jakarta Sans (Medium/Bold), already bundled in the app (`app/assets/fonts`).
- Licence: SIL Open Font License 1.1 — permits logo use.

## 6. Don'ts
Don't stretch, rotate or skew · don't recolour outside the palette · don't add shadows, outlines or gradients ·
don't separate or rearrange the dots and the bowl · don't change the symbol-to-wordmark size or spacing ·
don't use the master symbol below 32 px (use the small cut) · don't set "Lunchly" in another font next to the symbol.

## 7. Motion (optional)
The three dots may animate like a typing indicator (staggered rise, ~1.2 s loop) while a poll is open, and rest when the
poll closes. The bowl never moves.

## 8. Rebuilding
`python3 build_final.py` (from `design/logo/`) regenerates every master from geometry and the bundled font.
