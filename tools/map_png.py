#!/usr/bin/env python3
"""Draw maps in any image editor.  1 pixel = 1 tile (16 x 16 game pixels).  The image is 400 x 133 pixels.

  python3 tools/map_png.py blank  mymap.png                       # a ready-to-paint template (land strip + sea)
  python3 tools/map_png.py to-png data/maps/dnieper.json out.png  # export a tile map (needs a "grid", see MAP_GUIDE.md)
  python3 tools/map_png.py from-png mymap.png data/maps/mymap.json --base data/maps/steppe.json --name "My Map"

--base copies everything that is not terrain (army buildings, capture zones, biome colours) from an existing map.
Colours (use EXACTLY these, no anti-aliasing / smoothing in your paint program):
  grass 334C1F   dirt 6E5733   forest 0D3312   rocks 73736B   shallows 42858A
  river 245991   deep water 0A214F   road 948566   bridge 9E6B33
"""
import json, sys, argparse
from PIL import Image

COLS, ROWS, Y_MIN, CELL = 400, 133, -560, 16
T_CHARS = ".,T^~=#"
# (rgb, terrain code or None, overlay char)
PAL = [((51, 76, 31), 0, "."), ((110, 87, 51), 1, "."), ((13, 51, 18), 2, "."), ((115, 115, 107), 3, "."),
       ((66, 133, 138), 4, "."), ((36, 89, 145), 5, "."), ((10, 33, 79), 6, "."),
       ((148, 133, 102), None, "r"), ((158, 107, 51), None, "b")]


def nearest(px):
    best, bd = 0, 1e18
    for k, (c, _, _) in enumerate(PAL):
        d = sum((a - b) ** 2 for a, b in zip(c, px[:3]))
        if d < bd:
            best, bd = k, d
    return PAL[best]


def blank(out):
    im = Image.new("RGB", (COLS, ROWS))
    for r in range(ROWS):
        y = Y_MIN + (r + 0.5) * CELL
        dy = abs(y - 504.0)
        col = PAL[0][0] if dy <= 744 else (PAL[4][0] if dy <= 790 else PAL[6][0])
        for x in range(COLS):
            im.putpixel((x, r), col)
    im.save(out)
    print("wrote", out, "- paint it with the palette colours, then run from-png")


def from_png(png, out, base, name):
    im = Image.open(png).convert("RGB")
    if im.size != (COLS, ROWS):
        sys.exit("image must be %d x %d pixels, got %d x %d" % (COLS, ROWS, *im.size))
    terr, over = [], []
    for r in range(ROWS):
        t, o = [], []
        for x in range(COLS):
            c, code, ov = nearest(im.getpixel((x, r)))
            if code is None:
                t.append("." if ov == "r" else "=")
            else:
                t.append(T_CHARS[code])
            o.append(ov)
        terr.append("".join(t)); over.append("".join(o))
    m = json.load(open(base)) if base else {"name": name or "New map", "desc": "", "country": [], "sectors": []}
    m["grid"] = {"cols": COLS, "rows": ROWS, "cell": CELL, "y_min": Y_MIN, "terrain": terr, "overlay": over}
    m["waterways"], m["bridges"], m["roads"], m["procedural"] = [], [], [], False
    if name:
        m["name"] = name
    json.dump(m, open(out, "w"))
    print("wrote", out)


def to_png(src, out):
    m = json.load(open(src))
    g = m.get("grid")
    if not g:
        sys.exit("this map has no tile grid yet: open it in the in-game MAP EDITOR and save, or use EXPORT PNG there")
    im = Image.new("RGB", (COLS, ROWS))
    for r in range(ROWS):
        for x in range(COLS):
            t = T_CHARS.find(g["terrain"][r][x]); o = g["overlay"][r][x] if r < len(g["overlay"]) else "."
            col = PAL[max(t, 0)][0]
            if o == "r": col = PAL[7][0]
            elif o == "b": col = PAL[8][0]
            im.putpixel((x, r), col)
    im.save(out)
    print("wrote", out)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["blank", "to-png", "from-png"])
    ap.add_argument("a"); ap.add_argument("b", nargs="?")
    ap.add_argument("--base"); ap.add_argument("--name")
    a = ap.parse_args()
    if a.cmd == "blank": blank(a.a)
    elif a.cmd == "to-png": to_png(a.a, a.b)
    else: from_png(a.a, a.b, a.base, a.name)
