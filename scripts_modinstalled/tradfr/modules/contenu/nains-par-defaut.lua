--@module = true
-- TradFr — Nains par défaut. Le Full ajoute des races jouables (elfes lunaires, elfes solaires…) ; sur l'écran de
-- choix du site, PGM présélectionne la civilisation naine, une seule fois par écran. Le joueur peut toujours en
-- choisir une autre : son choix n'est plus touché tant qu'il reste sur cet écran.

local registre = reqscript('tradfr/socle/registre')

local deja = nil   -- écran déjà réglé

function ecran() return dfhack.gui.getViewscreenByType(df.viewscreen_choose_start_sitest, 0) end
function taille(v) return #v end   -- vecteur DFHack (remplacé dans les tests)
function nom_race(r) local c = df.creature_raw.find(r); return c and c.creature_id end

function tick()
    local vs = ecran()
    if not vs then deja = nil; return end
    if vs == deja then return end
    deja = vs
    for i = 0, taille(vs.start_civ) - 1 do
        local civ = vs.start_civ[i]
        if civ and nom_race(civ.race) == 'DWARF' then vs.selected_civ = i; return end
    end
end

registre.enregistrer({
    id = 'nains_par_defaut', volet = 'contenu', intervalle = 10,
    nom = { fr = 'Nains par défaut à l\'embarquement', en = 'Dwarves by default at embark' },
    tick = function() tick() end,
})
