"""Renders the "decided" settle (placement item 10) as PNG frames (PIL, 2x supersampled).
The open-poll typing loop runs a few times, then the dots rise one last time, land in their master
positions and give one small nod together. The bowl never moves.
Usage: python3 render_decided.py OUT_DIR [--dark] [--loops 2] [--fps 60] [--w 1080 --h 1920]"""
import math, os, argparse
from PIL import Image, ImageDraw

ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('--dark', action='store_true')
ap.add_argument('--loops', type=int, default=2, help='typing-loop cycles before the settle')
ap.add_argument('--fps', type=int, default=60); ap.add_argument('--w', type=int, default=1080); ap.add_argument('--h', type=int, default=1920)
a = ap.parse_args(); os.makedirs(a.out, exist_ok=True)
hx = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5))
BG, MARK = (hx('#121110'), hx('#FF7A45')) if a.dark else (hx('#F7F5F0'), hx('#C2410C'))
SS = 2; W, H = a.w*SS, a.h*SS

clamp = lambda x: max(0.0, min(1.0, x))
def out_cubic(t): return 1 - (1-t)**3
def out_back(t, s=1.7): t -= 1; return 1 + (s+1)*t**3 + s*t**2
def mix(c1, c2, t): return tuple(round(c1[i] + (c2[i]-c1[i])*t) for i in range(3))

# symbol geometry: same numbers as build_final.py / render_frames.py (256-unit space)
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

SYM_SCALE = 1.8*SS
sym_h = 152*SYM_SCALE
top = (H - sym_h)/2 - H*0.02
sym_ox = W/2 - CX*SYM_SCALE; sym_oy = top - 52*SYM_SCALE
tf = lambda p: (sym_ox + p[0]*SYM_SCALE, sym_oy + p[1]*SYM_SCALE)

CYCLE = 1.2                       # typing loop period, same as LunchlyLoader
SETTLE = CYCLE*a.loops            # settle starts where a loop would restart
NOD_AT, NOD_LEN = SETTLE + 0.95, 0.42
HOLD = 1.4
frames = round((NOD_AT + NOD_LEN + HOLD)*a.fps)
REST_Y, START_Y = CY - DOT_LIFT, CY + DOT_R + 4

for f in range(frames):
    t = f/a.fps
    im = Image.new('RGB', (W, H), BG); d = ImageDraw.Draw(im)
    for i in range(3):
        if t < SETTLE:            # open poll: the loading loop, verbatim
            tl = t % CYCLE; u = clamp((tl - i*0.12)/0.4); v = clamp((tl - 0.78)/0.3)
            y = START_Y + (REST_Y - START_Y)*out_back(u, 1.4) - 8*out_cubic(v)
            sway = math.sin(u*math.pi*2.2)*5*(1-u)
            r = DOT_R*(0.75 + 0.25*out_cubic(u))
            col = mix(BG, MARK, clamp(u*2.2)*(1 - out_cubic(v)))
            if u <= 0 or v >= 1: continue
        else:                     # decided: a slower rise with a firmer overshoot, then stay
            ts = t - SETTLE
            u = clamp((ts - i*0.14)/0.55); v = 0.0
            if u <= 0: continue
            y = START_Y + (REST_Y - START_Y)*out_back(u, 2.2)
            sway = math.sin(u*math.pi*2.2)*5*(1-u)
            r = DOT_R*(0.75 + 0.25*out_cubic(u))
            col = mix(BG, MARK, clamp(u*2.2))
            k = clamp((t - NOD_AT)/NOD_LEN)          # one nod, all three together: dip and squash
            if 0 < k < 1:
                n = math.sin(k*math.pi)*(1 - k*0.35)
                y += 6*n
                r *= 1 - 0.06*n
        cx_, cy_ = tf((CX + (i-1)*DOT_GAP + sway, y)); rr = r*SYM_SCALE
        d.ellipse([cx_-rr, cy_-rr, cx_+rr, cy_+rr], fill=col)
    d.polygon([tf(p) for p in BOWL], fill=MARK)
    im.resize((a.w, a.h), Image.LANCZOS).save(f'{a.out}/f{f:04d}.png')
print(frames, 'frames')
