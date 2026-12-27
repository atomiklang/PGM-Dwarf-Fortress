"""Aperçu (hors du jeu) des gestes d'étude : pupitre devant l'élève, page tournée, écriture, réflexion. Rien d'installé.
Usage : python3 art/universite_etude_apercu.py sortie.gif"""
import os, sys
from PIL import Image, ImageDraw, ImageStat
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import universite as U
C, R = 32, os.path.join(U.ICI, '../../../Dossiers/images/universite-jour-nuit.png')
VUE = Image.open(R).convert('RGB'); COIN = (536, 229)   # coin du sol de l'université dans la vraie image, 48 px par case
PAPIER, OMBRE_P, ENCRE = (232, 222, 192), (198, 186, 152), (104, 90, 74)
N = 32

def nain(x0, y0, x1, y1):
    c = VUE.crop((x0, y0, x1, y1)); w, h = c.size; px = c.load(); vus, pile = set(), [(i, j) for i in range(w) for j in (0, h - 1)] + [(i, j) for j in range(h) for i in (0, w - 1)]
    def sol(p): return max(p) - min(p) < 52 and 58 < p[0] < 142 and p[0] >= p[2] - 4
    while pile:
        i, j = pile.pop()
        if (i, j) in vus or not (0 <= i < w and 0 <= j < h) or not sol(px[i, j]): continue
        vus.add((i, j)); pile += [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)]
    m = Image.new('L', (w, h), 255)
    for p in vus: m.putpixel(p, 0)
    c = c.convert('RGBA'); c.putalpha(m); return c

def pupitre(d, x, y, sorte, t):
    """x, y : coin de la case de l'élève. Le meuble cache les jambes, les affaires sont posées dessus. t : 0 à 1, boucle."""
    r = U.rect
    r(d, x + 2, y + 33, 28, 3, (58, 58, 68))
    for px in (x + 3, x + 26): r(d, px, y + 27, 3, 8, U.BOIS[0])
    U.bloc(d, x, y + 17, 32, 13, U.BOIS[3], U.BOIS[2], U.BOIS[1])
    r(d, x + 1, y + 24, 30, 5, U.BOIS[1]); r(d, x + 1, y + 23, 30, 1, U.BOIS[0])
    if sorte == 'lire':
        r(d, x + 8, y + 16, 17, 7, U.CONTOUR); r(d, x + 9, y + 16, 7, 6, PAPIER); r(d, x + 17, y + 16, 7, 6, PAPIER); r(d, x + 16, y + 16, 1, 6, OMBRE_P)
        for k in (17, 19): r(d, x + 10, y + k, 5, 1, ENCRE); r(d, x + 18, y + k, 5, 1, ENCRE)
        k = int(t * N)
        if k < 6:   # la page passe de droite à gauche
            bout, haut = [(23, 14), (21, 11), (18, 9), (14, 9), (11, 11), (9, 14)][k]
            d.polygon([(x + 16, y + 21), (x + 16, y + 16), (x + bout, y + haut), (x + bout, y + haut + 5)], fill=PAPIER + (255,), outline=OMBRE_P + (255,))
    elif sorte == 'ecrire':
        r(d, x + 7, y + 16, 14, 7, U.CONTOUR); r(d, x + 8, y + 16, 12, 6, PAPIER)
        k = int(t * N); ligne, pas = k // 10, k % 10
        for l in range(3):
            n = 10 if l < ligne else pas if l == ligne else 0
            if n: r(d, x + 9, y + 17 + l * 2, n, 1, ENCRE)
        U.rect(d, x + 24, y + 18, 5, 4, U.CONTOUR); U.rect(d, x + 25, y + 18, 3, 1, (70, 90, 150))
        qx, qy = (x + 9 + pas, y + 17 + ligne * 2) if ligne < 3 else (x + 26, y + 18)   # la plume retourne à l'encrier
        qy -= pas % 2
        d.line([qx, qy, qx + 4, qy - 7], fill=(250, 250, 242, 255), width=2); d.point((qx, qy), fill=ENCRE + (255,))
    else:
        for i, c in enumerate(U.LIVRES[1:4]): r(d, x + 3, y + 20 - i * 3, 10, 3, tuple(int(v * .7) for v in c)); r(d, x + 3, y + 20 - i * 3, 10, 2, c)
        r(d, x + 16, y + 17, 10, 5, PAPIER); r(d, x + 17, y + 18, 7, 1, ENCRE); r(d, x + 17, y + 20, 5, 1, ENCRE)

