"""Image d'une vue de fenêtre, sans lancer le jeu. Usage (depuis tradfr) : python3 tests/apercu_fenetres.py royaume:commerce sortie.png [fr|en]"""
import subprocess, sys
from PIL import Image
l = subprocess.run(['luajit', 'tests/apercu_fenetres.lua', sys.argv[1], *sys.argv[3:4]], capture_output=True, text=True)
if l.returncode: sys.exit(l.stderr)
couches, planches, taille = ({}, {}), {}, (1, 1)
for s in l.stdout.splitlines():
    m = s.split()
    if m[0] == '#': taille = int(m[1]), int(m[2]); continue
    nom, i, c, x, y = m[0], int(m[1]), int(m[2]), int(m[3]), int(m[4])
    if c == 0: couches[1].pop((x, y), None)   # comme le jeu : repeindre le fond efface le dessus
    couches[c][x, y] = (nom, i)
im = Image.new('RGBA', (taille[0] * 8, taille[1] * 12), (0, 0, 0, 255))
for c in couches:
    for (x, y), (nom, i) in c.items():
        p = planches.setdefault(nom, Image.open('art/%s.png' % nom).convert('RGBA')); n = p.width // 8
        im.alpha_composite(p.crop((i % n * 8, i // n * 12, i % n * 8 + 8, i // n * 12 + 12)), (x * 8, y * 12))
im.convert('RGB').resize((im.width * 2, im.height * 2), 0).save(sys.argv[2])
