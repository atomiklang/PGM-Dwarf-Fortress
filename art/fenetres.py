"""Fabrique les images communes des fenêtres PGM (style Earthen UI, tout est dessiné ici) et leur index Lua.
art/pgm-fenetres.png (cadres, boutons, barres), pgm-icones.png, pgm-icones-grandes.png, pgm-police-*.png, socle/planches.lua. Usage : python3 art/fenetres.py"""
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, ICI)
from PIL import Image, ImageDraw, ImageFont
from icones_biens import C as DESSINS, dessiner
NOIR, FOND, CARTE, CHOISI = (12, 10, 8), (28, 28, 28), (44, 37, 30), (78, 66, 48)
BOIS, CLAIR, SOMBRE, ORANGE = (100, 80, 60), (132, 107, 81), (68, 54, 39), (255, 150, 20)
def plus(c, n=16): return tuple(min(255, v + n) for v in c)
# style : (bord, fond, épaisseur)
STYLES = {
    'fenetre': (BOIS, FOND, 8), 'planche': (CLAIR, BOIS, 3), 'fiche': (SOMBRE, CARTE, 3), 'fiche_survol': (CLAIR, plus(CARTE, 12), 3), 'fiche_choisie': (ORANGE, CHOISI, 3), 'fiche_vive': (ORANGE, CARTE, 3),
    'onglet': (BOIS, SOMBRE, 3), 'onglet_survol': (CLAIR, plus(SOMBRE, 12), 3), 'comptoir': (BOIS, (36, 31, 26), 3), 'creux': (SOMBRE, (22, 19, 16), 3),
    'bouton': (CLAIR, BOIS, 3), 'bouton_survol': (ORANGE, plus(BOIS), 3), 'vert': ((128, 146, 76), (78, 87, 53), 3), 'vert_survol': ((190, 214, 104), (94, 106, 62), 3),
    'rouge': ((150, 84, 72), (103, 60, 53), 3), 'rouge_survol': ((224, 118, 96), (124, 72, 62), 3), 'eteint': ((62, 58, 54), (42, 40, 38), 3),
}
APLATS = {'carte': CARTE, 'choisi': CHOISI, 'survol': plus(CARTE, 12), 'noir': (0, 0, 0)}
BARRES = {'or': (255, 208, 84), 'vert': (142, 204, 84), 'jaune': (200, 176, 90), 'rouge': (214, 84, 68), 'bleu': (96, 156, 214)}
COULEURS = {'creme': (240, 228, 204), 'gris': (164, 148, 126), 'or': (255, 208, 84), 'vert': (142, 204, 84), 'rouge': (236, 104, 84), 'sombre': (112, 100, 84), 'orange': (255, 170, 60), 'bleu': (140, 190, 236)}
GRANDES = {'creme': (240, 228, 204), 'or': (255, 208, 84), 'vert': (236, 246, 200), 'gris': (130, 122, 112)}
TEINTES = [(170, 60, 52), (64, 128, 76), (70, 104, 170), (196, 146, 52), (120, 76, 150), (60, 140, 150), (184, 96, 44), (128, 132, 142)]
cases, index = [], {}
def neuf(bord, fond, e):
    im = Image.new('RGB', (24, 36), fond); d = ImageDraw.Draw(im); d.rectangle([0, 0, 23, 35], outline=NOIR)
    if e == 3: d.rectangle([1, 1, 22, 34], outline=bord)   # fiches et boutons : un seul trait fin
    else:
        for k in range(1, e - 1): d.rectangle([k, k, 23 - k, 35 - k], outline=CLAIR if k in (1, 2) else SOMBRE if k == e - 2 else bord)
        d.rectangle([e - 1, e - 1, 24 - e, 36 - e], outline=NOIR)
    return [im.crop((c * 8, r * 12, c * 8 + 8, r * 12 + 12)) for r in range(3) for c in range(3)]
