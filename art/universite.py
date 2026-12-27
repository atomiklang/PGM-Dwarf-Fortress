"""Dessin de l'université PGM : graphics/images/pgm_universite.png et les lignes de graphics/graphics_pgm_universite.txt.
Dessin original, entièrement défini ici. Usage : python3 art/universite.py [apercu.png]
Planche : quatre étapes de chantier côte à côte (5 x 6 cases de 32 px, la rangée du haut dépasse du bâtiment), puis l'icône."""
import os, random, sys
from PIL import Image, ImageDraw

ICI = os.path.dirname(os.path.abspath(__file__))
C = 32
L, H = 5 * C, 6 * C
CONTOUR = (30, 28, 38, 255)
PLACES = [(1, 2), (3, 2), (0, 4), (2, 4), (4, 4)]   # cases des élèves, comme dans universite-logique.lua
BOIS = [(66, 42, 32), (104, 66, 44), (142, 94, 58), (178, 126, 78)]
LIVRES = [(150, 52, 48), (62, 98, 146), (74, 122, 78), (188, 148, 66), (116, 74, 132), (196, 188, 168)]


def rect(d, x, y, w, h, c): d.rectangle([x, y, x + w - 1, y + h - 1], fill=tuple(c) + ((255,) if len(c) == 3 else ()))


def bloc(d, x, y, w, h, clair, moyen, sombre):
    """Volume simple : contour, dessus éclairé, bas ombré."""
    rect(d, x, y, w, h, CONTOUR)
    rect(d, x + 1, y + 1, w - 2, h - 2, moyen)
    rect(d, x + 1, y + 1, w - 2, 1, clair)
    rect(d, x + 1, y + h - 2, w - 2, 1, sombre)


def sol(im, tapis):
    d, r = ImageDraw.Draw(im), random.Random(17)
    rect(d, 0, C, L, L, (168, 168, 172))
    rect(d, 1, C + 1, L - 2, L - 2, (92, 92, 102))
    for j, y in enumerate(range(C + 3, C + L - 3, 8)):   # dalles de 16 x 8 décalées
        for x in range(3 - (j % 2) * 8, L - 3, 16):
            x1, x2 = max(3, x), min(L - 3, x + 16)
            y2 = min(C + L - 3, y + 8)
            if x2 <= x1: continue
            v = r.choice([-4, -2, 0, 0, 2, 4])
            g = (106 + v, 110 + v, 120 + v)
            rect(d, x1, y, x2 - x1, y2 - y, (84, 87, 97))
            rect(d, x1, y, x2 - x1 - 1, y2 - y - 1, g)
            rect(d, x1, y, x2 - x1 - 1, 1, tuple(k + 9 for k in g))
            if r.random() < .3: rect(d, r.randint(x1, x2 - 2), y + 3, 1, 1, (134, 136, 142))
    if not tapis: return   # tapis de l'allée centrale
    rect(d, 2 * C + 6, 2 * C + 6, 20, 58, (74, 30, 36)); rect(d, 2 * C + 7, 2 * C + 7, 18, 56, (128, 48, 50))
    rect(d, 2 * C + 9, 2 * C + 9, 14, 52, (186, 146, 74)); rect(d, 2 * C + 10, 2 * C + 10, 12, 50, (112, 40, 46))


def tableau(im):
    d = ImageDraw.Draw(im)
    x, y, w, h = C + 6, 10, 3 * C - 12, 34
    rect(d, x + 2, y + h, w - 4, 3, (58, 58, 68))
    for px in (x + 6, x + w - 9): bloc(d, px, y + h - 3, 4, 9, BOIS[2], BOIS[1], BOIS[0])
    bloc(d, x, y, w, h, BOIS[3], BOIS[2], BOIS[1])
    rect(d, x + 3, y + 3, w - 6, h - 7, CONTOUR); rect(d, x + 4, y + 4, w - 8, h - 9, (40, 66, 60))
    craie = (206, 214, 204)
    for i, lg in enumerate((22, 16, 20, 12)): 
        for k in range(0, lg, 4): rect(d, x + 8 + k, y + 8 + i * 5, 3 if (k + i) % 3 else 2, 1, craie)
    d.ellipse([x + 38, y + 7, x + 52, y + 21], outline=craie)          # figure de géométrie
    d.line([x + 45, y + 7, x + 39, y + 18], fill=craie); d.line([x + 45, y + 7, x + 51, y + 18], fill=craie); d.line([x + 39, y + 18, x + 51, y + 18], fill=craie)
    rect(d, x + 58, y + 20, 3, 1, craie); rect(d, x + 63, y + 16, 3, 5, craie); rect(d, x + 68, y + 11, 3, 10, craie)
    rect(d, x + 5, y + h - 4, w - 10, 1, BOIS[0]); rect(d, x + 60, y + h - 5, 5, 2, (228, 228, 220))


