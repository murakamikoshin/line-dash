"""なぞってラン key art generator.
Everything is drawn in game units inside a 'road frame' (x = along the road, y = down, origin = where the
runner touches the road), using the shapes from App/LineDash/Game/GameRenderer.swift. The frame is rotated and
scaled per format, then the whole page is given a low-angle perspective warp.

  python3 keyart.py <outdir> [name ...]
"""
import math, random, subprocess, sys, os
import numpy as np
from PIL import Image

INK = "#24242c"; RED = "#e3342f"; YEL = "#ffd400"; GRN = "#8fd62a"; PINK = "#e0245e"; GRID = "#d6e4f3"
GREY = "#7d8494"

# ------------------------------------------------------------------ formats
# K: px per game unit, ax/ay: runner position (fraction of the page), th: road slope, top/bot: text-safe bands
FORMATS = {
    "hero":            dict(W=1290, H=2796, K=12.4, ax=.405, ay=.676, th=30, top=.25, bot=.15, deluxe=False),
    "hero_deluxe":     dict(W=1290, H=2796, K=12.4, ax=.405, ay=.676, th=30, top=.25, bot=.15, deluxe=True),
    "ipad":            dict(W=2048, H=2732, K=13.2, ax=.53, ay=.685, th=26, top=.25, bot=.15, deluxe=False),
    "ipad_deluxe":     dict(W=2048, H=2732, K=13.2, ax=.53, ay=.685, th=26, top=.25, bot=.15, deluxe=True),
    "square":          dict(W=2048, H=2048, K=17.0, ax=.39, ay=.69, th=28, top=0, bot=0, deluxe=False),
    "square_deluxe":   dict(W=2048, H=2048, K=17.0, ax=.39, ay=.69, th=28, top=0, bot=0, deluxe=True),
    "wide":            dict(W=2796, H=1290, K=11.0, ax=.55, ay=.72, th=15, top=0, bot=0, deluxe=False, sl=.42, cf=.6),
    "wide_deluxe":     dict(W=2796, H=1290, K=9.6, ax=.62, ay=.74, th=14, top=0, bot=0, deluxe=True, sl=.36, cf=.55),
    "ipad_wide":       dict(W=2732, H=2048, K=15.5, ax=.50, ay=.70, th=20, top=0, bot=0, deluxe=False, sl=.6, cf=.8),
    "ipad_wide_deluxe":dict(W=2732, H=2048, K=12.6, ax=.58, ay=.70, th=20, top=0, bot=0, deluxe=True, sl=.45, cf=.6),
    "hd":              dict(W=1920, H=1080, K=9.3, ax=.55, ay=.72, th=15, top=0, bot=0, deluxe=False, sl=.42, cf=.6),
    "hd_deluxe":       dict(W=1920, H=1080, K=7.6, ax=.62, ay=.74, th=14, top=0, bot=0, deluxe=True, sl=.36, cf=.55),
}
SS = 2          # supersampling
PERSP = dict(tl=(-.085, -.035), tr=(1.105, -.065), br=(.975, 1.012), bl=(.035, .995))   # source quad (fractions of the page) seen by the page: far = top right, near = bottom left

def f2(v):
    return f"{v:.2f}"
def P(p):
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in p)
def poly(p, **kw):
    a = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in kw.items())
    return f'<polyline points="{P(p)}" {a}/>'
def smooth(p):
    d = f"M{p[0][0]:.2f},{p[0][1]:.2f}"
    for i in range(1, len(p) - 1):
        mx, my = (p[i][0] + p[i + 1][0]) / 2, (p[i][1] + p[i + 1][1]) / 2
        d += f" Q{p[i][0]:.2f},{p[i][1]:.2f} {mx:.2f},{my:.2f}"
    return d + f" L{p[-1][0]:.2f},{p[-1][1]:.2f}"

def homography(src, dst):
    A = []; b = []
    for (x, y), (u, v) in zip(src, dst):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); b.append(u)
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y]); b.append(v)
    return np.linalg.solve(np.array(A, float), np.array(b, float))
def apply_h(h, x, y):
    d = h[6] * x + h[7] * y + 1
    return (h[0] * x + h[1] * y + h[2]) / d, (h[3] * x + h[4] * y + h[5]) / d

# portrait-page coordinates -> road frame (the first layout was designed on the 1290x2796 page)
def pp(x, y):
    t = math.radians(30); dx, dy = (x - 450) / 12.6, (y - 1925) / 12.6
    return (dx * math.cos(t) - dy * math.sin(t), dx * math.sin(t) + dy * math.cos(t))

def wob(s):       # hand-drawn wobble of the road
    return 0.85 * math.sin(s / 13.5) + 0.36 * math.sin(s / 3.7 + 1.3) + 0.16 * math.sin(s / 1.5 + 0.5)

TIP = 47.0        # pencil tip, along the road
ROADW = 4.5       # the game's drawn line width (runner strokes are 4)

# ------------------------------------------------------------------ pieces (all in game units)
def star(cx, cy, r, rot, sw=None):
    p = []
    for i in range(16):
        a = i / 16 * math.tau + rot
        rr = r * 0.55 if i % 2 else r + 6 * r / 20
        p.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return f'<polygon points="{P(p)}" fill="{RED}" stroke="{INK}" stroke-width="{f2(sw or max(.62, r * 0.105))}" stroke-linejoin="round"/>'

