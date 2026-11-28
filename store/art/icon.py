"""なぞってラン アプリアイコン (1024x1024, 角丸なし, 透明なし).
Same shapes as keyart.py (which follow GameRenderer.swift), reduced to the few elements an icon can carry.

  python3 store/art/icon.py <outdir>
"""
import math, os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keyart as k
from PIL import Image

S = 1024
K = 11.3; TH = 18; AX, AY = 0.46 * S, 0.77 * S
FS = 10.0            # where the front foot lands, along the road
TIP = FS + 16.5      # the pencil point, right in front of it
RW = 5.2             # the line, a little bolder than in play so it survives at 60px

def wob(s):
    return 0.8 * math.sin(s / 15 + .6) + 0.3 * math.sin(s / 4.6 + 1.3)

def build(outdir):
    g = []
    ss = [x * .5 for x in range(-260, int(TIP * 2) + 1)]
    fresh = [(s, wob(s)) for s in ss if s >= FS + 1.5]
    g.append(f'<path d="{k.smooth(fresh)}" stroke="{k.GRN}" stroke-opacity=".32" stroke-width="19" fill="none"/>')
    g.append(f'<path d="{k.smooth(fresh)}" stroke="{k.GRN}" stroke-opacity=".85" stroke-width="12" fill="none"/>')
    g.append(f'<path d="{k.smooth([(s, wob(s)) for s in ss])}" stroke="{k.INK}" stroke-width="{RW}" fill="none"/>')
    # one hazard
    g.append(k.star(31.5, 17.6, 7.5, .2, 1.3))
    # the pencil
    g.append(k.pencil(TIP + .4, wob(TIP) - .3, -31))
    # the runner (same sprint pose as the key art)
    hip = (0.0, -21.0); neck = (5.6, -36.6); sh = (4.3, -32.6); r_ = TH - 2
    fx, fy = k.rot((16.4, -6.4), r_)
    tx = FS - fx; ty = wob(FS) - RW / 2 - 1.8 - fy
    g.append(f'<g transform="translate({tx:.2f} {ty:.2f}) rotate({r_})" fill="none">'
             f'<path d="M2.6,-37.6 C-4.5,-45.2 -9.6,-36.2 -15.6,-40.4 S-22.4,-44.4 -26.4,-40.8" stroke="{k.RED}" stroke-width="4.6"/>'
             f'<g stroke="{k.INK}" stroke-width="4.3">' + k.poly([sh, (-6.2, -30.4), (-11.6, -22.6)]) + k.poly([hip, (-8.4, -12.6), (-19.4, -9.2)]) + k.poly([hip, neck])
             + k.poly([hip, (11.6, -18.6), (16.4, -6.4)]) + k.poly([sh, (11.4, -27.6), (16.8, -35.2)]) + '</g>'
             f'<circle cx="8.7" cy="-46" r="8" fill="#fff" stroke="{k.INK}" stroke-width="4.3"/></g>')
    grid = "".join(f'<line x1="{v}" y1="0" x2="{v}" y2="{S}"/><line x1="0" y1="{v}" x2="{S}" y2="{v}"/>' for v in range(64, S, 128))
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}"><rect width="{S}" height="{S}" fill="#fff"/>'
           f'<g stroke="{k.GRID}" stroke-width="7">{grid}</g>'
           f'<g transform="translate({AX} {AY}) rotate({-TH}) scale({K})" stroke-linecap="round" stroke-linejoin="round">' + "".join(g) + '</g></svg>')
    tmp = os.path.join(outdir, "_icon.svg"); open(tmp, "w").write(svg)
    dst = os.path.join(outdir, "icon.png")
    subprocess.run(["rsvg-convert", tmp, "-o", dst], check=True); os.remove(tmp)
    Image.open(dst).convert("RGB").save(dst, optimize=True)      # no alpha channel
    return dst

if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    print(build(sys.argv[1]))