def bulle(d, x, y, t):   # il réfléchit : trois points qui viennent l'un après l'autre
    k = int(t * N)
    if k < 4 or k > 26: return
    d.rounded_rectangle([x + 19, y - 9, x + 33, y - 2], 3, fill=(236, 230, 212, 255), outline=U.CONTOUR); d.point((x + 20, y), fill=(236, 230, 212, 255)); d.point((x + 18, y + 2), fill=(236, 230, 212, 255))
    for i in range(min(3, (k - 2) // 5)): U.rect(d, x + 22 + i * 4, y - 6, 2, 2, ENCRE)

def fond():
    im = Image.new('RGBA', (U.L, U.H), (0, 0, 0, 0)); U.sol(im, True); U.tableau(im); U.etagere(im, 1); U.etagere(im, U.L - 31); return im

def main():
    ici = [nain(685, 372, 733, 422), nain(545, 468, 580, 516), nain(638, 468, 674, 516)]
    gestes = ['ecrire', 'lire', 'penser', 'lire', 'ecrire']; decale = [0, .35, .1, .72, .5]; qui = [0, 2, 1, 0, 2]
    # la lumière de la vraie image, retrouvée sur le sol nu
    vrai = ImageStat.Stat(VUE.crop((600, 312, 690, 334))).mean; faux = ImageStat.Stat(fond().crop((44, 56, 104, 70)).convert('RGB')).mean
    teinte = [v / f for v, f in zip(vrai, faux)]
    marge = 34; bx, by = 240, 288
    herbe = VUE.crop((COIN[0] - 250, 440, COIN[0] - 250 + 66, 440 + 60))
    scene = Image.new('RGB', (bx + 2 * marge, by + 2 * marge))
    for i in range(0, scene.width, 66):
        for j in range(0, scene.height, 60):
            h = herbe if (i // 66) % 2 == 0 else herbe.transpose(0)
            scene.paste(h if (j // 60) % 2 == 0 else h.transpose(1), (i, j))
    images = []
    for f in range(N):
        s = scene.copy()
        def poser(l):
            g = l.resize((bx, int(l.height * 1.5)), Image.BICUBIC); c = [b.point(lambda v, k=k: min(255, int(v * k))) for b, k in zip(g.split()[:3], teinte)]
            g = Image.merge('RGBA', c + [g.getchannel('A')]); s.paste(g, (marge, marge), g)
        poser(fond())
        for k, (cx, cy) in enumerate(U.PLACES):
            x, y = cx * C, (cy + 1) * C - 6; t = (f / N + decale[k]) % 1
            n = ici[qui[k]]; s.paste(n, (marge + int(x * 1.5) + (2 if qui[k] == 0 else 6), marge + int(y * 1.5) - 8), n)
            l = Image.new('RGBA', (U.L, U.H + 8), (0, 0, 0, 0)); d = ImageDraw.Draw(l); pupitre(d, x, y, gestes[k], t)
            if gestes[k] == 'penser': bulle(d, x, y - 1, t)
            poser(l)
        images.append(s.resize((s.width * 3, s.height * 3), Image.NEAREST).quantize(160, dither=0))
    images[0].save(sys.argv[1], save_all=True, append_images=images[1:], duration=130, loop=0, optimize=False)

main()