def bottle(cx, cy, k, rot, glow=True):
    s = [f'<g transform="translate({f2(cx)} {f2(cy)}) rotate({rot}) scale({k})">']
    if glow: s.append(f'<circle r="24" fill="{GRN}" fill-opacity="0.3"/>')
    s.append(f'<rect x="-12" y="-6" width="24" height="22" rx="6" fill="{GRN}" stroke="{INK}" stroke-width="2.5"/>')
    s.append('<rect x="-8" y="-3" width="4" height="15" rx="2" fill="#fff" fill-opacity="0.45"/>')
    s.append(f'<rect x="-6" y="2" width="13" height="9" fill="#fff" stroke="{INK}" stroke-width="1.5"/>')
    s.append(f'<rect x="-1" y="3.5" width="3" height="6" fill="{GRN}"/><rect x="-3.5" y="5" width="8" height="3" fill="{GRN}"/>')
    s.append(f'<rect x="-5" y="-12" width="10" height="6" fill="#f0fadc" stroke="{INK}" stroke-width="2.5"/>')
    s.append(f'<rect x="-7" y="-18" width="14" height="6" rx="2" fill="{INK}"/></g>')
    return "".join(s)

def flying_bottle(cx, cy, k, rot):
    """bottle + the arc it flew along + flung drops + sparkles"""
    s = [f'<g transform="translate({f2(cx)} {f2(cy)})">']
    s.append(f'<g transform="rotate({rot - 18}) scale({k / 0.6})" stroke="{INK}" stroke-width="0.72" stroke-linecap="round" fill="none">'
             '<path d="M-21,6 q5,-0.6 8.6,-3.6"/><path d="M-18.4,11.8 q4.2,-0.4 7.4,-3"/><path d="M-22.4,0.4 q3.8,-0.8 6.6,-3.2"/></g>')
    for dx, dy, r in [(-13.2, -4.8, 1.2), (-16.4, -8.4, .72), (12, -12, 1.05), (15.6, -7.6, .64), (-9.6, 14.8, .88), (14.4, 12, .8)]:
        s.append(f'<circle cx="{f2(dx * k / .6)}" cy="{f2(dy * k / .6)}" r="{f2(r * k / .6)}" fill="{GRN}" stroke="{INK}" stroke-width="{f2(.42 * k / .6)}"/>')
    s.append('</g>')
    return "".join(s) + bottle(cx, cy, k, rot) + twinkle(cx + 17 * k / .6, cy - 2.5 * k / .6, 2.6 * k / .6, GRN) + twinkle(cx - 5 * k / .6, cy - 17.5 * k / .6, 1.8 * k / .6, GRN)

def twinkle(x, y, r, col, sw=0.45):
    """the game's four-point sparkle"""
    p = [(x, y - r), (x + r * .3, y - r * .3), (x + r, y), (x + r * .3, y + r * .3), (x, y + r), (x - r * .3, y + r * .3), (x - r, y), (x - r * .3, y - r * .3)]
    return f'<polygon points="{P(p)}" fill="{col}" stroke="{INK}" stroke-width="{f2(sw)}" stroke-linejoin="round"/>'

def swipe(a, b, w, col, op, seed, bend=0.0):
    """highlighter swipe: a few overlapping passes with ragged ends, like a real marker"""
    q = random.Random(seed)
    dx, dy = b[0] - a[0], b[1] - a[1]; L = math.hypot(dx, dy); ux, uy = dx / L, dy / L; nx, ny = -uy, ux
    n = 4; s = []
    for i in range(n):
        o = (i - (n - 1) / 2) * w / n
        e0, e1 = q.uniform(-.05, .05) * L, q.uniform(-.05, .05) * L
        p0 = (a[0] + nx * o + ux * e0, a[1] + ny * o + uy * e0); p1 = (b[0] + nx * o + ux * e1, b[1] + ny * o + uy * e1)
        mx, my = (p0[0] + p1[0]) / 2 + nx * bend, (p0[1] + p1[1]) / 2 + ny * bend
        s.append(f'<path d="M{f2(p0[0])},{f2(p0[1])} Q{f2(mx)},{f2(my)} {f2(p1[0])},{f2(p1[1])}" stroke-width="{f2(w / n * 1.1)}"/>')
    return f'<g stroke="{col}" stroke-opacity="{op}" fill="none" stroke-linecap="butt">' + "".join(s) + '</g>'

