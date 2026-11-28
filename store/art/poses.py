"""なぞってラン 走り方5種の決めポーズ (1500x1500, 透明背景).  --game を付けるとゲームと同じ色の版。
Shapes and proportions follow App/LineDash/Game/GameRenderer.swift; colours are limited to the store palette.

  python3 store/art/poses.py <outdir>
"""
import math, os, subprocess, sys

INK = "#24242c"; RED = "#e3342f"; YEL = "#ffd400"; GRN = "#8fd62a"
S = 1500
GAME = False     # True: the in-game colours for the parts the 5-colour palette cannot show (grey pogo pole and flashlight, light blue windscreen)

def P(p):
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in p)
def pl(p, **kw):
    a = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in kw.items())
    return f'<polyline points="{P(p)}" {a}/>'
def dashes(rows, w=2):
    return f'<g stroke="{INK}" stroke-width="{w}">' + "".join(f'<line x1="{a}" y1="{y}" x2="{b}" y2="{y}"/>' for a, b, y in rows) + '</g>'

def run():
    hip = (0.0, -21.0); neck = (5.6, -36.6); sh = (4.3, -32.6)
    s = [dashes([(-35, -22, -34), (-41, -20, -25.5), (-36, -23, -17)])]
    s.append(f'<path d="M2.6,-37.6 C-5,-45 -11,-35.5 -18,-40.5 S-27.5,-45.4 -33,-40.6" stroke="{RED}" stroke-width="4.3"/>')
    s.append(f'<g stroke="{INK}" stroke-width="4">' + pl([sh, (-5.6, -29.4), (-10.8, -36.6)]) + pl([hip, (-8.4, -12.6), (-19.4, -9.2)]) + pl([hip, neck])
             + pl([hip, (11.6, -18.6), (16.4, -6.4)]) + pl([sh, (11.4, -27.6), (16.8, -35.2)]) + '</g>')
    s.append(f'<circle cx="8.7" cy="-46" r="8" fill="#fff" stroke="{INK}" stroke-width="4"/>')
    s.append(f'<g stroke="{INK}" stroke-width=".9"><path d="M-22.6,-12.6 q-4.4,2.2 -5.4,7"/><path d="M-25.6,-7 q-3,1.8 -3.6,5.2"/></g>')
    return "".join(s), dict(k=19.5, rot=4, cx=-9.5, cy=-27)

def pogo():
    comp = 9.0; peg = -20 - comp; bar = peg - 30       # spring fully stretched: on the way up
    s = [f'<g stroke="{INK}" stroke-width="1.6"><line x1="-13" y1="6" x2="-16" y2="15"/><line x1="-5" y1="8" x2="-6.5" y2="19"/><line x1="4" y1="7" x2="4.5" y2="16"/></g>']
    s.append(f'<g stroke="{INK}" stroke-width="1.1"><path d="M-8,3 q-3.4,-2.6 -2.6,-6.4"/><path d="M8,3 q3.4,-2.6 2.6,-6.4"/></g>')
    s.append(pl([(0, 1), (0, -5)], stroke=INK, stroke_width=4))
    s.append(pl([((5 if i % 2 else -5), -5 + (peg + 5) * i / 8) for i in range(9)], stroke=RED, stroke_width=2.6))
    pole = '#7d8494' if GAME else INK
    s.append(pl([(0, peg + 2), (4, bar)], stroke=pole, stroke_width=4 if GAME else 3.2)); s.append(pl([(-6, peg), (7, peg)], stroke=pole, stroke_width=3.5))
    s.append(f'<g stroke="{INK}" stroke-width="4">' + pl([(1, peg - 1), (9, peg - 11), (-6, peg - 19)]) + pl([(-6, peg - 19), (-2, peg - 38)]) + pl([(-3, peg - 34), (-4, peg - 26), (4, bar)]) + '</g>')
    s.append(f'<circle cx="4" cy="{bar}" r="3" fill="{INK}"/><circle cx="1" cy="{peg - 47}" r="8" fill="#fff" stroke="{INK}" stroke-width="4"/>')
    return "".join(s), dict(k=15.5, rot=11, cx=-1, cy=-36)

def bike():
    p = 0.75; sp = 0.6
    s = [dashes([(-48, -31, -47), (-56, -34, -35), (-50, -32, -23), (-44, -30, -6)])]
    s.append(f'<g stroke="{INK}" stroke-width="3">')
    for wx in (-15.0, 15.0):
        s.append(f'<circle cx="{wx}" cy="-10" r="10"/>')
        for a in (sp, sp + math.pi / 2):
            s.append(pl([(wx + math.cos(a) * 10, -10 + math.sin(a) * 10), (wx - math.cos(a) * 10, -10 - math.sin(a) * 10)], stroke_width=1.6))
    s.append(pl([(-15, -10), (-3, -26), (10, -26), (15, -10)]) + pl([(-3, -26), (1, -10), (-15, -10)]) + pl([(10, -26), (12, -32)]) + '</g>')
    cr = (1 + math.cos(p) * 6, -10 + math.sin(p) * 6); cr2 = (1 - math.cos(p) * 6, -10 - math.sin(p) * 6)
    s.append(f'<g stroke="{INK}" stroke-width="4">' + pl([(-4, -28), (cr[0] + 3, (cr[1] - 28) / 2 - 2), cr]) + pl([(-4, -28), (cr2[0] + 3, (cr2[1] - 28) / 2 - 2), cr2])
             + pl([(-4, -28), (7.4, -41.4)]) + pl([(5, -38.4), (5.4, -30.6), (12, -32)]) + '</g>')       # leaning right over the bars
    s.append(f'<circle cx="13" cy="-48.2" r="8" fill="#fff" stroke="{INK}" stroke-width="4"/>')
    return "".join(s), dict(k=17.5, rot=-9, cx=-9, cy=-27)

