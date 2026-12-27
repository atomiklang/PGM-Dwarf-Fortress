"""Dessin du bouton PGM : art/pgm-bouton.png. Dessin original, entièrement défini ici. Usage : python3 art/bouton.py [apercu.png]
Deux états côte à côte (normal, survol), 88 x 36 px chacun (11 x 3 caractères) : une tête de nain casquée, puis « PGM »."""
import os, sys
from PIL import Image, ImageDraw
ICI = os.path.dirname(os.path.abspath(__file__))
L, H = 88, 36
NAIN = """
........cccc........
......ccaaaacc......
.....caaaaaaaac.....
....caaawwaaaaac....
....caawaaaaaaac....
...caaawaaaaaaaac...
...caaaaaaaaaaaac...
...cooooooooooooc...
...cojojojojojooc...
...cooooooooooooc...
...cppppnnnnppppc...
...cpbbpnnnnpbbpc...
...cppbpnnnnpbppc...
...cppppnnnnppppc...
..cbbpppnnnnpppbbc..
..cbbbbbbbbbbbbbbc..
..cbbdbbmmmmbbdbbc..
..cbbbdbbbbbbdbbbc..
...cbbbdbbbbdbbbc...
...cbbbbdbbdbbbbc...
....cbbbbddbbbbc....
.....cbbbddbbbc.....
......cbbddbbc......
.......cboobc.......
........cccc........
""".strip("\n").split("\n")
TEINTES = {"c": (24, 18, 16), "a": (134, 146, 158), "w": (214, 224, 232), "o": (196, 142, 48), "j": (250, 214, 112),
           "p": (224, 168, 128), "n": (198, 128, 96), "b": (176, 84, 36), "d": (128, 56, 26), "m": (96, 36, 28)}
LETTRES = {"P": ["1111.", "11.11", "11.11", "11.11", "1111.", "11...", "11...", "11...", "11..."],
           "G": [".1111", "11...", "11...", "11...", "11.11", "11.11", "11.11", "11.11", ".1111"],
           "M": ["11...11", "111.111", "1111111", "11.1.11", "11.1.11", "11...11", "11...11", "11...11", "11...11"]}


def bouton(survol):
    im = Image.new("RGBA", (L, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    bord, clair, ombre = ((255, 214, 104), (255, 240, 176), (170, 112, 34)) if survol else ((204, 152, 58), (242, 202, 108), (126, 82, 28))
    haut, bas = ((104, 66, 38), (72, 44, 28)) if survol else ((74, 48, 32), (46, 30, 22))
    d.rounded_rectangle([0, 0, L - 1, H - 1], 4, fill=(18, 13, 11, 255))
    d.rounded_rectangle([1, 1, L - 2, H - 2], 3, fill=bord + (255,))
    d.line([4, 1, L - 5, 1], fill=clair + (255,)); d.line([1, 4, 1, H - 5], fill=clair + (255,))
    d.line([4, H - 2, L - 5, H - 2], fill=ombre + (255,)); d.line([L - 2, 4, L - 2, H - 5], fill=ombre + (255,))
    d.rectangle([3, 3, L - 4, H - 4], fill=(18, 13, 11, 255))
    for y in range(4, H - 4):
        t = (y - 4) / (H - 9); d.line([4, y, L - 5, y], fill=tuple(int(a + (b - a) * t) for a, b in zip(haut, bas)) + (255,))
    for x, y in ((5, 5), (L - 6, 5), (5, H - 6), (L - 6, H - 6)): d.point([x, y], fill=clair + (255,))
    for j, ligne in enumerate(NAIN):
        for i, c in enumerate(ligne):
            if c in TEINTES: im.putpixel((8 + i, 5 + j), TEINTES[c] + (255,))
    d.line([32, 7, 32, H - 8], fill=ombre + (255,)); d.line([33, 7, 33, H - 8], fill=(24, 16, 12, 255))
    x = 38
    for l in "PGM":
        larg = len(LETTRES[l][0])
        for passe, teinte in ((2, (18, 13, 11)), (0, None)):
            for j, ligne in enumerate(LETTRES[l]):
                for i, c in enumerate(ligne):
                    if c != "1": continue
                    t = teinte or (clair if j < 3 else bord if j < 6 else tuple((a + b) // 2 for a, b in zip(bord, ombre)))
                    px, py = x + i * 2 + (1 if passe else 0), 9 + j * 2 + (1 if passe else 0)
                    d.rectangle([px, py, px + 1, py + 1], fill=t + (255,))
        x += larg * 2 + 3
    return im


planche = Image.new("RGBA", (2 * L, H), (0, 0, 0, 0))
planche.paste(bouton(False), (0, 0)); planche.paste(bouton(True), (L, 0))
planche.save(os.path.join(ICI, "pgm-bouton.png"))
if len(sys.argv) > 1:
    f = Image.new("RGBA", (2 * L + 12, H + 8), (52, 74, 44, 255)); f.paste(bouton(False), (4, 4), bouton(False)); f.paste(bouton(True), (L + 8, 4), bouton(True))
    f.resize((f.width * 5, f.height * 5), Image.NEAREST).save(sys.argv[1])
