--@module = true
-- TradFr — Ennemis plus malins : trois niveaux (Normal, Rusé, Impitoyable) posés sur les réglages de difficulté du jeu.
-- Le jeu garde la main sur ses assaillants : ils creusent, démolissent et construisent plus vite et plus volontiers,
-- et évitent plus tôt les endroits où les leurs meurent. Nombre d'ennemis, fréquence et interdictions : jamais touchés.
-- Ces réglages partent dans la sauvegarde : on garde avec le monde les valeurs d'origine et celles qu'on a posées.
-- Une valeur changée entre-temps dans le menu du jeu devient la nouvelle valeur d'origine.

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')

local CLE = 'tradfr/ennemis'
NIVEAUX = { { fr = 'Normal', en = 'Normal' }, { fr = 'Rusé', en = 'Cunning' }, { fr = 'Impitoyable', en = 'Ruthless' } }

-- Champ -> valeur au niveau 2, valeur au niveau 3, et sens « plus dur » (math.max ou math.min).
local CHAMPS = {
    { 'invader_dig_speed', 100, 200, math.max },
    { 'invader_deconstruct_speed', 100, 200, math.max },
    { 'invader_construct_speed', 100, 200, math.max },
    { 'invader_dig_path_weight_horizontal', 25, 10, math.min },
    { 'invader_deconstruct_path_weight', 10, 5, math.min },
}
local MORTS = { { 0, 2, 4, 6, 8, 10, 15, 20, 50, 100 }, { 5, 10, 15, 20, 30, 40, 50, 60, 80, 100 } }
for i = 0, 9 do CHAMPS[#CHAMPS + 1] = { 'mort' .. i, MORTS[1][i + 1], MORTS[2][i + 1], math.max, i } end

local function lire(d, c) if c[5] then return d.invader_death_path_weight[c[5]] end; return d[c[1]] end
local function ecrire(d, c, v) if c[5] then d.invader_death_path_weight[c[5]] = v else d[c[1]] = v end end

-- Accès au jeu, remplaçables dans les tests.
function difficulte()
    if not dfhack.isMapLoaded() or not dfhack.world.isFortressMode() then return nil end
    return df.global.plotinfo.main.custom_difficulty
end
-- Full Overhaul reconnu à ses elfes noirs, absents de Vanilla+.
function pack_full()
    if not dfhack.isWorldLoaded() then return false end
    for _, e in ipairs(df.global.world.raws.entities.all) do if e.code == 'SM_CV_DROW' then return true end end
    return false
end
-- Gardée avec le monde, pas avec le site : un nouveau fort peut hériter des valeurs posées dans le précédent.
memoire_du_monde = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}
memoire = memoire_du_monde

function niveau()
    local n = reglages.lire('ennemis')
    if NIVEAUX[n] then return n end
    return pack_full() and 2 or 1
end

local function poser(n)
    local d = difficulte()
    if not d then return end
    local m = memoire.lire() or {}
    if n == 1 and not m.pose then return end
    local origine, pose = {}, {}
    for _, c in ipairs(CHAMPS) do
        local k, v = c[1], lire(d, c)
        origine[k] = (m.pose and m.pose[k] == v and m.origine[k]) or v
        pose[k] = n == 1 and origine[k] or c[4](origine[k], c[n])
        if pose[k] ~= v then ecrire(d, c, pose[k]) end
    end
    memoire.garder(n == 1 and {} or { origine = origine, pose = pose })
end

function appliquer() poser(niveau()) end
function arreter() poser(1) end

function choisir(n)
    reglages.ecrire('ennemis', n)
    appliquer()
end
function suivant() choisir(niveau() % #NIVEAUX + 1) end

local AIDES = {
    { fr = "Normal : les réglages de votre partie, sans changement.", en = "Normal: your game's own settings, unchanged." },
    { fr = "Rusé : murs percés deux fois plus vite, et un endroit évité dès 2 morts.", en = "Cunning: walls broken twice as fast, and a place avoided after 2 deaths." },
    { fr = "Impitoyable : murs percés quatre fois plus vite, et les endroits meurtriers encore plus évités.", en = "Ruthless: walls broken four times as fast, and deadly places avoided even more." },
}
function aide_niveau() return AIDES[niveau()] end

-- Ligne du panneau d'options (cachée quand le module est coupé).
function lignes_options()
    if registre.etat('ennemis') ~= 'actif' then return {} end
    local n = NIVEAUX[niveau()]
    return { { fr = 'Niveau : ' .. n.fr, en = 'Level: ' .. n.en } }
end

registre.enregistrer({
    id = 'ennemis', volet = 'contenu',
    nom = { fr = 'Ennemis plus malins pendant les sièges', en = 'Smarter enemies during sieges' },
    demarrer = function() appliquer() end,
    arreter = function() arreter() end,
    evenement = function(code) if code == SC_MAP_LOADED then appliquer() end end,
})
