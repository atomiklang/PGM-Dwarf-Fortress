#!/usr/bin/env python3
"""Où le jeu range ses propres dessins d'objets dans df.global.gps. Écrit scripts_modinstalled/tradfr/socle/dessins-table.lua.
Usage, après une mise à jour du jeu : dessins_du_jeu.py <dossier g_src du jeu>. Lit graphics.h, livré avec le jeu."""
import os, re, sys
ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.join(ICI, '../scripts_modinstalled/tradfr/socle/dessins-table.lua')
VOULUS = '''branch wood rough_gem boulder rock bars bars_soap gems gem blocks chain_metal chain_rope flask_metal flask_leather flask_glass goblet_metal goblet_stone goblet_wood
instrument_stringed_handheld instrument_wind_handheld instrument_percussion_handheld instrument_keyboard_handheld toy tool generated_tool cage_wood cage_metal barrel_wood barrel_metal
barrel_wood_empty barrel_metal_empty barrel_wood_liquid bucket bucket_wood bucket_metal animal_trap_wood animal_trap_metal backpack quiver splint orthopedic_cast crutch bin bin_wood_empty bag bag_empty bag_in_use box
weapon pants helm gloves shoes shield armor thread cloth sheet tanned_skin liquid powder mechanisms trap_component anvil ammo figurine_metal amulet_metal scepter_metal crown_metal ring_metal
bracelet_metal earring_metal figurine_wood amulet_wood scepter_wood crown_wood ring_wood bracelet_wood earring_wood seeds plant_growth plant fish egg_size1 egg_size2 egg_size3 egg_size4 meat prepared_meal cheese'''.split()
# Blocs d'entiers de graphicst, dans l'ordre : nom chez DFHack, longueur attendue, premier champ après
BLOCS = [('texture_indices4', 4508, 'texpos_item_door_stone_debris'), ('texture_indices5', 60, 'texpos_item_barrel_top_plant'),
         ('texture_indices6', 128, 'texpos_item_bin_top_ammo'), ('texture_indices7', 458, 'texpos_item_statue_artifact')]
CONST = {}
def lire(src):
    s = re.sub(r'//[^\n]*|/\*.*?\*/', '', open(src, encoding='latin1').read(), flags=re.S)
    return s
def champs(s):
    a = s.index('svector<int32_t> texpos_boulder;')
    b = s.index('svector<int32_t> texpos_item_statue_artifact;')
    return re.findall(r'(svector<int32_t>|int32_t|long|short|int16_t|char|bool)\s+([^;]+);', s[a:b + 60])
def main():
    s = lire(os.path.join(sys.argv[1], 'graphics.h'))
    blocs, cour, inconnues = [], [], set()
    for typ, noms in champs(s):
        for nom in noms.split(','):
            nom = nom.strip(); base = re.match(r'\w+', nom).group(0)
            if typ.startswith('svector'):
                if cour: blocs.append((cour, base)); cour = []
                continue
            if typ != 'int32_t': sys.exit('type inattendu : %s %s' % (typ, nom))
            n = 1
            for d in re.findall(r'\[(\w+)\]', nom):
                v = int(d) if d.isdigit() else CONST.get(d) or (re.search(r'\b' + d + r'\s*=?\s*(\d+)', s) and int(re.search(r'\b' + d + r'\s*=?\s*(\d+)', s).group(1)))
                if not v: v = 0; inconnues.add(d)
                n *= v
            cour.append((base, n))
    par_fin = {fin: c for c, fin in blocs}
    out = ["--@module = true", "-- TradFr — où le jeu range ses dessins d'objets. Fichier écrit par art/dessins_du_jeu.py : ne pas le modifier à la main.",
           "-- BLOCS : longueur attendue de chaque bloc ; si le jeu change, on garde nos icônes au lieu de montrer n'importe quoi.", "BLOCS, PLACES = {}, {}"]
    trouves = set()
    for nom, longueur, fin in BLOCS:
        c = par_fin[fin]; total = sum(n for _, n in c)
        print(nom, 'attendu', longueur, 'lu', total)
        out.append("BLOCS['%s'] = %d" % (nom, longueur))
        pos = longueur - total if nom == 'texture_indices4' else 0   # le premier bloc commence bien avant : compté depuis la fin
        for base, n in c:
            k = base.replace('texpos_item_', '')
            if base.startswith('texpos_item_') and k in VOULUS: out.append("PLACES['%s'] = { '%s', %d }" % (k, nom, pos)); trouves.add(k)
            pos += n
    print('constantes non lues (sans effet si elles sont après nos dessins) :', ', '.join(sorted(inconnues)))
    print('manquent :', [v for v in VOULUS if v not in trouves])
    open(SORTIE, 'w', encoding='utf8').write('\n'.join(out) + '\n')
main()
