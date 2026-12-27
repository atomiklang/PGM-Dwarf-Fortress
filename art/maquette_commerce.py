"""Maquette de la fenêtre Commerce, sur la grille du jeu (8 x 12). Usage : maquette_commerce.py sortie.png fond.png"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw
from icones_biens import dessiner
W, H = 112, 46
F = Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'police', 'pgm_recursive.png')).convert('RGBA')
NOIR, FOND, CARTE, CHOISI = (12, 10, 8), (28, 28, 28), (44, 37, 30), (78, 66, 48)
BOIS, CLAIR, SOMBRE, ORANGE = (100, 80, 60), (132, 107, 81), (68, 54, 39), (255, 150, 20)
CREME, GRIS, OR, VERT, ROUGE = (240, 228, 204), (164, 148, 126), (255, 208, 84), (142, 204, 84), (232, 96, 76)
im = Image.new('RGB', (W * 8, H * 12), FOND); d = ImageDraw.Draw(im)
def rect(x, y, w, h, c): d.rectangle([x * 8, y * 12, (x + w) * 8 - 1, (y + h) * 12 - 1], fill=c)
def cadre(x, y, w, h, c=BOIS, fond=None, e=3):
    a, b, X, Y = x * 8, y * 12, (x + w) * 8 - 1, (y + h) * 12 - 1
    if fond: d.rectangle([a, b, X, Y], fill=fond)
    d.rectangle([a, b, X, Y], outline=NOIR)
    for k in range(1, e): d.rectangle([a + k, b + k, X - k, Y - k], outline=c)
    d.rectangle([a + e, b + e, X - e, Y - e], outline=NOIR)
def txt(x, y, s, c=CREME, g=1):
    for i, ch in enumerate(s):
        n = ch.encode('cp437', 'replace')[0] if ch != '¤' else 15
        t = F.crop((n % 16 * 8, n // 16 * 12, n % 16 * 8 + 8, n // 16 * 12 + 12)).resize((8 * g, 12 * g), 0)
        im.paste(Image.new('RGB', t.size, c), ((x + i * g) * 8, y * 12), t.split()[3])
def icone(x, y, nom, g=1, **k):
    i = dessiner(nom, **k).resize((32 * g, 32 * g), 0); im.paste(i, (x * 8, y * 12 + 2 * g), i)
def barre(x, y, w, part, c):
    d.rectangle([x * 8, y * 12 + 3, (x + w) * 8 - 1, y * 12 + 9], fill=NOIR); d.rectangle([x * 8 + 1, y * 12 + 4, int((x + w * part) * 8) - 2, y * 12 + 8], fill=c)
    d.line([x * 8 + 1, y * 12 + 4, int((x + w * part) * 8) - 2, y * 12 + 4], fill=tuple(min(255, v + 40) for v in c))
def bouton(x, y, w, h, s, fond=BOIS, bord=CLAIR, c=CREME, g=1):
    cadre(x, y, w, h, bord, fond); txt(x + (w - len(s) * g) // 2, y + (h - g) // 2, s, c, g)

# cadre et onglets
cadre(0, 0, W, H, BOIS, FOND, 9); cadre(42, 0, 28, 3, CLAIR, BOIS);
txt(52, 1, 'ROYAUME', OR)
bouton(106, 0, 5, 3, 'X', (103, 60, 53), (150, 84, 72))
for k, (n, s, w) in enumerate((('peuples', 'Voisins', 25), ('villes', 'Vos villes', 25), ('balance', 'Commerce', 25), ('epees', 'Attaquer', 25))):
    x, on = 3 + k * 27, k == 2
    cadre(x, 3, w, 4, ORANGE if on else BOIS, CHOISI if on else SOMBRE); icone(x + 2, 3, n);
    txt(x + 8, 4, s, OR if on else GRIS)
    txt(x + 8, 5, ('6 peuples', '1 ville', '1 contrat reçu', 'aucune')[k], CREME if on else (124, 110, 92))
# voisins
txt(3, 8, 'Choisir un voisin', OR)
V = [('Permanent Confederacy', 60, 3, (170, 60, 52)), ('Lyrics of Whispering', 60, 3, (64, 128, 76)), ('Prestigious Ring', 60, 2, (70, 104, 170)), ('Windy Desert', 0, 6, (196, 146, 52)), ('Thief of Crewing', 0, 9, (120, 76, 150)), ('Coastal Sienna', 0, 6, (60, 140, 150))]
for k, (n, r, j, t) in enumerate(V):
    y, on = 10 + k * 4, k == 0
    rect(2, y, 30, 3, CHOISI if on else CARTE)
    if on: rect(2, y, 1, 3, ORANGE)
    icone(3, y, 'ecu', teinte=t); txt(8, y, n, CREME if on else (214, 200, 176))
    barre(8, y + 1, 16, 0.5 + r / 200, VERT if r > 20 else (200, 176, 90)); txt(25, y + 1, '+%d' % r if r else '0', VERT if r else GRIS)
    txt(8, y + 2, 'livre en %d jours' % j, GRIS)
# étal
txt(34, 8, "L'étal de la saison", OR); txt(60, 8, "prix à l'unité", GRIS)
B = [('ammunition', 'Munitions', 180), ('armour', 'Armures', 75), ('weapons', 'Armes', 194), ('bars', 'Métal', 39), ('cut_gems', 'Gemmes', 36), ('crafts', 'Artisanat', 10), ('cloth', 'Étoffe', 9), ('leather', 'Cuir', 8), ('meat', 'Viande', 10), ('cheese', 'Fromage', 24), ('crops', 'Récoltes', 13), ('wood', 'Bois', 6), ('stone', 'Pierre', 4)]
for k, (c, n, p) in enumerate(B):
    x, y, on = 34 + k % 2 * 21, 10 + k // 2 * 3, k == 1
    cadre(x, y, 20, 3, ORANGE if on else SOMBRE, CHOISI if on else CARTE); icone(x + 1, y, c)
    s = '%d¤' % p; txt(x + 5, y + 1, n, CREME); txt(x + 19 - len(s), y + 1, s, OR)
# comptoir
cadre(76, 8, 34, 25, BOIS, (36, 31, 26))
cadre(78, 9, 10, 6, SOMBRE, (22, 19, 16)); icone(79, 9, 'armour', 2)
txt(90, 9, 'Armures', CREME, 2); txt(90, 12, 'Casque en laiton', GRIS); txt(90, 13, 'au nickel', GRIS)
bouton(78, 16, 5, 3, '-5'); bouton(83, 16, 5, 3, '-1'); txt(90, 16, '2', OR, 2); txt(93, 17, 'sur 4', GRIS); bouton(100, 16, 4, 3, '+1'); bouton(104, 16, 4, 3, '+5')
txt(78, 20, 'Prix', GRIS); txt(100, 20, '150¤', OR, 2)
txt(78, 22, 'Vous donnez', GRIS); icone(78, 23, 'bars'); txt(83, 23, '1 lingot en or', CREME); txt(83, 24, 'valeur 150¤', GRIS); txt(96, 24, 'compte juste', VERT)
txt(78, 26, 'Au dépôt', GRIS); barre(87, 26, 11, 150 / 320, OR); txt(99, 26, '150/320¤', GRIS)
bouton(78, 28, 30, 4, 'COMMANDER', (78, 87, 53), (128, 146, 76), (236, 246, 200), 2)
# en cours
txt(3, 34, 'En cours', OR)
def carte(x, w, bord): cadre(x, 35, w, 8, bord, CARTE)
carte(3, 39, ORANGE); icone(4, 36, 'parchemin'); txt(9, 36, 'Lyrics of Whispering', CREME); txt(9, 37, 'cherche 40 récoltes', GRIS); txt(9, 38, 'paie 12 cuirs, 5 mois au plus', GRIS); bouton(5, 39, 17, 3, 'Accepter', (78, 87, 53), (128, 146, 76)); bouton(23, 39, 17, 3, 'Refuser', (103, 60, 53), (150, 84, 72))
def route(x, w, nom, quoi, part, j, t=(170, 60, 52)):
    carte(x, w, SOMBRE); txt(x + 2, 36, nom, CREME); txt(x + 2, 37, quoi, GRIS)
    for k in range(x + 6, x + w - 6): d.rectangle([k * 8 + 1, 41 * 12 - 5, k * 8 + 5, 41 * 12 - 3], fill=(150, 124, 88) if (k - x - 6) < (w - 12) * part else (76, 64, 50))
    icone(x + 2, 39, 'ecu', teinte=t); icone(x + w - 6, 39, 'villes'); icone(x + 6 + int((w - 16) * part), 38, 'chariot'); txt(x + w - 2 - len(j), 36, j, VERT)
route(43, 33, 'Permanent Confederacy', '50 munitions', 0.35, '3 jours'); route(77, 33, 'Prestigious Ring', '8 étoffes', 0.8, 'demain', (70, 104, 170))
fond = Image.open(sys.argv[2]).convert('RGB') if len(sys.argv) > 2 else Image.new('RGB', (1920, 1080), (40, 60, 40))
fond.paste(im, ((fond.width - im.width) // 2 // 8 * 8, (fond.height - im.height) // 2 // 12 * 12)); fond.save(sys.argv[1]); im.save(sys.argv[1].replace('.png', '-seule.png'))
