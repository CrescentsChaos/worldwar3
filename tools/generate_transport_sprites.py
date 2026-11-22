#!/usr/bin/env python3
"""Placeholder art for the v9 transports (top-down, facing right). Replace freely with your own PNGs.
   python3 tools/generate_transport_sprites.py   ->  assets/sprites/<slot>.png"""
import os
from PIL import Image, ImageDraw
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
os.makedirs(OUT, exist_ok=True)
S = 4  # supersample

def canvas(w, h):
    return Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))

def fin(im, name):
    w, h = im.size
    im.resize((w // S, h // S), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))

def P(d, pts, fill, line=(20, 24, 22, 255)):
    d.polygon([(x * S, y * S) for x, y in pts], fill=fill, outline=line)

def R(d, x0, y0, x1, y1, fill):
    d.rectangle([x0 * S, y0 * S, x1 * S, y1 * S], fill=fill, outline=(20, 24, 22, 255))

def landing_craft():
    im = canvas(128, 56); d = ImageDraw.Draw(im)
    P(d, [(4, 6), (104, 6), (124, 28), (104, 50), (4, 50)], (118, 128, 112, 255))
    R(d, 10, 12, 96, 44, (92, 100, 88, 255))
    for i in range(6): R(d, 14 + i * 13, 16, 24 + i * 13, 40, (140, 148, 130, 255))
    R(d, 4, 18, 16, 38, (70, 76, 70, 255)); fin(im, "landing_craft")

def transport_ship():
    im = canvas(256, 72); d = ImageDraw.Draw(im)
    P(d, [(4, 10), (200, 8), (250, 36), (200, 64), (4, 62)], (110, 120, 116, 255))
    R(d, 24, 18, 150, 54, (86, 94, 92, 255))
    for i in range(5): R(d, 30 + i * 24, 22, 46 + i * 24, 50, (128, 136, 124, 255))
    R(d, 160, 22, 190, 50, (150, 158, 156, 255)); R(d, 6, 22, 22, 50, (70, 76, 74, 255)); fin(im, "transport_ship")

def supply_ship():
    im = canvas(240, 68); d = ImageDraw.Draw(im)
    P(d, [(4, 10), (190, 8), (236, 34), (190, 60), (4, 58)], (96, 108, 116, 255))
    for i in range(6): R(d, 24 + i * 22, 18, 40 + i * 22, 50, (176, 150, 70, 255))
    R(d, 160, 20, 184, 48, (150, 160, 166, 255)); fin(im, "supply_ship")

def cargo_plane():
    im = canvas(190, 150); d = ImageDraw.Draw(im)
    P(d, [(30, 60), (60, 4), (84, 4), (74, 60)], (104, 112, 100, 255))        # wings
    P(d, [(30, 90), (60, 146), (84, 146), (74, 90)], (104, 112, 100, 255))
    P(d, [(6, 68), (150, 62), (186, 75), (150, 88), (6, 82)], (122, 130, 116, 255))  # fuselage
    P(d, [(6, 72), (24, 40), (34, 40), (30, 72)], (104, 112, 100, 255))        # tail planes
    P(d, [(6, 78), (24, 110), (34, 110), (30, 78)], (104, 112, 100, 255))
    for y in (22, 40, 110, 128): R(d, 56, y - 4, 70, y + 4, (60, 64, 60, 255))
    fin(im, "cargo_plane")

def heavy_heli():
    im = canvas(116, 70); d = ImageDraw.Draw(im)
    R(d, 6, 24, 100, 46, (112, 124, 100, 255))
    P(d, [(100, 28), (114, 35), (100, 42)], (140, 152, 136, 255))
    for cx in (28, 78):
        d.ellipse([(cx - 22) * S, (35 - 22) * S, (cx + 22) * S, (35 + 22) * S], outline=(30, 34, 30, 200), width=2 * S)
        d.line([(cx - 22) * S, 35 * S, (cx + 22) * S, 35 * S], fill=(30, 34, 30, 220), width=2 * S)
        d.line([cx * S, 13 * S, cx * S, 57 * S], fill=(30, 34, 30, 220), width=2 * S)
    fin(im, "heavy_heli")

def supply_crate():
    im = canvas(40, 40); d = ImageDraw.Draw(im)
    R(d, 4, 4, 36, 36, (150, 120, 66, 255))
    d.line([4 * S, 4 * S, 36 * S, 36 * S], fill=(90, 70, 36, 255), width=2 * S)
    d.line([36 * S, 4 * S, 4 * S, 36 * S], fill=(90, 70, 36, 255), width=2 * S)
    fin(im, "supply_crate")

for f in (landing_craft, transport_ship, supply_ship, cargo_plane, heavy_heli, supply_crate):
    f()
print("wrote 6 sprites to", os.path.abspath(OUT))