def splat(cx, cy, r, col, op, seed):
    """ink splat: a blob, arms thrown outwards and loose drops"""
    q = random.Random(seed)
    s = [f'<g fill="{col}" stroke="{col}" stroke-linecap="round" opacity="{op}">', f'<circle cx="{f2(cx)}" cy="{f2(cy)}" r="{f2(r)}"/>']
    n = q.randint(9, 11); a0 = q.uniform(0, math.tau)
    for i in range(n):
        a = a0 + i / n * math.tau + q.uniform(-.18, .18)
        L = r * q.uniform(1.15, 1.95); w = r * q.uniform(.26, .5)
        ex, ey = cx + math.cos(a) * L, cy + math.sin(a) * L
        s.append(f'<line x1="{f2(cx + math.cos(a) * r * .6)}" y1="{f2(cy + math.sin(a) * r * .6)}" x2="{f2(ex)}" y2="{f2(ey)}" stroke-width="{f2(w)}"/>')
        if q.random() < .75:
            s.append(f'<circle cx="{f2(ex)}" cy="{f2(ey)}" r="{f2(w * q.uniform(.62, .9))}" stroke="none"/>')
        if q.random() < .6:
            d = L + r * q.uniform(.45, 1.1)
            s.append(f'<circle cx="{f2(cx + math.cos(a + q.uniform(-.1, .1)) * d)}" cy="{f2(cy + math.sin(a) * d)}" r="{f2(r * q.uniform(.08, .2))}" stroke="none"/>')
    # fill the gaps between arms so the centre reads as one blob
    for i in range(n):
        a = a0 + (i + .5) / n * math.tau
        s.append(f'<circle cx="{f2(cx + math.cos(a) * r * .78)}" cy="{f2(cy + math.sin(a) * r * .78)}" r="{f2(r * .42)}" stroke="none"/>')
    s.append('</g>')
    return "".join(s)

def burst(cx, cy, r, seed, col, inner=None):
    q = random.Random(seed); n = 26; out = []
    for rr_, c_ in ([(r, col)] + ([(r * .74, inner)] if inner else [])):
        q2 = random.Random(seed); p = []
        for i in range(n * 2):
            a = i / (n * 2) * math.tau
            rr = rr_ * (q2.uniform(.9, 1.22) if i % 2 == 0 else q2.uniform(.6, .7))
            p.append((cx + math.cos(a) * rr * 1.12, cy + math.sin(a) * rr * .92))
        out.append(f'<polygon points="{P(p)}" fill="{c_}"/>')
    return "".join(out)

def halftone(cx, cy, R, col, op, ang=20):
    s = []; st = 3.4; a = math.radians(ang); n = int(R / st) + 1
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            x, y = (i + (j % 2) * .5) * st, j * st * .87
            d = math.hypot(x, y) / R
            if d >= 1: continue
            r = 1.25 * (1 - d) ** .8
            if r < .18: continue
            s.append(f'<circle cx="{f2(cx + x * math.cos(a) - y * math.sin(a))}" cy="{f2(cy + x * math.sin(a) + y * math.cos(a))}" r="{f2(r)}"/>')
    return f'<g fill="{col}" fill-opacity="{op}">' + "".join(s) + '</g>'

def pencil(tx, ty, ang):
    hw = 7.4; cone = 18.5; g = 8.2
    s = [f'<g transform="translate({f2(tx)} {f2(ty)}) rotate({ang})" stroke="{INK}" stroke-linejoin="round" stroke-linecap="round">']
    s.append(f'<rect x="{cone}" y="{-hw}" width="260" height="{2 * hw}" fill="{YEL}" stroke-width="1.25"/>')
    s.append(f'<line x1="{cone + 2.6}" y1="{f2(-hw / 3)}" x2="270" y2="{f2(-hw / 3)}" stroke-width=".62"/><line x1="{cone + 2.6}" y1="{f2(hw / 3)}" x2="270" y2="{f2(hw / 3)}" stroke-width=".62"/>')
    s.append(f'<line x1="{cone + 4}" y1="{f2(-hw * .67)}" x2="270" y2="{f2(-hw * .67)}" stroke="#fff" stroke-opacity=".7" stroke-width="1.05"/>')
    # doodle hatching on the shaded facet
    for i in range(34):
        x = cone + 6 + i * 7.2
        s.append(f'<line x1="{f2(x)}" y1="{f2(hw * .88)}" x2="{f2(x + 2.6)}" y2="{f2(hw * .52)}" stroke-width=".42"/>')
    # ferrule + eraser (only seen on the widest pages)
    s.append(f'<rect x="188" y="{-hw - .5}" width="15" height="{2 * hw + 1}" fill="#fff" stroke-width="1.25"/><line x1="193" y1="{-hw}" x2="193" y2="{hw}" stroke-width=".7"/><line x1="198" y1="{-hw}" x2="198" y2="{hw}" stroke-width=".7"/>')
    s.append(f'<rect x="203" y="{-hw}" width="60" height="{2 * hw}" rx="3" fill="{RED}" stroke-width="1.25"/>')
    # sharpened wood with the scalloped paint edge, then the graphite
    s.append(f'<path d="M0,0 L{cone},{-hw} Q{cone + 3.2},{f2(-hw * .67)} {cone},{f2(-hw / 3)} Q{cone + 3.2},0 {cone},{f2(hw / 3)} Q{cone + 3.2},{f2(hw * .67)} {cone},{hw} Z" fill="#fff" stroke-width="1.25"/>')
    s.append(f'<path d="M0,0 L{g},{f2(-hw * g / cone)} Q{g + 1.3},0 {g},{f2(hw * g / cone)} Z" fill="{INK}" stroke-width="1.25"/>')
    s.append(f'<line x1="{g + 3.2}" y1="{f2(-hw * .22)}" x2="{cone - 3.4}" y2="{f2(-hw * .5)}" stroke-width=".45"/><line x1="{g + 4.4}" y1="{f2(hw * .16)}" x2="{cone - 4}" y2="{f2(hw * .3)}" stroke-width=".45"/>')
    s.append('</g>')
    return "".join(s)