def car():
    s = [dashes([(-64, -36, -31), (-72, -36, -21), (-62, -36, -12)])]
    puff = [(-36.5, -3.4, 3.2), (-40.6, -5.6, 2.8), (-43.6, -2.4, 2.6), (-47.6, -4.6, 1.9)]
    s += [f'<circle cx="{x}" cy="{y}" r="{r + .55}" fill="{INK}"/>' for x, y, r in puff] + [f'<circle cx="{x}" cy="{y}" r="{r - .35}" fill="#fff"/>' for x, y, r in puff]
    s.append(f'<g stroke="{INK}" stroke-width="3">')
    s.append(f'<polygon points="{P([(-28, -10), (-28, -24), (-12, -26), (-4, -38), (14, -38), (22, -26), (30, -22), (30, -10)])}" fill="{RED}"/>')
    s.append(f'<polygon points="{P([(-1, -27), (4, -35), (13, -35), (18, -27)])}" fill="{'#cfe6ff' if GAME else '#fff'}"/>')
    s.append('<circle cx="9" cy="-32" r="4" fill="#fff"/></g>')
    s.append(f'<rect x="26.6" y="-20.4" width="3.4" height="4.6" rx="1" fill="{YEL}" stroke="{INK}" stroke-width="1.2"/>')
    for wx in (-17, 18):
        s.append(f'<circle cx="{wx}" cy="-9" r="8" fill="{INK}"/><circle cx="{wx}" cy="-9" r="3" fill="#fff"/>')
    return "".join(s), dict(k=13.6, rot=-10, cx=-19, cy=-21)

def walk():
    hip = (0.0, -20.0); neck = (2.6, -36.0); hx, hy = 16.0, -30.0
    s = [dashes([(-30, -17, -38), (-34, -16, -27), (-30, -17, -16)])]
    s.append(f'<polygon points="{P([(hx + 13, hy), (hx + 50, hy - 20), (hx + 50, hy + 20)])}" fill="{YEL}" fill-opacity=".38"/>')
    s.append(f'<polygon points="{P([(hx + 13, hy), (hx + 36, hy - 8.5), (hx + 36, hy + 8.5)])}" fill="{YEL}" fill-opacity=".3"/>')
    s.append(f'<g stroke="{INK}" stroke-width="4">' + pl([hip, (-5, -10), (-13.5, -1.6)]) + pl([hip, (9, -11), (13.6, 0)])            # a big stride
             + pl([(2, -31.4), (-6, -25), (-9.6, -17)]) + pl([hip, neck]) + pl([(2, -31.4), (8.4, -25.4), (hx, hy)]) + '</g>')
    s.append(f'<circle cx="5" cy="-45" r="8" fill="#fff" stroke="{INK}" stroke-width="4"/>')
    s.append(f'<rect x="{hx - 3}" y="{hy - 3}" width="11" height="6" rx="2" fill="{'#5b6170' if GAME else INK}" stroke="{INK}" stroke-width="2"/>')
    s.append(f'<polygon points="{P([(hx + 7, hy - 3), (hx + 12, hy - 6.5), (hx + 12, hy + 6.5), (hx + 7, hy + 3)])}" fill="{'#8a90a0' if GAME else '#fff'}" stroke="{INK}" stroke-width="2"/>')
    s.append(f'<line x1="{hx + 13.5}" y1="{hy - 5.5}" x2="{hx + 13.5}" y2="{hy + 5.5}" stroke="{YEL}" stroke-width="3"/>')
    s.append(f'<rect x="{hx}" y="{hy - 4.6}" width="3" height="1.6" fill="{RED}"/>')
    return "".join(s), dict(k=13.4, rot=0, cx=22, cy=-27)

POSES = dict(run=run, pogo=pogo, bike=bike, car=car, walk=walk)

MARGIN = 110      # px kept clear on the tightest side

def render(body, k, rot, tx, ty, size, dst):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">'
           f'<g transform="translate({tx:.2f} {ty:.2f}) scale({k:.4f}) rotate({rot})" fill="none" stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>')
    open(dst + ".svg", "w").write(svg)
    subprocess.run(["rsvg-convert", dst + ".svg", "-o", dst], check=True); os.remove(dst + ".svg")

if __name__ == "__main__":
    from PIL import Image
    args = [a for a in sys.argv[1:] if a != "--game"]; GAME = "--game" in sys.argv     # --game: in-game colours, files get a _game suffix
    out = args[0]; os.makedirs(out, exist_ok=True)
    for name in (args[1:] or POSES):
        body, o = POSES[name]()
        dst = os.path.join(out, f"pose_{name}{'_game' if GAME else ''}.png")
        # first pass on a big canvas to measure, second pass scaled and centred to fill the square
        render(body, 10, o["rot"], 2000, 2000, 4000, dst)
        x0, y0, x1, y1 = Image.open(dst).getbbox()
        f = (S - 2 * MARGIN) / max(x1 - x0, y1 - y0)
        render(body, 10 * f, o["rot"], S / 2 - ((x0 + x1) / 2 - 2000) * f, S / 2 - ((y0 + y1) / 2 - 2000) * f, S, dst)
        print(dst, Image.open(dst).getbbox())
