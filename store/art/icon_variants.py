"""なぞってラン アプリアイコンの候補いろいろ (1024x1024, 角丸なし, 透明なし).
  python3 store/art/icon_variants.py <outdir>      -> icon_<name>.png
"""
import math, os, subprocess, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keyart as k
from PIL import Image

S = 1024
INK, RED, YEL, GRN, GRID = k.INK, k.RED, k.YEL, k.GRN, k.GRID

def grid(col=GRID, step=128, w=7, op=1.0, off=64):
    return f'<g stroke="{col}" stroke-width="{w}" stroke-opacity="{op}">' + "".join(
        f'<line x1="{v}" y1="-50" x2="{v}" y2="{S + 50}"/><line x1="-50" y1="{v}" x2="{S + 50}" y2="{v}"/>' for v in range(off - step, S + step, step)) + '</g>'

def runner(foot, K, r, lw=4.4, dashes=False, scarf=True, col=INK, head="#fff"):
    """sprint pose; `foot` = page position where the front foot lands"""
    hip = (0.0, -21.0); neck = (5.6, -36.6); sh = (4.3, -32.6)
    fx, fy = k.rot((16.4, -6.4 + lw / 2), r)
    tx, ty = foot[0] - fx * K, foot[1] - fy * K
    s = [f'<g transform="translate({tx:.1f} {ty:.1f}) rotate({r}) scale({K})" fill="none" stroke-linecap="round" stroke-linejoin="round">']
    if dashes:
        s.append(f'<g stroke="{col}" stroke-width="{lw * .62:.2f}"><line x1="-35" y1="-34" x2="-23" y2="-34"/><line x1="-41" y1="-25.5" x2="-21" y2="-25.5"/><line x1="-36" y1="-17" x2="-24" y2="-17"/></g>')
    if scarf:
        s.append(f'<path d="M2.6,-37.6 C-4.5,-45.2 -9.6,-36.2 -15.6,-40.4 S-22.4,-44.4 -26.4,-40.8" stroke="{RED}" stroke-width="{lw + .3:.2f}"/>')
    s.append(f'<g stroke="{col}" stroke-width="{lw}">' + k.poly([sh, (-6.2, -30.4), (-11.6, -22.6)]) + k.poly([hip, (-8.4, -12.6), (-19.4, -9.2)]) + k.poly([hip, neck])
             + k.poly([hip, (11.6, -18.6), (16.4, -6.4)]) + k.poly([sh, (11.4, -27.6), (16.8, -35.2)]) + '</g>')
    s.append(f'<circle cx="8.7" cy="-46" r="8" fill="{head}" stroke="{col}" stroke-width="{lw}"/></g>')
    return "".join(s)

def road(p0, p1, w, bend=14, col=INK, extra=""):
    mx, my = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
    q1 = (p0[0] * .7 + p1[0] * .3, p0[1] * .7 + p1[1] * .3 + bend); q2 = (p0[0] * .3 + p1[0] * .7, p0[1] * .3 + p1[1] * .7 - bend)
    return f'<path d="M{p0[0]},{p0[1]} Q{q1[0]:.0f},{q1[1]:.0f} {mx:.0f},{my:.0f} T{p1[0]},{p1[1]}" stroke="{col}" stroke-width="{w}" fill="none" stroke-linecap="round" {extra}/>'

def yon(p0, p1, x):       # height of a straight road at x
    return p0[1] + (p1[1] - p0[1]) * (x - p0[0]) / (p1[0] - p0[0])

def pencil(tip, ang, K):
    return f'<g transform="translate({tip[0]} {tip[1]}) scale({K})" stroke-linecap="round" stroke-linejoin="round">' + k.pencil(0, 0, ang) + '</g>'
def star(c, r, ro=.2):
    return f'<g transform="translate({c[0]} {c[1]}) scale({r / 13})">' + k.star(0, 0, 10, ro, 1.25) + '</g>'
def bg(col):
    return f'<rect width="{S}" height="{S}" fill="{col}"/>'

def v_yellow():
    a, b = (-60, 935), (1090, 705)
    return (bg(YEL) + grid("#fff", 128, 7, .38) + road(a, b, 70)
            + runner((650, yon(a, b, 650) - 35), 12.5, 10, 4.6, dashes=True))

def v_dark():
    a, b = (-60, 800), (1090, 620); c = (512, 512); R = 410
    inner = bg("#fff") + grid() + f'<path d="M600,{yon(a, b, 600):.0f} L1090,620" stroke="{GRN}" stroke-opacity=".8" stroke-width="150" stroke-linecap="round"/>' + road(a, b, 62) + star((790, 800), 120)
    return (bg(INK) + f'<defs><clipPath id="c"><circle cx="{c[0]}" cy="{c[1]}" r="{R}"/></clipPath></defs><g clip-path="url(#c)">' + inner + '</g>'
            + f'<circle cx="{c[0]}" cy="{c[1]}" r="{R}" fill="none" stroke="{YEL}" stroke-width="26"/>'
            + runner((610, yon(a, b, 610) - 31), 9.2, 9, 5.0))

