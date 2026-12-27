--@module = true
-- TradFr — Étiquettes de matières (idée d'Item Tagger, écrit pour PGM) :
--   [→fer] minerai : métal obtenu · [magma-safe] résiste au magma · [flux] fondant · [fuel] combustible
--   [brewable] brassable · [cookable] à cuire · [edible] comestible cru · [millable] à moudre / fibre
-- Les étiquettes sont en anglais dans les raws ; la traduction les affiche en français.
-- Appliqué au chargement du monde et de la carte. Arrêt : les noms d'origine sont remis.

local registre = reqscript('tradfr/socle/registre')

local FL = string.char(26)   -- flèche CP437
origine = origine or {}      -- [matière] = { [état] = nom d'origine }

local function sans(n) return (n or ''):gsub('%s*%[[a-z%-]+%]', ''):gsub('%s*%[' .. FL .. '[^%]]*%]', '') end

local function poser(m, etats, tags)
    if #tags == 0 then return 0 end
    local suf = ' [' .. table.concat(tags, '] [') .. ']'
    for _, s in ipairs(etats) do
        local n = m.state_name[s]
        if n and n ~= '' then
            origine[m] = origine[m] or {}
            if origine[m][s] == nil then origine[m][s] = sans(n) end
            m.state_name[s] = origine[m][s] .. suf
        end
    end
    return 1
end

local function magma_sur(m)
    local h = m.heat
    for _, f in ipairs({ 'heatdam_point', 'melting_point', 'ignite_point', 'boiling_point' }) do
        local v = h[f]; if v ~= 60001 and v <= 12000 then return false end
    end
    return true
end
local function classe(m, c) for _, s in ipairs(m.reaction_class) do if s.value == c then return true end end end
local function produit(m, p) for _, s in ipairs(m.reaction_product.id) do if s.value == p then return true end end end

function appliquer()
    if not dfhack.isWorldLoaded() then return 0 end
    local S = df.matter_state
    local raws = df.global.world.raws
    local n = 0
    for _, r in ipairs(raws.inorganics.all) do   -- pierres, minerais
        local m, t = r.material, {}
        if not r.flags.GENERATED and not m.flags.IS_METAL then
            for _, mi in ipairs(r.metal_ore.mat_index) do
                local met = raws.inorganics.all[mi]
                if met then t[#t + 1] = FL .. sans(met.material.state_name[S.Solid]) end
            end
            if magma_sur(m) then t[#t + 1] = 'magma-safe' end
            if classe(m, 'FLUX') then t[#t + 1] = 'flux' end
            if classe(m, 'COAL') then t[#t + 1] = 'fuel' end
            n = n + poser(m, { S.Solid }, t)
        end
    end
    for _, p in ipairs(raws.plants.all) do         -- plantes et leurs produits
        for _, m in ipairs(p.material) do
            if not m.flags.ALCOHOL then             -- les boissons elles-mêmes : pas d'étiquette
                local t = {}
                if produit(m, 'DRINK_MAT') then t[#t + 1] = 'brewable' end
                if m.flags.EDIBLE_COOKED and not m.flags.EDIBLE_RAW then t[#t + 1] = 'cookable' end
                if m.flags.EDIBLE_RAW then t[#t + 1] = 'edible' end
                if produit(m, 'MILL_MAT') or (m.id == 'THREAD' and p.flags.THREAD) then t[#t + 1] = 'millable' end
                n = n + poser(m, { S.Solid }, t)
            end
        end
    end
    for _, c in ipairs(raws.creatures.all) do      -- miel et autres matières animales brassables
        for _, m in ipairs(c.material) do
            if produit(m, 'DRINK_MAT') then n = n + poser(m, { S.Solid, S.Liquid }, { 'brewable' }) end
        end
    end
    return n
end

function restaurer()
    if dfhack.isWorldLoaded() then
        for m, etats in pairs(origine) do
            for s, nom in pairs(etats) do m.state_name[s] = nom end
        end
    end
    origine = {}
end

registre.enregistrer({
    id = 'etiquettes', volet = 'interface',
    nom = { fr = 'Étiquettes de matières', en = 'Material tags' },
    demarrer = appliquer,
    arreter = restaurer,
    evenement = function(code)
        if code == SC_WORLD_LOADED or code == SC_MAP_LOADED then appliquer()
        elseif code == SC_WORLD_UNLOADED then origine = {} end
    end,
})
