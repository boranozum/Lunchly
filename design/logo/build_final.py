"""Builds the Lunchly logo masters (symbol, small cut, lockups). Run from design/logo/."""
import math
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen

ORANGE, ORANGE_DARK, INK, CREAM, CREAM_DARK = '#C2410C', '#FF7A45', '#1C1A17', '#F7F5F0', '#F3F0EA'
FONT = '../../app/assets/fonts/PlusJakartaSans-Bold.ttf'
f2 = lambda v: f'{v:.2f}'.rstrip('0').rstrip('.')

def symbol_path(r=86, dot_r=14, dot_gap=42, dot_lift=40, tail=(46, 12), cx=128, cy=106, tip_round=9, with_dots=True):
    """Bowl (half-disc) + speech tail + three 'typing' dots, as one compound path."""
    def on(a): return (cx + r*math.cos(math.radians(a)), cy + r*math.sin(math.radians(a)))
    a1, a2 = on(112), on(138)
    tip = (tail[0], cy + r + tail[1])
    def toward(p, q, d):  # point at distance d from p toward q
        dx, dy = q[0]-p[0], q[1]-p[1]; L = math.hypot(dx, dy); return (p[0]+dx/L*d, p[1]+dy/L*d)
    t1, t2 = toward(tip, a1, tip_round), toward(tip, a2, tip_round)
    P = lambda p: f'{f2(p[0])},{f2(p[1])}'
    bowl = (f'M{f2(cx-r)},{f2(cy)} H{f2(cx+r)} A{r},{r} 0 0 1 {P(a1)} L{P(t1)} Q{P(tip)} {P(t2)} '
            f'L{P(a2)} A{r},{r} 0 0 1 {f2(cx-r)},{f2(cy)} Z')
    dy = cy - dot_lift
    dots = ' '.join(f'M{f2(x-dot_r)},{f2(dy)} a{dot_r},{dot_r} 0 1 0 {2*dot_r},0 a{dot_r},{dot_r} 0 1 0 {-2*dot_r},0 Z'
                    for x in (cx-dot_gap, cx, cx+dot_gap))
    return f'{bowl} {dots}' if with_dots else bowl

# Master symbol: bbox x 42..214, y 52..204 -> visually centred in 256
SYM = symbol_path()
SYM_BOX = (42, 52, 214, 204)
SYM_H = SYM_BOX[3]-SYM_BOX[1]
BOWL = symbol_path(with_dots=False)   # launch screens: the dots rise in Flutter
# Small-size cut (favicon / <= 24 px): bigger dots, wider gaps, slightly smaller bowl lift
SMALL = symbol_path(r=96, dot_r=21, dot_gap=60, dot_lift=58, cx=128, cy=122, tail=(40, 10), tip_round=6)

def svg(w, h, body, title='Lunchly logo'):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {f2(w)} {f2(h)}" width="{f2(w)}" height="{f2(h)}">'
            f'<title>{title}</title>\n{body}\n</svg>\n')

font = TTFont(FONT); gs = font.getGlyphSet(); cmap = font.getBestCmap(); upm = 1000; CAP = 745
KERN_TRACK = -0.015
def wordmark(size, x0, base):
    k = size/upm; pen = SVGPathPen(gs); bp = BoundsPen(gs); x = x0
    for ch in 'Lunchly':
        g = cmap[ord(ch)]; m = (k, 0, 0, -k, x, base)
        gs[g].draw(TransformPen(pen, m)); gs[g].draw(TransformPen(bp, m))
        x += gs[g].width*k + KERN_TRACK*size
    return pen.getCommands(), bp.bounds  # bounds: xmin, ymin, xmax, ymax

def placed_symbol(height, x, y_top, fill):
    s = height/SYM_H
    tx, ty = x - SYM_BOX[0]*s, y_top - SYM_BOX[1]*s
    return f'<path fill="{fill}" transform="matrix({f2(s)} 0 0 {f2(s)} {f2(tx)} {f2(ty)})" d="{SYM}"/>', (SYM_BOX[2]-SYM_BOX[0])*s

def horizontal(sym_fill, text_fill):
    size = 200; base = 0; cap = CAP*size/upm
    d, (bx0, by0, bx1, by1) = wordmark(size, 0, base)
    sh = cap*1.6                         # symbol height vs cap height
    unit = 14*sh/SYM_H*2                    # clear-space unit = one dot diameter at this scale
    sym_top = base - cap/2 - sh/2 - sh*0.02  # centred on cap midline, nudged up optically
    sym, sw = placed_symbol(sh, 0, sym_top, sym_fill)
    gap = unit*2.2
    shift = sw + gap - bx0
    top = min(sym_top, by0); bottom = max(sym_top+sh, by1)
    body = (f'<g transform="translate(0 {f2(-top)})">{sym}'
            f'<path fill="{text_fill}" transform="translate({f2(shift)} 0)" d="{d}"/></g>')
    return svg(shift+bx1, bottom-top, body)

def stacked(sym_fill, text_fill):
    size = 200; cap = CAP*size/upm
    d, (bx0, by0, bx1, by1) = wordmark(size, 0, 0)
    tw = bx1-bx0; sh = cap*2.2; unit = 14*sh/SYM_H*2
    sw = (SYM_BOX[2]-SYM_BOX[0])*sh/SYM_H
    W = max(tw, sw); sym, _ = placed_symbol(sh, (W-sw)/2, 0, sym_fill)
    ty = sh + unit*1.6 - by0
    body = f'{sym}<path fill="{text_fill}" transform="translate({f2((W-tw)/2-bx0)} {f2(ty)})" d="{d}"/>'
    return svg(W, ty+by1, body)

def main():
    out = 'final/'
    open(out+'lunchly-symbol.svg', 'w').write(svg(256, 256, f'<path fill="{ORANGE}" d="{SYM}"/>'))
    open(out+'lunchly-symbol-small.svg', 'w').write(svg(256, 256, f'<path fill="{ORANGE}" d="{SMALL}"/>'))
    open(out+'lunchly-horizontal.svg', 'w').write(horizontal(ORANGE, INK))
    open(out+'lunchly-horizontal-reversed.svg', 'w').write(horizontal(ORANGE_DARK, CREAM_DARK))
    open(out+'lunchly-stacked.svg', 'w').write(stacked(ORANGE, INK))
    open(out+'lunchly-stacked-reversed.svg', 'w').write(stacked(ORANGE_DARK, CREAM_DARK))
    d, (bx0, by0, bx1, by1) = wordmark(200, 0, 0)
    open(out+'lunchly-wordmark.svg', 'w').write(svg(bx1-bx0, by1-by0, f'<path fill="{INK}" transform="translate({f2(-bx0)} {f2(-by0)})" d="{d}"/>'))
    print('ok')


if __name__ == '__main__':
    main()