def v_burst():
    a, b = (-60, 945), (1090, 745)
    burst = f'<g transform="translate(520 520) scale(11.4)">' + k.burst(0, 0, 41, 12, YEL, "#fff") + '</g>'
    return (bg("#fff") + grid() + burst + road(a, b, 66)
            + runner((650, yon(a, b, 650) - 33), 12.3, 10, 4.6, dashes=True))

def closeup(back, gridcol, gop):
    s = [bg(back), grid(gridcol, 128, 7, gop)]
    s.append(f'<g stroke="{INK}" stroke-width="54" stroke-linecap="round"><line x1="60" y1="600" x2="250" y2="600"/><line x1="-20" y1="740" x2="290" y2="740"/><line x1="90" y1="880" x2="300" y2="880"/></g>')
    s.append(f'<g fill="none" stroke-linecap="round" stroke-linejoin="round">'
             f'<path d="M520,690 L400,1100" stroke="{INK}" stroke-width="128"/><path d="M490,790 L720,900 L850,740" stroke="{INK}" stroke-width="128"/>'
             f'<path d="M500,668 C330,520 250,720 90,600 S-80,470 -140,520" stroke="{RED}" stroke-width="132"/>'
             f'<circle cx="610" cy="400" r="246" fill="#fff" stroke="{INK}" stroke-width="128"/></g>')
    return "".join(s)
def v_face():
    return closeup("#fff", GRID, 1)
def v_face_yellow():
    return closeup(YEL, "#fff", .38)

def v_pencil():
    a, b = (-60, 800), (470, 668)
    return (bg("#fff") + grid() + f'<path d="M250,{yon(a, b, 250):.0f} L{b[0]},{b[1]}" stroke="{GRN}" stroke-opacity=".8" stroke-width="150" stroke-linecap="round"/>'
            + road(a, b, 58, 6) + pencil((b[0] + 6, b[1] - 4), -47, 27) + runner((258, yon(a, b, 258) - 29), 7.6, 12, 5.2))

def v_green():
    a, b = (-60, 905), (760, 725)
    return (bg(GRN) + grid("#fff", 128, 7, .4) + road(a, b, 66) + pencil((b[0] + 6, b[1] - 4), -50, 15.5)
            + runner((480, yon(a, b, 480) - 33), 11.6, 11, 4.6))

def v_star():
    a, b = (-60, 935), (1090, 755)
    big = f'<g transform="translate(790 320) scale(29)">' + k.star(0, 0, 10, .32, 1.1) + '</g>'
    return (bg("#fff") + grid() + big + road(a, b, 66)
            + runner((480, yon(a, b, 480) - 33), 11.8, 10, 4.6, dashes=True))

def v_red():
    a, b = (-60, 935), (1090, 705)
    return (bg(RED) + grid("#fff", 128, 7, .22) + road(a, b, 70)
            + f'<path d="M670,{yon(a, b, 670):.0f} L1090,705" stroke="{YEL}" stroke-width="70" stroke-linecap="round"/>'
            + runner((650, yon(a, b, 650) - 35), 12.5, 10, 4.6, dashes=True, scarf=True).replace(f'stroke="{RED}"', f'stroke="{YEL}"'))

def v_ink():
    """黄緑ベタ。yellow と同じ構図で、色だけゲームのインクの色に"""
    a, b = (-60, 935), (1090, 705)
    return (bg(GRN) + grid("#fff", 128, 7, .4) + road(a, b, 70)
            + runner((650, yon(a, b, 650) - 35), 12.5, 10, 4.6, dashes=True))

def v_ink_paper():
    """方眼のまま、描きたての線の黄緑を太い蛍光ペンの帯にして主役に"""
    a, b = (-60, 935), (1090, 705)
    band = f'<path d="M-80,{yon(a, b, -80):.0f} L1100,{yon(a, b, 1100):.0f}" stroke="{GRN}" stroke-width="300" stroke-opacity=".85"/>'
    return (bg("#fff") + grid() + band + road(a, b, 70)
            + runner((650, yon(a, b, 650) - 35), 12.5, 10, 4.6, dashes=True))

VARIANTS = dict(yellow=v_yellow, dark=v_dark, burst=v_burst, face=v_face, face_yellow=v_face_yellow, pencil=v_pencil, green=v_green, star=v_star, red=v_red, ink=v_ink, ink_paper=v_ink_paper)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for name in (sys.argv[2:] or VARIANTS):
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">{VARIANTS[name]()}</svg>'
        tmp = os.path.join(out, f"_{name}.svg"); open(tmp, "w").write(svg)
        dst = os.path.join(out, f"icon_{name}.png")
        subprocess.run(["rsvg-convert", tmp, "-o", dst], check=True); os.remove(tmp)
        Image.open(dst).convert("RGB").save(dst, optimize=True)
        print(dst)
