# Monte les films de la galerie : python3 art/films.py <dossier des prises> <dossier de sortie> [scène…]. Prises : <dossier>/prairie-<scène>/mesure-g*.png (Prototype fluidite/prairie.sh film).
import multiprocessing, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from concurrent.futures import ProcessPoolExecutor
prises, sortie, choix = sys.argv[1], sys.argv[2], sys.argv[3:]
sys.argv = ['x', '/tmp']
FILMS = {'nuit': ('Lights', 'EN-8-lights', 110, (100, 80, 1530, 883), None), 'meteo': ('Weather', 'EN-9-weather', 90, (495, 271, 930, 537), None),
         'escouades': ('Squads', 'EN-10-squads', 90, (305, 125, 1305, 753), 38)}
def vert(p): return p[1] > p[0] * 1.25 and p[1] > p[2] * 1.1
def blanchir(dossier, premiere, t=48):   # le jeu ne dessine pas la neige sous les troncs : leurs coins verts prennent la neige de la case voisine
    from PIL import Image
    import glob
    f = sorted(glob.glob(dossier + '/mesure-g*.png'))[premiere:]; im = Image.open(f[0]).convert('RGB'); px = im.load(); cases = []
    def coins(x, y): return [px[x + i, y + j] for i in (1, t - 2) for j in (1, t - 2)]
    for y in range(200, 900):
        for x in range(400, 1500):
            if vert(px[x, y]) and not vert(px[x - 1, y]) and not vert(px[x, y - 1]) and all(map(vert, coins(x, y))) and not any(abs(x - a) < t and abs(y - b) < t for a, b in cases): cases.append((x, y))
    paires = []
    for x, y in cases:
        v = [(x + i * t, y + j * t) for i, j in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1))]
        paires.append((x, y, min(v, key=lambda c: sum(max(q) < 150 or vert(q) for q in im.crop((c[0], c[1], c[0] + t, c[1] + t)).get_flattened_data()))))
    for n in f:
        im = Image.open(n).convert('RGB'); px = im.load()
        for x, y, (a, b) in paires:
            for i in range(t):
                for j in range(t):
                    if vert(px[x + i, y + j]): px[x + i, y + j] = px[a + i, b + j]
        im.save(n)
    return cases
def monter(s):
    import galerie
    if s == 'meteo': print('troncs', blanchir('%s/prairie-%s' % (prises, s), 44))
    legende, nom, duree, coupe, fin = FILMS[s]; galerie.film('%s/prairie-%s' % (prises, s), legende, '%s/%s.gif' % (sortie, nom), duree, coupe, fin); return nom
if __name__ == '__main__':
    with ProcessPoolExecutor(2, multiprocessing.get_context('fork')) as p: print(*p.map(monter, choix or FILMS))
