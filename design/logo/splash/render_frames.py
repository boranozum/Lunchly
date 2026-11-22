"""Renders the Lunchly splash (default) or loading loop (--loading) as PNG frames (PIL, 2x supersampled).
Usage: python3 render_frames.py OUT_DIR [--dark] [--loading [--cycles 3]] [--fps 60] [--w 1080 --h 1920]"""
import math, os, sys, argparse
from PIL import Image, ImageDraw
from fontTools.ttLib import TTFont
from fontTools.pens.basePen import BasePen

ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('--dark', action='store_true')
ap.add_argument('--fps', type=int, default=60); ap.add_argument('--w', type=int, default=1080); ap.add_argument('--h', type=int, default=1920)
ap.add_argument('--duration', type=float, default=None)
ap.add_argument('--loading', action='store_true', help='seamless loop: static bowl, dots rise and fade repeatedly, no wordmark')
ap.add_argument('--cycles', type=int, default=3)
a = ap.parse_args(); os.makedirs(a.out, exist_ok=True)
HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, '../../../app/assets/fonts/PlusJakartaSans-Bold.ttf')
hx = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5))
BG, MARK, INK = (hx('#121110'), hx('#FF7A45'), hx('#F3F0EA')) if a.dark else (hx('#F7F5F0'), hx('#C2410C'), hx('#1C1A17'))
SS = 2; W, H = a.w*SS, a.h*SS

# ---- easing
clamp = lambda x: max(0.0, min(1.0, x))
def out_cubic(t): return 1 - (1-t)**3
def out_back(t, s=1.7): t -= 1; return 1 + (s+1)*t**3 + s*t**2
def mix(c1, c2, t): return tuple(round(c1[i] + (c2[i]-c1[i])*t) for i in range(3))

# ---- symbol geometry (same numbers as build_final.py master, 256-unit space)
CX, CY, R = 128, 106, 86
DOT_R, DOT_GAP, DOT_LIFT = 14, 42, 40
def bowl_poly():
    on = lambda d: (CX + R*math.cos(math.radians(d)), CY + R*math.sin(math.radians(d)))
    a1, a2 = on(112), on(138); tip = (46, CY + R + 12)
    def toward(p, q, d):
        dx, dy = q[0]-p[0], q[1]-p[1]; L = math.hypot(dx, dy); return (p[0]+dx/L*d, p[1]+dy/L*d)
    t1, t2 = toward(tip, a1, 9), toward(tip, a2, 9)
    pts = [on(d/4) for d in range(0, 112*4+1)]
    pts += [t1] + [((1-u)**2*t1[0] + 2*(1-u)*u*tip[0] + u*u*t2[0], (1-u)**2*t1[1] + 2*(1-u)*u*tip[1] + u*u*t2[1]) for u in [i/12 for i in range(1, 12)]] + [t2]
    pts += [on(d/4) for d in range(138*4, 180*4+1)]
    return pts
BOWL = bowl_poly()

# ---- wordmark outlines (flattened)
class Flat(BasePen):
    def __init__(s, gs): super().__init__(gs); s.contours = []; s.cur = None
    def _moveTo(s, p): s.cur = [p]; s.contours.append(s.cur)
    def _lineTo(s, p): s.cur.append(p)
    def _qCurveToOne(s, p1, p2):
        p0 = s.cur[-1]
        for i in range(1, 9):
            u = i/8; s.cur.append(((1-u)**2*p0[0]+2*(1-u)*u*p1[0]+u*u*p2[0], (1-u)**2*p0[1]+2*(1-u)*u*p1[1]+u*u*p2[1]))
    def _curveToOne(s, p1, p2, p3):
        p0 = s.cur[-1]
        for i in range(1, 11):
            u = i/10; v = 1-u
            s.cur.append((v**3*p0[0]+3*v*v*u*p1[0]+3*v*u*u*p2[0]+u**3*p3[0], v**3*p0[1]+3*v*v*u*p1[1]+3*v*u*u*p2[1]+u**3*p3[1]))
    def _closePath(s): pass
font = TTFont(FONT); gs = font.getGlyphSet(); cmap = font.getBestCmap()
word, x = [], 0.0
for ch in 'Lunchly':
    g = cmap[ord(ch)]; p = Flat(gs); gs[g].draw(p)
    word += [[(px + x, py) for px, py in c] for c in p.contours]; x += gs[g].width - 15  # tracking -1.5 %
WORD_W = x + 15; CAP = 745

