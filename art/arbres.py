"""Repères de plantation (art/pgm-arbres.png) : plant prévu, cadre vert, cadre rouge. 32 px, dessinés en 256 puis réduits."""
from PIL import Image, ImageDraw
import math, os
S = 8
def case(): im = Image.new('RGBA', (32 * S, 32 * S)); return im, ImageDraw.Draw(im)
def e(*l): return [v * S for v in l]
def cadre(c):
    im, d = case(); d.rounded_rectangle(e(1, 1, 31, 31), 4 * S, fill=c + (46,), outline=c + (235,), width=2 * S); return im
def feuille(d, x, y, l, h, a, c):
    p = []
    for i in range(41):
        t = i / 40 * 2 * math.pi; u, v = math.cos(t) * l, math.sin(t) * h * (1 - abs(math.cos(t)) * .55)
        p.append(((x + u * math.cos(a) - v * math.sin(a)) * S, (y + u * math.sin(a) + v * math.cos(a)) * S))
    d.polygon(p, fill=c)
im, d = case()
for i in range(12):   # cercle en pointillés : c'est prévu, pas planté
    d.arc(e(3, 3, 29, 29), i * 30, i * 30 + 17, fill=(170, 226, 120, 230), width=int(1.8 * S))
d.ellipse(e(9.5, 22, 22.5, 27), fill=(74, 50, 32, 255)); d.ellipse(e(11, 22.3, 21, 25), fill=(112, 78, 48, 255))
d.line(e(16, 24, 16, 13), fill=(58, 96, 40, 255), width=int(2.4 * S))
for o, c in ((0.8, (40, 76, 34, 255)), (0, (104, 178, 72, 255))):
    feuille(d, 11.6, 14.6 + o, 5.2, 3.3, .55, c); feuille(d, 20.4, 13.2 + o, 5.2, 3.3, -.55, c); feuille(d, 16, 9.4 + o, 4.4, 3, -math.pi / 2, c)
for a, b in (((8, 12.6), (15, 16.8)), ((17, 15.3), (24, 11))): d.line(e(*a, *b), fill=(168, 222, 118, 255), width=int(.8 * S))
r = Image.new('RGBA', (96, 32))
for i, t in enumerate((im, cadre((140, 210, 90)), cadre((220, 84, 70)))): r.paste(t.resize((32, 32), Image.LANCZOS), (i * 32, 0))
r.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'pgm-arbres.png'))