# ---- characters. Local coords = GameRenderer: origin at the ground under the runner, y up is negative
def rot(p, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return (p[0] * c - p[1] * s, p[0] * s + p[1] * c)

def sprinter(s0, th):
    """the hero: drawn upright as on the page (the game's proportions), tipped into the frame, front foot landing on the road."""
    hip = (0.0, -21.0); neck = (5.6, -36.6); sh = (4.3, -32.6); head = (8.7, -46.0)
    rear = [hip, (-8.4, -12.6), (-19.4, -9.2)]
    front = [hip, (11.6, -18.6), (16.4, -6.4)]
    back_arm = [sh, (-6.2, -30.4), (-11.6, -22.6)]     # elbow back, forearm swinging down
    front_arm = [sh, (11.4, -27.6), (16.8, -35.2)]
    r_ = th - 2                                   # frame rotation => a couple of degrees of extra forward lean on the page
    fx, fy = rot(front[2], r_)
    tx = s0 - fx + 8; ty = wob(tx + fx) - ROADW / 2 - 1.7 - fy
    c = []
    N = 9   # motion blur on the legs: a smear trailing back along the road
    for i in range(N, 0, -1):
        op = 0.105 * (1 - i / (N + 1)) ** 1.25 + 0.012
        c.append(f'<g transform="translate({f2(tx - i * 1.5)} {f2(ty + i * .12)}) rotate({r_})" stroke="{INK}" stroke-opacity="{op:.3f}" stroke-width="4" fill="none">{poly(rear)}{poly(front)}</g>')
    c.append(f'<g transform="translate({f2(tx)} {f2(ty)}) rotate({r_})" fill="none">')
    # the game's three dashes behind a sprinting runner
    c.append(f'<g stroke="{INK}" stroke-width="2"><line x1="-33" y1="-33" x2="-21" y2="-33"/><line x1="-37" y1="-25.5" x2="-19" y2="-25.5"/><line x1="-34" y1="-18" x2="-22" y2="-18"/></g>')
    c.append(f'<path d="M2.6,-37.6 C-5,-45 -11,-35.5 -18,-40.5 S-27.5,-45.4 -32.5,-40.8" stroke="{RED}" stroke-width="4.3"/>')
    c.append(f'<g stroke="{INK}" stroke-width="4">{poly(back_arm)}{poly(rear)}{poly([hip, neck])}{poly(front)}{poly(front_arm)}</g>')
    c.append(f'<circle cx="{head[0]}" cy="{head[1]}" r="8" fill="#fff" stroke="{INK}" stroke-width="4"/>')
    # swooshes behind the kicking foot and the driving knee
    c.append(f'<g stroke="{INK}" stroke-width=".85"><path d="M-22.6,-12.6 q-4.4,2.2 -5.4,7"/><path d="M-25.4,-7 q-3,1.8 -3.6,5.2"/></g>')
    c.append('</g>')
    # the last push-off: a dust puff and grit left on the road behind
    bx = tx + fx - 30; by = wob(bx) - ROADW / 2 - 1.2
    puff = [(0, -.6, 2.2), (-3, -2.2, 1.9), (-5.2, .2, 1.7), (-2, 1.2, 1.5), (-9.8, -1.6, 1.0)]
    for dx, dy, r in puff:
        c.append(f'<circle cx="{f2(bx + dx)}" cy="{f2(by + dy)}" r="{r + .42}" fill="{INK}"/>')
    for dx, dy, r in puff:
        c.append(f'<circle cx="{f2(bx + dx)}" cy="{f2(by + dy)}" r="{r - .28}" fill="#fff"/>')
    for dx, dy, r in [(2, -5.4, .5), (-6, -5.6, .36), (-13.5, -3.6, .42), (-15, 1.2, .3)]:
        c.append(f'<circle cx="{f2(bx + dx)}" cy="{f2(by + dy)}" r="{r}" fill="{INK}"/>')
    return "".join(c)

def stick(col, p, scarf=False, torch=False, op=1.0):
    """GameRenderer.stick, on the ground"""
    hip = (0.0, -20.0); neck = (2.0, -36.0); s = [f'<g stroke="{col}" stroke-width="4" fill="none" opacity="{op}">']
    for o in range(2):
        sv = math.sin(p + o * math.pi); fx = sv * 12; fy = -max(0, math.cos(p + o * math.pi)) * 5; kx = sv * 6 + 4
        s.append(poly([hip, (kx, -10), (fx, fy)]))
    for o in range(2):
        if torch and o == 0: continue
        sv = math.sin(p + o * math.pi + math.pi)
        s.append(poly([(1.5, -31), (sv * 7, -24), (sv * 11 + 3, -18)]))
    s.append(poly([hip, neck]))
    s.append(f'<circle cx="4" cy="-45" r="8" fill="#fff"/>')
    if torch:
        hx, hy = 15.0, -29.0
        s.append(f'<polygon points="{P([(hx + 13, hy), (hx + 44, hy - 15), (hx + 44, hy + 15)])}" fill="#ffdd3c" fill-opacity=".5" stroke="none"/>')
        s.append(poly([(1.5, -31), (8, -25), (hx, hy)]))
        s.append(f'<rect x="{hx - 3}" y="{hy - 3}" width="11" height="6" rx="2" fill="#5b6170" stroke-width="2"/>')
        s.append(f'<polygon points="{P([(hx + 7, hy - 3), (hx + 12, hy - 6.5), (hx + 12, hy + 6.5), (hx + 7, hy + 3)])}" fill="#8a90a0" stroke-width="2"/>')
        s.append(f'<line x1="{hx + 13.5}" y1="{hy - 5.5}" x2="{hx + 13.5}" y2="{hy + 5.5}" stroke="{YEL}" stroke-width="3"/>')
    if scarf:
        s.append(f'<path d="M0,-37 Q-12,-41 -22,-36" stroke="{RED}"/>')
    s.append('</g>')
    return "".join(s)

def car(col=INK):
    s = [f'<g stroke="{col}" stroke-width="3">']
    s.append(f'<g stroke-width="2"><line x1="-36" y1="-30" x2="-62" y2="-30"/><line x1="-36" y1="-20" x2="-56" y2="-20"/><line x1="-36" y1="-12" x2="-64" y2="-12"/></g>')
    s.append(f'<polygon points="{P([(-28, -10), (-28, -24), (-12, -26), (-4, -38), (14, -38), (22, -26), (30, -22), (30, -10)])}" fill="{RED}"/>')
    s.append(f'<polygon points="{P([(-1, -27), (4, -35), (13, -35), (18, -27)])}" fill="#cfe6ff"/>')
    s.append(f'<circle cx="9" cy="-32" r="4" fill="#fff"/>')
    for wx in (-17, 18):
        s.append(f'<circle cx="{wx}" cy="-9" r="8" fill="{col}" stroke="none"/><circle cx="{wx}" cy="-9" r="3" fill="#fff" stroke="none"/>')
    s.append('</g>')
    return "".join(s)

def bike(col=INK, p=0.7, sp=0.5):
    s = [f'<g stroke="{col}" fill="none">', '<g stroke-width="3">']
    for wx in (-15.0, 15.0):
        s.append(f'<circle cx="{wx}" cy="-10" r="10"/>')
        s.append(poly([(wx + math.cos(sp) * 10, -10 + math.sin(sp) * 10), (wx - math.cos(sp) * 10, -10 - math.sin(sp) * 10)]))
    s.append(poly([(-15, -10), (-3, -26), (10, -26), (15, -10)])); s.append(poly([(-3, -26), (1, -10), (-15, -10)])); s.append(poly([(10, -26), (12, -32)]))
    s.append('</g><g stroke-width="4">')
    cr = (1 + math.cos(p) * 6, -10 + math.sin(p) * 6); cr2 = (1 - math.cos(p) * 6, -10 - math.sin(p) * 6)
    s.append(poly([(-4, -28), (cr[0] + 3, (cr[1] - 28) / 2 - 2), cr])); s.append(poly([(-4, -28), (cr2[0] + 3, (cr2[1] - 28) / 2 - 2), cr2]))
    s.append(poly([(-4, -28), (4, -44)])); s.append(poly([(2, -40), (12, -32)]))
    s.append('<circle cx="7" cy="-52" r="8" fill="#fff"/></g>')
    s.append(f'<g stroke-width="2"><line x1="-30" y1="-44" x2="-46" y2="-44"/><line x1="-32" y1="-32" x2="-52" y2="-32"/><line x1="-30" y1="-20" x2="-44" y2="-20"/></g></g>')
    return "".join(s)

def pogo(col=INK, comp=6.0):
    peg = -20 - comp; bar = peg - 30
    s = [f'<g stroke="{col}" fill="none">', poly([(0, 1), (0, -5)], stroke_width=4)]
    s.append(poly([((5 if i % 2 else -5), -5 + (peg + 5) * i / 8) for i in range(9)], stroke=RED, stroke_width=2.5))
    s.append(poly([(0, peg + 2), (4, bar)], stroke=GREY, stroke_width=4)); s.append(poly([(-6, peg), (7, peg)], stroke=GREY, stroke_width=3.5))
    s.append('<g stroke-width="4">' + poly([(1, peg - 1), (9, peg - 11), (-6, peg - 19)]) + poly([(-6, peg - 19), (-2, peg - 38)]) + poly([(-3, peg - 34), (-4, peg - 26), (4, bar)]) + '</g>')
    s.append(f'<circle cx="4" cy="{bar}" r="3" fill="{col}" stroke="none"/><circle cx="1" cy="{peg - 47}" r="8" fill="#fff" stroke-width="3.5"/></g>')
    return "".join(s)

# ------------------------------------------------------------------ the scene
def build(name, outdir):
    F = FORMATS[name]; W, H, K, deluxe = F["W"], F["H"], F["K"], F["deluxe"]
    th = math.radians(F["th"]); AX, AY = F["ax"] * W, F["ay"] * H
    wide = W > H * 1.2
    cs, sn = math.cos(th), math.sin(th)
    quad = [(F2[0] * W, F2[1] * H) for F2 in (PERSP["tl"], PERSP["tr"], PERSP["br"], PERSP["bl"])]
    corners = [(0, 0), (W, 0), (W, H), (0, H)]
    h_out2src = homography(corners, quad); h_src2out = homography(quad, corners)
    def page(s, n):     # road frame -> final page px (after the perspective)
        x, y = AX + K * (s * cs + n * sn), AY + K * (-s * sn + n * cs)
        return apply_h(h_src2out, x, y)
    y_lo, y_hi = F["top"] * H, (1 - F["bot"]) * H
    def ok(s, n, r=0.0, pad=0.0):
        x, y = page(s, n); rp = r * K
        if x < -rp or x > W + rp or y < -rp or y > H + rp: return False
        if F["top"] and y - rp < y_lo + pad: return False
        if F["bot"] and y + rp > y_hi - pad: return False
        return True

    under, speed, conf, back, haz, road, top = [], [], [], [], [], [], []
    lean = (30 - F["th"]) * -0.25    # the pose already leans into the run

    # ---- highlighter swipes
    sw = [((-50, -27), (23, -33.5), 12.5, YEL, .6, 1, 1.5), ((-36, -39.5), (5, -43), 4.6, YEL, .5, 2, .6),
          ((1, 20), (74, 14.5), 9.6, PINK, .36, 3, -1.6), ((-56, 15.5), (-16, 14.2), 5.4, PINK, .3, 4, .6),
          ((62, -70), (128, -76), 8.5, YEL, .55, 5, 1), ((-182, -70), (-112, -75), 8, PINK, .32, 6, 1),
          ((-175, 42), (-98, 37), 8.5, YEL, .55, 7, -1), ((98, 50), (165, 45), 7, PINK, .32, 8, .8),
          ((-120, -44), (-70, -47), 5, YEL, .5, 9, .5)]
    if deluxe:
        sw += [((30, 48), (86, 43), 6, YEL, .55, 10, .6), ((-10, -78), (40, -83), 6, PINK, .3, 11, .6)]
    for a, b, w, col, op, seed, bend in sw:
        ya, yb = page(*a)[1], page(*b)[1]; m = w * K * .6
        if not F["top"] or (min(ya, yb) - m > y_lo and max(ya, yb) + m < y_hi):
            under.append(swipe(a, b, w, col, op, seed, bend))

    # ---- deluxe: flash behind the hero + halftone
    if deluxe:
        under.append(halftone(46, 36, 26, PINK, .5))
        under.append(halftone(-150, -30, 30, PINK, .45, 10) + halftone(140, -30, 30, YEL, .9, 50) if wide else "")
        under.append(burst(5, -27, 41, 12, YEL, "#ffffff"))

    # ---- splats
    spl = [(*pp(1105, 1395), 5.6, YEL, 1, 3), (*pp(250, 2215), 4.6, PINK, .62, 5), (*pp(770, 2200), 3.3, YEL, 1, 9), (*pp(105, 1270), 3.1, PINK, .62, 11),
           (-96, -64, 4.6, PINK, .62, 13), (-142, 20, 5.4, YEL, 1, 15), (102, 44, 4.6, YEL, 1, 17), (132, -46, 4.4, PINK, .62, 19), (-32, -98, 4.4, YEL, 1, 21),
           (-200, -30, 5, YEL, 1, 23), (60, -98, 4, PINK, .62, 25)]
    for s_, n_, r, col, op, seed in spl:
        if ok(s_, n_, r * 2.3):
            under.append(splat(s_, n_, r, col, op, seed))

    bs, bn = pp(850, 965)
    # ---- manga speed lines, parallel to the run
    q = random.Random(31)
    def sline(s0, n, L, w):
        if not (ok(s0, n, 0, 26) and ok(s0 - L, n, 0, 26)): return
        speed.append(f'<polygon points="{P([(s0, n), (s0 - L * .14, n - w / 2), (s0 - L, n), (s0 - L * .14, n + w / 2)])}"/>')
    for _ in range(int((520 if deluxe else 440) * F.get('sl', 1))):
        n = q.uniform(-112, 86); s0 = q.uniform(-235, 185); L = q.uniform(24, 68); w = q.uniform(.45, 1.5)
        if -5 < n < 6.5: continue                                # keep the road itself clean
        if abs(n - bn) < 15 and s0 > bs - 16 and s0 - L < bs + 16: continue   # nor across the bottle
        if -64 < n <= -5 and s0 > -17 and s0 - L < 40: continue  # nothing across the hero
        if n < 0 and s0 > 36 and s0 - L < 36 + (-n) * 1.9 + 16 and s0 > 36 + (-n) * 1.9 - 22: continue   # nor across the pencil
        sline(s0, n, L, w)
    for n, s0, L, w in [(-52, -18, 46, 1.2), (-46, -24, 30, .7), (-33.5, -39, 38, 1.1), (-22, -40, 52, 1.5), (-10.5, -31, 44, 1.0), (-58, -6, 40, .8),
                        (9.5, -6, 58, 1.4), (13, 14, 40, .8), (25.5, 30, 52, 1.2), (31, 8, 36, .7)]:
        sline(s0, n, L, w)

    # ---- confetti
    q = random.Random(4); cols = [RED, YEL, GRN, INK, PINK, YEL, GRN]
    for _ in range(int((900 if deluxe else 620) * F.get('cf', 1))):
        s_, n_ = q.uniform(-240, 190), q.uniform(-118, 92)
        kind = q.random(); col = q.choice(cols); a = q.uniform(0, 180); w, h = q.uniform(1.6, 2.8), q.uniform(.75, 1.25)
        if -9 < n_ < 7 or (-62 < n_ < 0 and -22 < s_ < 26): continue
        if not ok(s_, n_, 2, 8): continue
        if kind < .7:
            conf.append(f'<rect x="{f2(-w / 2)}" y="{f2(-h / 2)}" width="{f2(w)}" height="{f2(h)}" rx=".2" fill="{col}" transform="translate({f2(s_)} {f2(n_)}) rotate({a:.0f})"/>')
        elif kind < .88:
            conf.append(f'<polygon points="0,-1.3 1.2,.8 -1.2,.8" fill="{col}" transform="translate({f2(s_)} {f2(n_)}) rotate({a:.0f})"/>')
        else:
            conf.append(f'<path d="M-1.8,0 q.9,-1.6 1.8,0 t1.8,0" fill="none" stroke="{col}" stroke-width=".7" stroke-linecap="round" transform="translate({f2(s_)} {f2(n_)}) rotate({a:.0f})"/>')

    # ---- hazards
    stars = [(*pp(1040, 2125), 9.2, .15), (*pp(545, 2262), 3.7, 1.1), (-100, 24, 6, .2), (-160, 32, 8, .6), (-46, 42, 5, .9), (120, 30, 8, .3),
             (150, -62, 6, .5), (96, -98, 5, .1), (-20, 64, 7, .7), (62, 60, 5, .4), (-140, -84, 6, .8), (-205, -6 - 60, 7, .2), (170, 6, 5, .9)]
    if deluxe:
        stars[0] = (62, 40, 7.6, .15)
        stars[1] = (4, 38, 4.4, 1.1)
        stars += [(*pp(1225, 1420), 3.6, .6)]
        if wide: stars += [(*pp(175, 985), 7, .3), (*pp(505, 842), 3.3, .5)]
    else:
        stars += [(*pp(175, 985), 7, .3), (*pp(1218, 1745), 4.2, .6), (*pp(505, 842), 3.3, .5)]
    for s_, n_, r, ro in stars:
        if ok(s_, n_, r * 1.32, 3):
            haz.append(star(s_, n_, r, ro))
    # a spike gate like the stages have: two columns with a gap for the road
    for i in range(7):
        for n_ in (-86 - i * 12.4, 20 + i * 12.4):
            if ok(-78, n_, 9): haz.append(star(-78 + (.8 if i % 2 else -.8), n_, 6.6, .25 + i * .5))

    # ---- ink bottles
    bs, bn = pp(850, 965)
    if ok(bs, bn, 12): haz.append(flying_bottle(bs, bn, .6, 18 + 30 - F["th"]))
    for s_, n_, k, ro in [(-106, -78, .46, -14), (136, 14, .5, 12)] + ([(-176, -40, .4, 10)] if deluxe else []):
        if ok(s_, n_, 14): haz.append(flying_bottle(s_, n_, k, ro))

    # ---- deluxe: the rival on its own line, and the red car on another
    if deluxe:
        def rl(s_): return 50 - (s_ - 14) * .12 + wob(s_ * 1.7 + 9) * .5
        line = [(s_, rl(s_)) for s_ in np.arange(12 if not wide else -40, 150, 1.5)]
        back.append(f'<path d="{smooth(line)}" stroke="{PINK}" stroke-opacity=".6" stroke-width="3" fill="none"/>')
        rs = 30
        back.append(f'<g transform="translate({rs} {f2(rl(rs) - 1.5)}) rotate({f2(F["th"] * .55 + 6)}) scale(.62)" opacity=".85">' + stick(PINK, 1.15) +
                    f'<g stroke="{PINK}" stroke-width="2"><line x1="-20" y1="-40" x2="-38" y2="-40"/><line x1="-20" y1="-28" x2="-38" y2="-28"/><line x1="-20" y1="-16" x2="-38" y2="-16"/></g></g>')
        if not wide:
            def cy(s_): return -66.5 + (s_ - 18) * -.07 + wob(s_ * 1.4 + 4) * .6
            cl = [(s_, cy(s_)) for s_ in np.arange(-22, 36, 1.5)]
            cl = [p_ for p_ in cl if ok(p_[0], p_[1], 3)]
            if len(cl) > 8:
                back.append(f'<path d="{smooth(cl)}" stroke="{INK}" stroke-width="2.6" fill="none"/>')
                back.append(f'<g transform="translate(9 {f2(cy(9) - 1.3)}) rotate(-4) scale(.54)">' + car() + '</g>')

    # ---- the road: black wobbly line, the newest stretch still glowing with highlighter
    ss = list(np.arange(-260, TIP + .01, 1.0))
    fresh = [(s_, wob(s_)) for s_ in ss if s_ >= TIP - 33]
    road.append(f'<path d="{smooth(fresh)}" stroke="{GRN}" stroke-opacity=".3" stroke-width="15.5" fill="none"/>')
    road.append(f'<path d="{smooth(fresh)}" stroke="{GRN}" stroke-opacity=".8" stroke-width="9.4" fill="none"/>')
    road.append(f'<path d="{smooth([(s_, wob(s_)) for s_ in ss])}" stroke="{INK}" stroke-width="{ROADW}" fill="none"/>')
    for s_, n_, L, a in [(TIP - 5, -10.2, 3.4, -80), (TIP - 15, -9.4, 2.6, -100), (TIP - 25, 9.2, 3, 80), (TIP - 10, 10, 2.4, 70), (TIP + 5.5, 8, 3.2, 35), (TIP - 30, -8.6, 2.2, -110)]:
        r_ = math.radians(a)
        road.append(f'<line x1="{f2(s_)}" y1="{f2(n_)}" x2="{f2(s_ + math.cos(r_) * L)}" y2="{f2(n_ + math.sin(r_) * L)}" stroke="{GRN}" stroke-width="1"/>')
    road.append(twinkle(TIP - 21, -12.5, 2.4, GRN, .5) + twinkle(TIP + 11, 5.4, 1.8, GRN, .5) + twinkle(TIP - 2, 13.6, 1.5, YEL, .5))
    # graphite crumbs and scribble ticks where the pencil is working
    for dx, dy, r in [(2.6, 3.6, .46), (5.2, 5.4, .3), (-1.4, 4.6, .34), (7.4, 2.2, .26), (4, -4.4, .3)]:
        road.append(f'<circle cx="{f2(TIP + dx)}" cy="{f2(wob(TIP) + dy)}" r="{r}" fill="{INK}"/>')
    road.append(f'<g stroke="{INK}" stroke-width=".7" fill="none"><path d="M{TIP + 5.4},{f2(wob(TIP) - 1.4)} q2.4,.2 3.6,2.2"/><path d="M{TIP + 7.6},{f2(wob(TIP) - 4)} q3,.4 4.6,3"/></g>')

    # ---- the giant pencil (drawn after the road so the point sits on the end of the line)
    top.append(pencil(TIP + .4, wob(TIP) - .3, -28))

    # ---- deluxe, wide pages: the other four ways to run, chasing along the same road
    if deluxe and wide:
        def on_road(s0, body, sc=.92, r=0.0, lift=0.0):
            return f'<g transform="translate({s0} {f2(wob(s0) - ROADW / 2 - lift)}) rotate({r}) scale({sc})">{body}</g>'
        top.append(on_road(-172, stick(INK, 1.1, torch=True), .8, F["th"] * .5 + 3))
        top.append(on_road(-134, car(), .8))
        top.append(on_road(-96, pogo(), .8, 7, 7))
        top.append(f'<g stroke="{INK}" stroke-width=".7" fill="none"><path d="M-100.5,{f2(wob(-96) - 3.6)} q-2,-2.2 -.6,-4.6"/><path d="M-92.5,{f2(wob(-96) - 3.6)} q2,-2.2 .6,-4.6"/></g>')
        top.append(on_road(-58, bike(), .8))

    # ---- the hero
    top.append(sprinter(5, F["th"]))

    grp = (f'<g transform="translate({f2(AX)} {f2(AY)}) rotate({-F["th"]}) scale({K})" stroke-linecap="round" stroke-linejoin="round">'
           + "".join(under) + f'<g fill="{INK}">' + "".join(speed) + '</g>' + "".join(conf) + "".join(back) + "".join(haz) + "".join(road) + "".join(top) + '</g>')

    # ---- paper: white graph paper, tilted
    xs = [p_[0] for p_ in quad]; ys = [p_[1] for p_ in quad]
    vx0, vy0, vx1, vy1 = min(xs) - 8, min(ys) - 8, max(xs) + 8, max(ys) + 8
    gstep = 7.5 * K; g = []; ext = max(W, H) * 1.6
    k_ = -int(ext / gstep)
    while k_ * gstep < ext:
        v = k_ * gstep
        g.append(f'<line x1="{f2(v)}" y1="{-ext}" x2="{f2(v)}" y2="{ext}"/><line x1="{-ext}" y1="{f2(v)}" x2="{ext}" y2="{f2(v)}"/>')
        k_ += 1
    paper = (f'<rect x="{vx0}" y="{vy0}" width="{vx1 - vx0}" height="{vy1 - vy0}" fill="#fff"/>'
             f'<g transform="translate({W / 2} {H / 2}) rotate(-6)" stroke="{GRID}" stroke-width="{f2(.3 * K)}">' + "".join(g) + '</g>')

    sw_, sh_ = int((vx1 - vx0) * SS), int((vy1 - vy0) * SS)
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{sw_}" height="{sh_}" viewBox="{vx0} {vy0} {vx1 - vx0} {vy1 - vy0}">{paper}{grp}</svg>'
    tmp = os.path.join(outdir, "_" + name)
    open(tmp + ".svg", "w").write(svg)
    subprocess.run(["rsvg-convert", tmp + ".svg", "-o", tmp + ".png"], check=True)
    Image.MAX_IMAGE_PIXELS = None
    src = Image.open(tmp + ".png").convert("RGB")
    # output px (at SS) -> source px
    q4 = [((x - vx0) * SS, (y - vy0) * SS) for x, y in quad]
    co = homography([(0, 0), (W * SS, 0), (W * SS, H * SS), (0, H * SS)], q4)
    out = src.transform((W * SS, H * SS), Image.Transform.PERSPECTIVE, tuple(co), Image.Resampling.BICUBIC)
    out = out.resize((W, H), Image.Resampling.LANCZOS)
    dst = os.path.join(outdir, name + ".png")
    out.save(dst, optimize=True)
    os.remove(tmp + ".png"); os.remove(tmp + ".svg")
    return dst

if __name__ == "__main__":
    outdir = sys.argv[1]; os.makedirs(outdir, exist_ok=True)
    for n in (sys.argv[2:] or FORMATS):
        print(build(n, outdir), flush=True)
