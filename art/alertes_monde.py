"""Ajoute à art/pgm-alertes.png le bouton « Monde » (globe), cases 10 (normal) et 11 (survol) de 32 x 36 px. Usage : python3 art/alertes_monde.py [apercu.png]"""
import os, sys
from PIL import Image, ImageDraw
ICI = os.path.dirname(os.path.abspath(__file__)); F = os.path.join(ICI, "pgm-alertes.png")
TERRES = ["............", "...111......", "..11111..1..", ".111111.111.", ".11111..1111", "..111...1111", "...11....111", "...111...11.", "...1111..11.", "...111...1..", "....11......", "............"]


def globe(survol):
    im = Image.new("RGBA", (32, 36), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    bord, fond = ((132, 170, 232), (44, 56, 88)) if survol else ((72, 100, 160), (24, 30, 48))
    d.rectangle([1, 1, 30, 34], fill=bord + (255,)); d.rectangle([4, 4, 27, 31], fill=fond + (255,))
    for x, y in ((1, 1), (30, 1), (1, 34), (30, 34)): im.putpixel((x, y), (0, 0, 0, 0))
    mer, clair, ombre = ((92, 156, 220), (170, 214, 250), (50, 92, 150)) if survol else ((66, 122, 184), (132, 184, 228), (36, 70, 120))
    terre, terre2 = ((140, 196, 96), (92, 142, 66)) if survol else ((108, 160, 76), (70, 112, 52))
    cx, cy, r = 15.5, 17.5, 9.6
    for y in range(36):
        for x in range(32):
            dx, dy = x - cx, y - cy; q = (dx * dx + dy * dy) ** 0.5
            if q > r + 1: continue
            if q > r: im.putpixel((x, y), (14, 16, 26, 255)); continue
            i, j = int((dx + r) / (2 * r) * 12), int((dy + r) / (2 * r) * 12)
            t = TERRES[min(11, max(0, j))][min(11, max(0, i))] == "1"
            sombre = dx + dy > r * 0.75; haut = dx + dy < -r * 0.95
            c = (terre2 if sombre else terre) if t else (ombre if sombre else clair if haut else mer)
            im.putpixel((x, y), c + (255,))
    return im


p = Image.open(F).convert("RGBA")
for k, s in ((10, False), (11, True)): p.paste(globe(s), ((k % 4) * 32, (k // 4) * 36))
p.save(F)
if len(sys.argv) > 1: f = Image.new("RGBA", p.size, (52, 74, 44, 255)); f.paste(p, (0, 0), p); f.resize((p.width * 5, p.height * 5), Image.NEAREST).save(sys.argv[1])
