-- TradFr — dessin de la fenêtre « Choisir un site » : huit conseils, une image pour chacun.
--@module = true

local texte = reqscript('tradfr/socle/vitrine').texte
local function A(icone, fr, texte_fr, en, texte_en) return { icone = icone, nom = { fr = fr, en = en }, texte = { fr = texte_fr, en = texte_en } } end
ASTUCES = {
    A('loupe', 'Recherche', "Le bouton « Recherche spécifique » filtre la carte : eau, aquifère, sol, métaux, voisins. Commencez large, puis resserrez.",
        'Search', 'The "Find embark location" button filters the map: water, aquifer, soil, metals, neighbours. Start broad, then narrow down.'),
    A('goutte', 'Aquifère', "Il inonde les couches perméables quand on creuse. Pour un premier fort : aucun aquifère, ou « Aquifère léger ».",
        'Aquifer', 'It floods permeable layers when you dig. For a first fort: no aquifer, or "Light aquifer".'),
    A('riviere', 'Eau', "Une rivière ou un ruisseau donne de l'eau toute l'année. Un étang peut geler ou s'assécher. Évitez l'eau salée.",
        'Water', 'A river or brook gives water all year. A pond may freeze or dry up. Avoid salt water.'),
    A('bars', 'Fer et fondant', "Magnétite, hématite ou limonite donnent du fer. L'acier demande aussi du calcaire, de la dolomie, de la craie ou du marbre.",
        'Iron and flux', 'Magnetite, hematite or limonite give iron. Steel also needs limestone, dolomite, chalk or marble.'),
    A('wood', 'Bois', "Il en faut pour les lits, le charbon et les tonneaux. « Clairsemé » suffit, « Aucun » rend le début difficile.",
        'Wood', 'You need it for beds, charcoal and barrels. "Sparse" is enough; "None" makes the start hard.'),
    A('sablier', 'Sable et argile', "Le sable sert au verre, l'argile à la poterie. Le détail des couches du site indique les deux.",
        'Sand and clay', 'Sand makes glass, clay makes pottery. The site layer details show both.'),
    A('crane', 'Danger', "« Sinistre », « Hanté » ou « Terrifiant » : morts-vivants et créatures hostiles. Un voisin en guerre envoie des sièges.",
        'Danger', '"Sinister", "Haunted" or "Terrifying": undead and hostile creatures. A neighbour at war sends sieges.'),
    A('carte', 'Taille du site', "Un site de 3x3 à 4x4 cases suffit. Plus grand ralentit le jeu sans grand avantage.",
        'Site size', 'A 3x3 to 4x4 site is enough. Bigger slows the game without much benefit.'),
}
function astuces(_, p)
    for i, a in ipairs(ASTUCES) do
        local x, y = 2 + (i - 1) % 2 * 51, 4 + math.floor((i - 1) / 2) * 9
        p:cadre(x, y, 50, 8, 'fiche')
        p:cadre(x + 1, y + 1, 10, 6, 'creux')
        p:grande_icone(x + 2, y + 1, a.icone)
        p:txt(x + 13, y + 1, texte(a.nom), 'or')
        p:para(x + 13, y + 2, 35, texte(a.texte), 'creme', 5)
    end
end
