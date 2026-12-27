"""Galerie du Workshop : vraies fenêtres du mod sur fond sombre, avec une légende toujours à la même place.
Usage (depuis tradfr) : python3 art/galerie.py dossier [noms de vues]   -> EN-1-… puis FR-1-…"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageDraw, ImageFilter, ImageSequence
ICI = os.path.dirname(os.path.abspath(__file__)); RACINE = os.path.dirname(ICI)
L, H, BANDE = 1920, 1200, 92
VUES = [   # nom du fichier, vue (ou GIF), légende anglaise, légende française (None : image sans texte, une seule version, en anglais)
    ('preparation', 'embarquement:ecran', 'Prepare your journey: search, sort and see at a glance what is missing', 'Préparez votre voyage : cherchez, triez, voyez tout de suite ce qui manque'),
    ('royaume-commerce', 'royaume:commerce', 'Your realm: order goods, sign contracts and borrow from your neighbours', 'Votre royaume : commandez, signez des contrats, empruntez à vos voisins'),
    ('royaume-missions', 'missions:missions', 'Missions: send your squads to protect a village, for a reward', 'Missions : envoyez vos escouades protéger un village contre une prime'),
    ('royaume-routes', 'routes:routes', 'Roads and walls: keep your convoys safe on the way', 'Routes et murailles : protégez vos convois en chemin'),
    ('quetes', 'quetes:panneau', 'Quests guide your fortress, step by step', 'Des quêtes guident votre forteresse, pas à pas'),
    ('universite', 'universite:universite', 'University: choose what each dwarf will study', 'Université : choisissez ce que chaque nain étudie'),
    ('universite-etude', RACINE + "/../../Dossiers/Aperçus/Université - gestes d'étude.gif", 'University', None),
]
POLICE = Image.open(ICI + '/pgm-police-or.png').convert('RGBA')
def ecrire(im, texte, y, zoom=3):
    b = texte.encode('cp437'); l = Image.new('RGBA', (len(b) * 8, 12)); n = POLICE.width // 8
    for i, c in enumerate(b): l.alpha_composite(POLICE.crop((c % n * 8, c // n * 12, c % n * 8 + 8, c // n * 12 + 12)), (i * 8, 0))
    while l.width * zoom > im.width - 60: zoom -= 0.5
    l = l.resize((int(l.width * zoom), int(12 * zoom)), Image.LANCZOS); im.alpha_composite(l, ((im.width - l.width) // 2, y - l.height // 2))
def fond(l, h, bande):
    im = Image.new('RGBA', (l, h), (20, 19, 21, 255)); d = ImageDraw.Draw(im)
    d.rectangle((0, h - bande, l, h), fill=(44, 34, 28, 255)); d.rectangle((0, h - bande, l, h - bande + 3), fill=(124, 94, 70, 255)); return im
def fenetre(vue, langue, legende, sortie):
    brut = sortie + '.brut.png'
    subprocess.run([sys.executable, 'tests/apercu_fenetres.py', vue, brut, langue], cwd=RACINE, check=True, env={**os.environ, 'GALERIE': '1'})
    f = Image.open(brut).convert('RGBA'); os.remove(brut)
    place = (L - 60, H - BANDE - 40); k = min(place[0] / f.width, place[1] / f.height, 1.25)
    if k != 1: f = f.resize((round(f.width * k), round(f.height * k)), Image.LANCZOS)
    im = fond(L, H, BANDE); x, y = (L - f.width) // 2, (H - BANDE - f.height) // 2
    o = Image.new('RGBA', im.size); ImageDraw.Draw(o).rectangle((x - 4, y + 6, x + f.width + 4, y + f.height + 10), fill=(0, 0, 0, 200))
    im.alpha_composite(o.filter(ImageFilter.GaussianBlur(14))); im.alpha_composite(f, (x, y))
    d = ImageDraw.Draw(im); d.rectangle((0, H - BANDE, L, H), fill=(44, 34, 28, 255)); d.rectangle((0, H - BANDE, L, H - BANDE + 3), fill=(124, 94, 70, 255))
    ecrire(im, legende, H - BANDE // 2 + 2); im.convert('RGB').save(sortie, optimize=True)
def anime(source, legende, sortie):
    g = Image.open(source); l, h, b = 960, 600, 46; images = []
    for s in ImageSequence.Iterator(g):
        f = s.convert('RGBA'); k = (h - b - 12) / f.height; f = f.resize((round(f.width * k), round(f.height * k)), Image.LANCZOS)
        im = fond(l, h, b); im.alpha_composite(f, ((l - f.width) // 2, 6)); ecrire(im, legende, h - b // 2 + 1, 1.5); images.append(im.convert('RGB'))
    p = images[0].quantize(255); images = [i.quantize(palette=p, dither=0) for i in images]
    images[0].save(sortie, save_all=True, append_images=images[1:], duration=g.info.get('duration', 130), loop=0, optimize=True)
def film(dossier, legende, sortie, duree=90, coupe=(240, 125, 1440, 831), fin=None):   # prises de vue de phase-galerie.lua ; coupe : gauche, haut, largeur, hauteur
    import glob
    l, h, b = 800, 500, 38; x, y, w, k = coupe; images = []
    for f in sorted(glob.glob(dossier + '/mesure-g*.png'))[:fin]:
        im = fond(l, h, b); im.paste(Image.open(f).convert('RGB').crop((x, y, x + w, y + k)).resize((l, h - b), Image.LANCZOS), (0, 0))
        ImageDraw.Draw(im).rectangle((0, h - b, l, h - b + 1), fill=(124, 94, 70, 255)); ecrire(im, legende, h - b // 2 + 1, 1.5); images.append(im.convert('RGB'))
    # couleurs prises à cinq moments du film, la légende comptée en grand pour garder son or ; sans tramage, trois fois plus léger
    planche = Image.new('RGB', (l, h * 5 + 400)); [planche.paste(images[len(images) * (2 * i + 1) // 10], (0, h * i)) for i in range(5)]
    planche.paste(images[0].crop((l // 2 - 60, h - b, l // 2 + 60, h)).resize((l, 400), Image.NEAREST), (0, h * 5))
    p = planche.quantize(255); images = [i.quantize(palette=p, dither=0) for i in images]
    images[0].save(sortie, save_all=True, append_images=images[1:], duration=duree, loop=0, optimize=True)
def une(t):
    i, langue, (nom, vue, en, fr) = t; leg = en if langue == 'en' else fr; f = '%s/%s-%d-%s' % (sys.argv[1], langue.upper(), i, nom)
    if vue.endswith('.gif'): anime(vue, leg, f + '.gif')
    else: fenetre(vue, langue, leg, f + '.png')
if __name__ == '__main__':
    os.makedirs(sys.argv[1], exist_ok=True)
    with ThreadPoolExecutor(2) as p: list(p.map(une, [(i, l, v) for l in ('en', 'fr') for i, v in enumerate(VUES, 1)
        if (l == 'en' or v[3]) and (len(sys.argv) < 3 or v[0] in sys.argv[2:])]))