def etagere(im, x):
    d, r = ImageDraw.Draw(im), random.Random(x + 5)
    y, w, h = 8, 30, 50
    rect(d, x + 1, y + h, w, 3, (58, 58, 68))
    bloc(d, x, y, w, h, BOIS[3], BOIS[2], BOIS[0])
    for k in range(3):
        yy = y + 4 + k * 15
        rect(d, x + 3, yy, w - 6, 13, (44, 30, 28))
        px = x + 4
        while px < x + w - 6:
            lg, ht = r.choice([2, 3, 3, 4]), r.choice([8, 9, 10, 11])
            lg = min(lg, x + w - 4 - px); c = r.choice(LIVRES)
            rect(d, px, yy + 12 - ht, lg, ht, tuple(int(v * .7) for v in c)); rect(d, px, yy + 12 - ht, max(1, lg - 1), ht, c)
            rect(d, px, yy + 14 - ht, max(1, lg - 1), 1, tuple(min(255, v + 45) for v in c))
            px += lg + (r.random() < .25)
        rect(d, x + 2, yy + 12, w - 4, 2, BOIS[3])


def pupitre(im, cx, cy, n):
    """Pupitre devant l'élève, dans sa case. Quand il étudie, universite-gestes.lua redessine le même par-dessus lui : garder les mêmes cotes."""
    d = ImageDraw.Draw(im)
    x, y = cx * C, (cy + 1) * C
    rect(d, x + 10, y + 11, 2, 4, BOIS[0]); rect(d, x + 20, y + 11, 2, 4, BOIS[0]); bloc(d, x + 9, y + 6, 14, 6, BOIS[3], BOIS[2], BOIS[1])   # tabouret
    rect(d, x + 2, y + 30, 28, 2, (58, 58, 68))
    for px in (x + 3, x + 26): rect(d, px, y + 26, 3, 6, BOIS[0])
    bloc(d, x, y + 14, 32, 13, BOIS[3], BOIS[2], BOIS[1])
    rect(d, x + 1, y + 21, 30, 5, BOIS[1]); rect(d, x + 1, y + 20, 30, 1, BOIS[0])
    papier, encre = (222, 212, 182), (120, 104, 84)
    if n % 3 == 0:       # livre ouvert
        rect(d, x + 8, y + 13, 17, 7, CONTOUR); rect(d, x + 9, y + 13, 7, 6, papier); rect(d, x + 17, y + 13, 7, 6, papier)
        for k in (14, 16): rect(d, x + 10, y + k, 5, 1, encre); rect(d, x + 18, y + k, 5, 1, encre)
    elif n % 3 == 1:     # feuille et encrier
        rect(d, x + 7, y + 13, 14, 7, CONTOUR); rect(d, x + 8, y + 13, 12, 6, papier)
        for k in (14, 16): rect(d, x + 9, y + k, 9, 1, encre)
        rect(d, x + 24, y + 15, 5, 4, CONTOUR); rect(d, x + 25, y + 15, 3, 1, (70, 90, 150))
    else:                # pile de livres et feuille
        for k, c in enumerate(LIVRES[1:4]): rect(d, x + 3, y + 17 - k * 3, 10, 3, tuple(int(v * .7) for v in c)); rect(d, x + 3, y + 17 - k * 3, 10, 2, c)
        rect(d, x + 16, y + 14, 10, 5, papier); rect(d, x + 17, y + 15, 7, 1, encre); rect(d, x + 17, y + 17, 5, 1, encre)


