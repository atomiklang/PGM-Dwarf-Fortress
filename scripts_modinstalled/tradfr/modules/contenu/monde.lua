--@module = true
-- TradFr — Monde varié : agit pendant la création du monde, avant les rivières, les peuples et l'histoire.
-- 1. deux pôles ; 2. climats et faune par bandes, sur le relief tiré au hasard par le jeu ;
-- 3. contrôle : s'il manque un type de départ, le terrain est refusé par la règle du jeu lui-même, qui en refait un.
-- Concerne les réglages simples et le réglage « PGM ». Un réglage détaillé du joueur n'est jamais touché.

local registre = reqscript('tradfr/socle/registre')
local L = reqscript('tradfr/modules/contenu/monde-logique')

local RIVIERES, VEGETATION, VIVANT = 4, 6, 8   -- étapes de la création (world_generatorst.state)
local IMPOSSIBLE = 1000000
local DEUX_POLES = 5   -- valeur lue dans le jeu pour [POLE:NORTH_AND_SOUTH] ; df.pole_type.Both (2) ne fait qu'un pôle

local function statut() return df.global.world.worldgen_status end
local function reglage() return df.global.world.worldgen.worldgen_parms end
local function donnees() return df.global.world.world_data end

acces = {
    etat = function() return statut().state, statut().num_rejects end,
    notre = function()
        local vs = dfhack.gui.getViewscreenByType(df.viewscreen_new_regionst, 0)
        return vs ~= nil and (vs.doing_simple_params == 1 or reglage().title == 'PGM')
    end,
    grand = function() return L.assez_grand(reglage().dim_x, reglage().dim_y) end,
    deux_poles = function() reglage().pole = DEUX_POLES end,
    corriger = function()
        local W = donnees(); local h = W.world_height
        for x = 0, W.world_width - 1 do
            local colonne = W.region_map[x]
            for y = 0, h - 1 do
                local m, d = colonne:_displace(y), L.distance(y, h)
                m.savagery = L.sauvagerie(d, m.savagery)
                m.rainfall = L.pluie(d, m.rainfall)
                m.drainage = L.drainage(d, m.drainage)
                m.temperature = L.temperature(d, m.temperature, m.elevation)
            end
        end
    end,
    manques = function()
        local W = donnees(); local w, h = W.world_width, W.world_height
        local b = L.bilan(w, h, function(x, y)
            local m = W.region_map[x]:_displace(y)
            return { biome = df.biome_type[dfhack.maps.getBiomeType(x, y)] or 'OCEAN_TEMPERATE', sauvage = m.savagery, riviere = m.flags.has_river }
        end)
        return L.manques(b, w, h), b
    end,
    -- « assez de hautes terres après l'érosion » : la dernière règle que le jeu vérifie sur le terrain
    exigence = function(v) if v then reglage().elevation_ranges_2 = v end return reglage().elevation_ranges_2 end,
    note = function() end,
}

local etat_vu, rejets_vus, corrige, controle, origine
function oublier() etat_vu, rejets_vus, corrige, controle, origine = nil, nil, false, false, nil end
oublier()

local function remettre() if origine then acces.exigence(origine); origine = nil end end

function pas()
    local e, n = acces.etat()
    if n ~= rejets_vus then remettre(); rejets_vus, corrige, controle = n, false, false end
    if e >= VIVANT then remettre() end
    if not acces.notre() or not acces.grand() then return end
    if e == 1 and etat_vu ~= 1 then acces.deux_poles() end
    etat_vu = e
    if e == RIVIERES and not corrige then corrige = true; acces.corriger() end
    if e == VEGETATION and corrige and not controle then
        controle = true
        local m, b = acces.manques()
        acces.note(m, b)
        if #m > 0 then origine = acces.exigence(); acces.exigence(IMPOSSIBLE) end
    end
end

function arreter() pcall(remettre); oublier() end

local en_marche = false
local function boucle()
    if not en_marche then return end
    if not dfhack.gui.getViewscreenByType(df.viewscreen_new_regionst, 0) or registre.etat('monde') ~= 'actif' then
        en_marche = false; arreter(); return
    end
    registre.appeler('monde', 'avancer')
    dfhack.timeout(1, 'frames', boucle)
end

registre.enregistrer({
    id = 'monde', volet = 'contenu', vues = { 'new_region' },
    nom = { fr = 'Monde varié', en = 'Varied world' },
    demarrer = function() end, arreter = function() arreter() end,
    avancer = function() pas() end,
    dessiner = function() if not en_marche then en_marche = true; boucle() end end,
})
