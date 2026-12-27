--@module = true
-- TradFr — Animaux domestiques. « Accurate Domestic Animal Graphics Compilation » (ryno et mcnuggy, Workshop 3072627813)
-- exige les graphismes de créatures du jeu de base, que Fantastic Fantasy Fortress remplace : la création du monde est
-- refusée. Quand les deux mods sont choisis, on remplace en mémoire cette exigence par « avant Fantastic Fantasy
-- Fortress », comme leur page l'explique. Aucun de leurs fichiers n'est livré ni modifié.

local registre = reqscript('tradfr/socle/registre')

local MOD, FFF, BASE = 'accurate_domestic_animal_graphics', 'FANTASTIC_FANTASY_FORTRESS', 'vanilla_creatures_graphics'
local LISTES = { 'base_available_mod_header', 'object_load_order_mod_header', 'available_mod_header' }

-- Les deux écrans où l'on choisit les mods : nouveau monde et arène.
function ecran()
    return dfhack.gui.getViewscreenByType(df.viewscreen_new_regionst, 0)
        or dfhack.gui.getViewscreenByType(df.viewscreen_new_arenast, 0)
end

function tick()
    local vs = ecran()
    if not vs then return end
    local fff = false
    for _, m in ipairs(vs.object_load_order_mod_header) do fff = fff or m.id == FFF end
    local avant, apres = fff and BASE or FFF, fff and FFF or BASE
    for _, liste in ipairs(LISTES) do
        for _, m in ipairs(vs[liste]) do
            if m.id == MOD then
                for _, d in ipairs(m.dependencies) do if d.value == avant then d.value = apres end end
            end
        end
    end
end

registre.enregistrer({
    id = 'animaux', volet = 'contenu', intervalle = 10,
    nom = { fr = 'Animaux domestiques variés', en = 'Varied domestic animals' },
    tick = function() tick() end,
})
