--@module = true
-- TradFr — Naissances : le monde continue d'avoir des enfants après sa création (idée de « Born Normally »).
-- Après la création du monde, le jeu partage un plafond de personnages historiques entre les civilisations ;
-- une civilisation qui atteint sa part n'a plus de naissances. On lève ces plafonds (-1 = illimité)
-- à chaque chargement du monde ; le jeu les relit depuis la sauvegarde au chargement suivant.
-- Arrêt : les valeurs d'origine sont remises.

local registre = reqscript('tradfr/socle/registre')

origine = nil   -- { pop, site } avant notre changement

local function parms() return df.global.world.worldgen.worldgen_parms end

function appliquer()
    if not dfhack.isWorldLoaded() then return end
    local p = parms()
    if p.total_civ_population ~= -1 or p.site_cap ~= -1 then
        origine = { pop = p.total_civ_population, site = p.site_cap }
    end
    p.total_civ_population = -1
    p.site_cap = -1
end

function restaurer()
    if origine and dfhack.isWorldLoaded() then
        local p = parms()
        p.total_civ_population, p.site_cap = origine.pop, origine.site
    end
    origine = nil
end

registre.enregistrer({
    id = 'naissances', volet = 'interface',
    nom = { fr = 'Naissances après la création du monde', en = 'Births after world creation' },
    demarrer = appliquer,
    arreter = restaurer,
    evenement = function(code)
        if code == SC_WORLD_LOADED then appliquer()
        elseif code == SC_WORLD_UNLOADED then origine = nil end
    end,
})