# ---- wordmark raster: Chrome renders the real SVG (nonzero fill keeps overlapping contours solid)
import subprocess, tempfile, re
from fontTools.pens.boundsPen import BoundsPen
def word_bounds():
    xs, b = 0.0, None
    for ch in 'Lunchly':
        g = cmap[ord(ch)]; bp = BoundsPen(gs); gs[g].draw(bp); x0, y0, x1, y1 = bp.bounds
        bb = (x0 + xs, y0, x1 + xs, y1); b = bb if b is None else (min(b[0], bb[0]), min(b[1], bb[1]), max(b[2], bb[2]), max(b[3], bb[3]))
        xs += gs[g].width - 15
    return b
# ---- layout (stacked lockup proportions, sized for a phone splash)
SYM_SCALE = 1.8*SS                 # 256-unit symbol -> px
sym_h = 152*SYM_SCALE              # visual height (y 52..204)
cap_px = sym_h/2.2
fsc = cap_px/CAP                   # font units -> px
unit = 2*DOT_R*SYM_SCALE
total_h = sym_h + unit*1.6 + cap_px
top = ((H - sym_h) if a.loading else (H - total_h))/2 - H*0.02     # optical centre, slightly high
sym_ox = W/2 - CX*SYM_SCALE; sym_oy = top - 52*SYM_SCALE
base_y = top + sym_h + unit*1.6 + cap_px

def tf(p, s=1.0, pivot=(CX, CY + R/2)):
    return (sym_ox + (pivot[0] + (p[0]-pivot[0])*s)*SYM_SCALE, sym_oy + (pivot[1] + (p[1]-pivot[1])*s)*SYM_SCALE)

WB = word_bounds()  # font units: xmin, ymin(descender), xmax, ymax(ascender)
WORD_PX_W = round((WB[2]-WB[0])*fsc)
tmp = tempfile.mkdtemp()
svg_src = open(os.path.join(HERE, '../final/lunchly-wordmark.svg')).read().replace('#1C1A17', '#%02X%02X%02X' % INK)
open(f'{tmp}/w.svg', 'w').write(svg_src)
subprocess.run(['python3', os.path.expanduser('~/.claude/plugins/cache/logo-design-skill/logo-design/1.4.5/skills/logo-design/scripts/render_png.py'),
                f'{tmp}/w.svg', '--out-dir', tmp, '--size', str(WORD_PX_W)], check=True, capture_output=True)
WORD_IMG = Image.open(f'{tmp}/w.png').convert('RGBA')
WORD_IMG = WORD_IMG.crop(WORD_IMG.getbbox())   # tight: top = ascender of tallest glyph
WORD_TOP = WB[3]*fsc                            # baseline -> top of the tallest glyph
CYCLE = 1.2                                  # loading loop period (s)
frames = round((a.duration or (CYCLE*a.cycles if a.loading else 3.0))*a.fps)
for f in range(frames):
    t = f/a.fps
    im = Image.new('RGB', (W, H), BG); d = ImageDraw.Draw(im)
    # dots first: they emerge from behind the bowl's rim
    for i in range(3):
        if a.loading:   # faster rise, short hold, then all drift up and fade together
            tl = t % CYCLE; u = clamp((tl - i*0.12)/0.4); v = clamp((tl - 0.78)/0.3)
        else:
            u = clamp((t - (0.45 + i*0.16))/0.62); v = 0.0
        if u <= 0 or v >= 1: continue
        rest_y = CY - DOT_LIFT; start_y = CY + DOT_R + 4
        y = start_y + (rest_y - start_y)*out_back(u, 1.4) - 8*out_cubic(v)
        sway = math.sin(u*math.pi*2.2) * 5 * (1-u)          # steam wobble, dies out
        x0 = CX + (i-1)*DOT_GAP + sway
        r = DOT_R*(0.75 + 0.25*out_cubic(u))
        col = mix(BG, MARK, clamp(u*2.2)*(1 - out_cubic(v)))
        cx_, cy_ = tf((x0, y)); rr = r*SYM_SCALE
        d.ellipse([cx_-rr, cy_-rr, cx_+rr, cy_+rr], fill=col)
    # bowl pops in
    ub = 1.0 if a.loading else clamp(t/0.5)
    if ub > 0:
        s = 0.55 + 0.45*out_back(ub, 2.0)
        d.polygon([tf(p, s) for p in BOWL], fill=mix(BG, MARK, clamp(ub*2.5)))
    # wordmark fades in and slides up
    uw = 0.0 if a.loading else clamp((t - 1.35)/0.55)
    if uw > 0:
        e = out_cubic(uw); dy = (1-e)*28*SS; col = mix(BG, INK, e)
        layer = WORD_IMG.copy(); layer.putalpha(WORD_IMG.getchannel('A').point(lambda v: round(v*e)))
        im.paste(layer, (round(W/2 - WORD_IMG.width/2), round(base_y - WORD_TOP + dy)), layer)
    im.resize((a.w, a.h), Image.LANCZOS).save(f'{a.out}/f{f:04d}.png')
print(frames, 'frames')