def ajouter(nom, l): index[nom] = len(cases); cases.extend(l)
for n, (b, f, e) in STYLES.items(): ajouter('cadre:' + n, neuf(b, f, e))
for n, c in APLATS.items(): ajouter('aplat:' + n, [Image.new('RGB', (8, 12), c)])
for n in ('bouton', 'bouton_survol', 'vert', 'vert_survol', 'rouge', 'rouge_survol', 'eteint'):   # boutons d'une seule ligne : gauche, milieu, droite
    b, f, _ = STYLES[n]; im = Image.new('RGB', (24, 12), f); d = ImageDraw.Draw(im); d.rectangle([0, 0, 23, 11], outline=NOIR); d.rectangle([1, 1, 22, 10], outline=b)
    ajouter('mince:' + n, [im.crop((c * 8, 0, c * 8 + 8, 12)) for c in range(3)])
# Les mêmes boutons avec de l'air autour, selon le fond où ils sont posés. :1 = décalé d'une demi-case à gauche, pour que le texte tombe au milieu.
SOLS = {'fond': FOND, 'comptoir': STYLES['comptoir'][1], 'carte': CARTE, 'choisi': CHOISI, 'survol': plus(CARTE, 12)}
def pose(n, sol, decale, h):
    b, f, _ = STYLES[n]; g, dr = (0, 7) if decale else (4, 4); m = 3 if h == 36 else 0
    im = Image.new('RGB', (24, h), SOLS[sol]); ImageDraw.Draw(im).rounded_rectangle([g, m, 23 - dr, h - 1 - max(m, 1)], 2, fill=f, outline=b)
    return [im.crop((c * 8, r * 12, c * 8 + 8, r * 12 + 12)) for r in range(h // 12) for c in range(3)]
for n in ('bouton', 'bouton_survol', 'vert', 'vert_survol', 'rouge', 'rouge_survol', 'eteint'):
    for sol in SOLS:
        for k in (0, 1): ajouter('pose:%s:%s:%d' % (n, sol, k), pose(n, sol, k, 36)); ajouter('pose1:%s:%s:%d' % (n, sol, k), pose(n, sol, k, 12))
# Croix, moins et point d'interrogation du haut des fenêtres : un fond uni, sans contour. 4 x 2 cases.
def signe(nom, fond, trait):
    z = 8; im = Image.new('RGB', (32 * z, 24 * z), FOND); d = ImageDraw.Draw(im); d.rounded_rectangle([2 * z, 1 * z, 30 * z - 1, 23 * z - 1], 4 * z, fill=fond)
    def ligne(x1, y1, x2, y2):
        d.line([x1 * z, y1 * z, x2 * z, y2 * z], fill=trait, width=2 * z)
        for x, y in ((x1, y1), (x2, y2)): d.ellipse([(x - 1) * z, (y - 1) * z, (x + 1) * z, (y + 1) * z], fill=trait)
    if nom == 'croix': ligne(12, 8, 20, 16); ligne(20, 8, 12, 16)
    elif nom == 'moins': ligne(11, 12, 21, 12)
    else:
        d.arc([12 * z, 6 * z, 20 * z, 14 * z], 180, 90, fill=trait, width=2 * z); ligne(16, 13, 16, 14.5); d.ellipse([14.8 * z, 16.6 * z, 17.2 * z, 19 * z], fill=trait)
    im = im.resize((32, 24), Image.LANCZOS); return [im.crop((c * 8, r * 12, c * 8 + 8, r * 12 + 12)) for r in range(2) for c in range(4)]
for n in ('croix', 'moins', 'question'):
    ajouter('signe:' + n, signe(n, (72, 46, 40) if n == 'croix' else (50, 44, 38), (240, 228, 204)))
    ajouter('signe:%s_survol' % n, signe(n, (150, 62, 48) if n == 'croix' else (92, 76, 56), (255, 246, 224)))
for n, c in BARRES.items():   # 0 à 8 pixels remplis
    l = []
    for k in range(9):
        im = Image.new('RGBA', (8, 12), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.rectangle([0, 3, 7, 9], fill=NOIR + (255,))
        if k: d.rectangle([0, 4, k - 1, 8], fill=c + (255,)); d.line([0, 4, k - 1, 4], fill=plus(c, 40) + (255,)); d.line([0, 8, k - 1, 8], fill=tuple(int(v * .7) for v in c) + (255,))
        l.append(im)
    ajouter('barre:' + n, l)
def trait(c): im = Image.new('RGBA', (8, 12), (0, 0, 0, 0)); ImageDraw.Draw(im).rectangle([1, 7, 5, 9], fill=c + (255,)); return im
ajouter('route', [trait((150, 124, 88)), trait((76, 64, 50))])
def colonne(f): im = Image.new('RGB', (8, 12), f); ImageDraw.Draw(im).rectangle([0, 0, 3, 11], fill=ORANGE); return im
ajouter('marque', [colonne(CHOISI)])
def rail(c): im = Image.new('RGB', (8, 12), (22, 19, 16)); ImageDraw.Draw(im).rectangle([1, 0, 6, 11], fill=c); return im
ajouter('ascenseur', [rail((36, 31, 26)), rail(CLAIR)])
def ligne(): im = Image.new('RGBA', (8, 12), (0, 0, 0, 0)); ImageDraw.Draw(im).line([0, 6, 7, 6], fill=SOMBRE + (255,)); return im
ajouter('ligne', [ligne()])
def inter(on):   # interrupteur de 5 x 2 cases, dessiné en grand puis réduit
    z = 8; im = Image.new('RGBA', (40 * z, 24 * z), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    fond, bord = ((92, 124, 58), (150, 196, 88)) if on else ((38, 34, 30), (84, 72, 58))
    d.rounded_rectangle([1 * z, 3 * z, 39 * z, 21 * z], 9 * z, fill=NOIR + (255,)); d.rounded_rectangle([2 * z, 4 * z, 38 * z, 20 * z], 8 * z, fill=bord + (255,)); d.rounded_rectangle([3.5 * z, 5.5 * z, 36.5 * z, 18.5 * z], 6.5 * z, fill=fond + (255,))
    x = 30 if on else 10; c = (240, 228, 204) if on else (134, 122, 106)
    d.ellipse([(x - 6.5) * z, 5.5 * z, (x + 6.5) * z, 18.5 * z], fill=NOIR + (255,)); d.ellipse([(x - 5.5) * z, 6.5 * z, (x + 5.5) * z, 17.5 * z], fill=tuple(int(v * .72) for v in c) + (255,)); d.ellipse([(x - 5.5) * z, 6.5 * z, (x + 4.5) * z, 16.2 * z], fill=c + (255,))
    im = im.convert('RGBa').resize((40, 24), Image.BOX).convert('RGBA')
    return [im.crop((c * 8, r * 12, c * 8 + 8, r * 12 + 12)) for r in range(2) for c in range(5)]
ajouter('inter', inter(False) + inter(True))
def mini(on):   # le même, sur une ligne de 3 cases
    im = Image.new('RGBA', (40, 24)); l = inter(on)
    for i, c in enumerate(l): im.paste(c, (i % 5 * 8, i // 5 * 12))
    im = im.crop((0, 2, 40, 22)).convert('RGBa').resize((24, 12), Image.LANCZOS).convert('RGBA'); return [im.crop((c * 8, 0, c * 8 + 8, 12)) for c in range(3)]
ajouter('inter_mini', mini(False) + mini(True))
def coche(on):   # case à cocher de 2 x 1 cases
    z = 8; im = Image.new('RGBA', (16 * z, 12 * z), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle([2 * z, 0, 14 * z - 1, 12 * z - 1], 2 * z, fill=NOIR + (255,)); d.rounded_rectangle([3 * z, 1 * z, 13 * z - 1, 11 * z - 1], 1.5 * z, fill=((150, 196, 88) if on else (132, 104, 76)) + (255,)); d.rounded_rectangle([4 * z, 2 * z, 12 * z - 1, 10 * z - 1], z, fill=((70, 98, 46) if on else (30, 27, 24)) + (255,))
    if on: d.line([(5.2 * z, 6 * z), (7.2 * z, 8.2 * z), (11 * z, 3.6 * z)], fill=(240, 248, 214, 255), width=int(1.6 * z), joint='curve')
    im = im.convert('RGBa').resize((16, 12), Image.BOX).convert('RGBA'); return [im.crop((c * 8, 0, c * 8 + 8, 12)) for c in range(2)]
ajouter('coche', coche(False) + coche(True))
def pave(c, o):   # un pavé de route sur la carte du monde
    im = Image.new('RGBA', (8, 12), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 2, 7, 9], 2, fill=NOIR + (o,)); d.rounded_rectangle([1, 3, 6, 8], 1, fill=c + (o,)); d.line([1, 3, 6, 3], fill=plus(c, 34) + (o,)); return im
def rempart():
    im = Image.new('RGBA', (8, 12), (0, 0, 0, 0)); d = ImageDraw.Draw(im); g = (176, 178, 188)
    d.rectangle([0, 1, 7, 11], fill=NOIR + (255,)); d.rectangle([1, 5, 6, 10], fill=g + (255,)); d.point([(1, 4), (1, 3), (1, 2), (3, 4), (4, 4), (3, 3), (4, 3), (3, 2), (4, 2), (6, 4), (6, 3), (6, 2)], fill=plus(g, 30) + (255,)); d.line([1, 8, 6, 8], fill=(120, 122, 132, 255)); return im
ajouter('voie', [pave((206, 178, 130), 255), pave((206, 178, 130), 120), rempart()])   # route finie, chantier, muraille
COL = 32; f = Image.new('RGBA', (COL * 8, (len(cases) + COL - 1) // COL * 12), (0, 0, 0, 0))
for i, im in enumerate(cases): f.paste(im.convert('RGBA'), (i % COL * 8, i // COL * 12))
f.save(os.path.join(ICI, 'pgm-fenetres.png'))
noms = [(n, None) for n in DESSINS if n != 'ecu'] + [('ecu', t) for t in TEINTES]
for fichier, t in (('pgm-icones.png', 32), ('pgm-icones-grandes.png', 64)):   # les grandes sont dessinées en grand, pas agrandies
    o = Image.new('RGBA', (8 * t, (len(noms) + 7) // 8 * t * 9 // 8), (0, 0, 0, 0))
    for i, (n, c) in enumerate(noms): o.paste(dessiner(n, c or TEINTES[0], t), (i % 8 * t, i // 8 * t * 9 // 8 + t // 16))
    o.save(os.path.join(ICI, fichier))
noms = [n if c is None else 'ecu%d' % TEINTES.index(c) for n, c in noms]
P = Image.open(os.path.join(ICI, '..', 'police', 'pgm_recursive.png')).convert('RGBA').split()[3]
G = P.resize((256, 384), Image.LANCZOS)   # grandes lettres : redessinées depuis la police, les symboles sont agrandis
police = ImageFont.truetype(os.path.join(ICI, '..', '..', '..', 'Outils', 'police-recursive', 'RecursiveMonoLnrSt-ExtraBold.ttf'), 21 * 4)
for code in list(range(33, 127)) + list(range(128, 166)) + [225]:
    m = Image.new('L', (64, 96), 0); ImageDraw.Draw(m).text((32, 72), bytes([code]).decode('cp437'), font=police, fill=255, anchor='ms')
    G.paste(m.resize((16, 24), Image.LANCZOS), (code % 16 * 16, code // 16 * 24))
for prefixe, liste, a in (('pgm-police-', COULEURS, P), ('pgm-police-grande-', GRANDES, G)):
    for n, c in liste.items(): o = Image.new('RGBA', a.size, c + (0,)); o.putalpha(a); o.save(os.path.join(ICI, prefixe + n + '.png'), optimize=True)
def lua(t): return '{ ' + ', '.join('[%r] = %d' % (k, v) for k, v in t.items()) + ' }'
open(os.path.join(ICI, '..', 'scripts_modinstalled', 'tradfr', 'socle', 'planches.lua'), 'w', encoding='utf8').write(
    '-- Index des images des fenêtres. FICHIER FABRIQUÉ par art/fenetres.py : ne pas modifier à la main.\n--@module = true\n'
    'CASES = %s\nICONES = %s\nTOTAL, ECUS = %d, %d\n' % (lua(index), lua({n: i for i, n in enumerate(noms)}), len(cases), len(TEINTES)))
print(len(cases), 'cases,', len(noms), 'icônes')
if len(sys.argv) > 1:
    g = Image.open(os.path.join(ICI, 'pgm-icones.png')); v = Image.new('RGBA', g.size, CARTE + (255,)); v.alpha_composite(g); v.resize((g.width * 4, g.height * 4), 0).save(sys.argv[1])