def pile(d, x, y, n, r):
    for k in range(n):
        px, py = x + (k % 4) * 10 - (k // 4) * -5, y - (k // 4) * 7
        bloc(d, px, py, 11, 9, (142, 146, 154), (112, 116, 126), (82, 85, 95))


def piquets(d):
    for x in (2, L // 2, L - 4):
        for y in (C, C + L // 2, C + L - 8): rect(d, x, y, 2, 7, (190, 110, 74)); rect(d, x, y, 2, 1, (226, 158, 112))


def planches(d, x, y):
    for k in range(4): bloc(d, x + (k % 2) * 3, y + k * 4, 28, 5, BOIS[3], BOIS[2], BOIS[1])


def etape(n):
    im = Image.new('RGBA', (L, H), (0, 0, 0, 0)); r = random.Random(3)
    if n >= 1: sol(im, n == 3)
    if n == 1:           # sol à moitié posé, en escalier
        for j in range(0, L, 8):
            bord = L - 20 - (j // 8) * 7 + (j // 8 % 2) * 4
            if bord > 0: im.paste((0, 0, 0, 0), (0, C + j, max(0, bord), C + j + 8))
    d = ImageDraw.Draw(im)
    if n == 0: pile(d, 12, 74, 10, r); pile(d, 96, 170, 7, r); planches(d, 20, 146); planches(d, 108, 60)
    if n == 1: pile(d, 14, 78, 8, r); planches(d, 24, 112)
    if n >= 2:
        etagere(im, 1)
        if n == 3: tableau(im); etagere(im, L - 31)
        for k, (x, y) in enumerate(PLACES):
            if n == 3 or k in (0, 2, 3): pupitre(im, x, y, k)
        if n == 2: planches(d, 104, 50); pile(d, 112, 158, 5, r)
    if n < 3: piquets(d)
    return im


def icone():
    im = Image.new('RGBA', (C, C), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for k, c in enumerate((LIVRES[0], LIVRES[1])):
        rect(d, 5 + k * 2, 21 - k * 5 + 1, 22 - k * 3, 6, CONTOUR); rect(d, 6 + k * 2, 22 - k * 5 + 1, 20 - k * 3, 4, c); rect(d, 20, 23 - k * 5 + 1, 5 - k, 2, (226, 218, 192))
    d.polygon([(16, 3), (30, 9), (16, 15), (2, 9)], fill=(52, 50, 64, 255), outline=CONTOUR)   # toque
    d.line([(16, 4), (28, 9)], fill=(96, 94, 112)); d.line([(26, 10), (26, 16)], fill=(214, 172, 76)); rect(d, 25, 16, 3, 3, (236, 200, 104))
    return im


def main():
    planche = Image.new('RGBA', (4 * L + C, H), (0, 0, 0, 0))
    for n in range(4): planche.paste(etape(n), (n * L, 0))
    planche.paste(icone(), (4 * L, 0))
    planche.save(os.path.join(ICI, '../graphics/images/pgm_universite.png'))
    l = ['graphics_pgm_universite', '', '[OBJECT:GRAPHICS]', '', "Produit par art/universite.py : ne pas modifier à la main.".replace('à', 'a'), '']
    for n in range(4):
        for y in range(6): l += [f'[TILE_GRAPHICS:PGM_UNIVERSITE:{n * 5 + x}:{y}:WORKSHOP_CUSTOM:PGM_UNIVERSITY:{n}:{x}:{y}]' for x in range(5)]
        l.append('')
    l += ['[CUSTOM_WORKSHOP_GRAPHICS:PGM_UNIVERSITY]', '\t[LIST_ICON:PGM_UNIVERSITE:20:0]']
    open(os.path.join(ICI, '../graphics/graphics_pgm_universite.txt'), 'w').write('\n'.join(l) + '\n')
    if len(sys.argv) > 1:
        f = Image.new('RGBA', planche.size, (60, 70, 50, 255)); f.alpha_composite(planche)
        f.resize((f.width * 2, f.height * 2), 0).save(sys.argv[1])


if __name__ == '__main__': main()
