--@module = true
-- TradFr — Groupes de métiers PGM au début d'un fort (16 groupes, chacun reprend toute sa catégorie).
-- Seulement si les groupes du jeu sont intacts ; les nains déjà affectés sont reportés.
-- Une fois par fort. Arrêt : les groupes créés restent (ils appartiennent à la sauvegarde).

local registre = reqscript('tradfr/socle/registre')
local function cat(nom)   -- tous les métiers d'une catégorie du jeu (petite roue crantée)
    local t = {}
    for l = 0, df.unit_labor._last_item do
        local a = df.unit_labor.attrs[l]
        if a and a.category == df.unit_labor_category[nom] then t[#t + 1] = l end
    end
    return t
end
local function sauf(t, ...) local x = {}; for _, v in ipairs({...}) do x[v] = true end
    local r = {}; for _, l in ipairs(t) do if not x[l] then r[#r + 1] = l end end; return r end
local reglages = reqscript('tradfr/socle/reglages')
local function anglais() return reglages.langue() ~= 'fr' end
local function groupes()
    local L, I = df.unit_labor, df.work_detail_icon_type
    return {
        { 'Mineurs', 'Miners', I.MINERS, { L.MINE } },
        { 'Bûcherons', 'Woodcutters', I.WOODCUTTERS, { L.CUTWOOD } },
        { 'Maçons', 'Masons', I.STONECUTTERS, cat('Stoneworking') },
        { 'Charpentiers', 'Carpenters', I.ENGRAVERS, sauf(cat('Woodworking'), L.CUTWOOD) },
        { 'Cultivateurs', 'Farmers', I.PLANTERS, { L.PLANT, L.HERBALIST } },
        { 'Chasseurs', 'Hunters', I.HUNTERS, { L.HUNT, L.TRAPPER, L.FISH } },
        { 'Bouchers', 'Butchers', I.FISHERMEN, { L.BUTCHER, L.TANNER, L.GELD, L.CLEAN_FISH, L.DISSECT_FISH, L.DISSECT_VERMIN } },
        { 'Cuisiniers', 'Cooks', I.PLANT_GATHERERS, { L.COOK, L.MAKE_CHEESE, L.MILK, L.MILLER } },
        { 'Brasseurs', 'Brewers', I.CUSTOM_1, { L.BREWER, L.PROCESS_PLANT, L.PRESSING } },
        { 'Forgerons', 'Smiths', I.CUSTOM_2, { L.FORGE_WEAPON, L.FORGE_ARMOR, L.FORGE_FURNITURE, L.METAL_CRAFT } },
        { 'Fondeurs', 'Smelters', I.CUSTOM_3, { L.SMELT, L.BURN_WOOD, L.GLASSMAKER, L.POTTERY, L.GLAZING, L.POTASH_MAKING, L.LYE_MAKING } },
        { 'Artisans', 'Craftsdwarves', I.CUSTOM_4, { L.WOOD_CRAFT, L.STONE_CRAFT, L.BONE_CARVE, L.CUT_GEM, L.ENCRUST_GEM, L.WAX_WORKING,
                                                    L.PAPERMAKING, L.BOOKBINDING, L.SOAP_MAKER, L.EXTRACT_STRAND } },
        { 'Tisserands', 'Weavers', I.CUSTOM_5, { L.WEAVER, L.CLOTHESMAKER, L.SPINNER, L.DYER, L.LEATHER, L.SHEARER } },
        { 'Ingénieurs', 'Engineers', I.SIEGE_OPERATORS, cat('Engineering') },
        { 'Transporteurs', 'Haulers', I.HAULERS, cat('Hauling') },
        { 'Soignants', 'Medics', I.ORDERLIES, cat('Healthcare') },
    }
end

-- nains déjà affectés (embarquement) : on les reporte dans le groupe PGM correspondant
local REPORT = { Miners = 'Miners', Woodcutters = 'Woodcutters', Hunters = 'Hunters', Fishermen = 'Hunters', Fisherdwarves = 'Hunters',
                 Planters = 'Farmers', ['Plant gatherers'] = 'Farmers', Stonecutters = 'Masons', Engravers = 'Masons',
                 Haulers = 'Haulers', Orderlies = 'Medics', ['Siege operators'] = 'Engineers' }
function appliquer(forcer)
    local L = df.unit_labor
    local wd = df.global.plotinfo.labor_info.work_details
    local anciens = {}   -- nom anglais PGM -> { mode, unités }
    for i = #wd - 1, 0, -1 do
        local d = wd[i]; local cible = REPORT[dfhack.df2utf(d.name)]
        if cible and #d.assigned_units > 0 then
            local a = anciens[cible] or { mode = d.flags.mode, u = {} }; anciens[cible] = a
            for _, id in ipairs(d.assigned_units) do a.u[id] = true end
        end
        wd:erase(i); d:delete()
    end
    local en = anglais()
    for _, g in ipairs(groupes()) do
        local d = df.work_detail:new()
        d.name = dfhack.utf2df(en and g[2] or g[1])
        d.icon = g[3]
        d.flags.mode = df.work_detail_mode.EverybodyDoesThis   -- comme le jeu : passe en « seulement les choisis » dès qu'on affecte quelqu'un
        local a = anciens[g[2]]
        if a then d.flags.mode = a.mode; for id in pairs(a.u) do d.assigned_units:insert('#', id) end end
        for _, l in ipairs(g[4]) do d.allowed_labors[l] = true end
        wd:insert('#', d)
    end
    return true
end

local CLE = 'pgm-metiers'
local DEFAUT = { Miners = 1, Woodcutters = 1, Hunters = 1, Planters = 1, Fishermen = 1, Fisherdwarves = 1, Stonecutters = 1, Engravers = 1,
                 ['Plant gatherers'] = 1, Haulers = 1, Orderlies = 1, ['Siege operators'] = 1 }
local function intacts()   -- groupes du jeu non modifiés, personne d'affecté
    local wd = df.global.plotinfo.labor_info.work_details
    if #wd == 0 then return false end
    for _, d in ipairs(wd) do
        if not DEFAUT[dfhack.df2utf(d.name)] then return false end
    end
    return true
end
local function renommer()
    local en = anglais(); local noms = {}
    for _, g in ipairs(groupes()) do noms[g[2]] = g[1]; noms[g[1]] = g[2] end
    for _, d in ipairs(df.global.plotinfo.labor_info.work_details) do
        local n = dfhack.df2utf(d.name); local autre = noms[n]
        if autre then
            local cible = en and (noms[autre] and (function() for _, g in ipairs(groupes()) do if g[1] == n then return g[2] end end end)()) or nil
            if not en then for _, g in ipairs(groupes()) do if g[2] == n then cible = g[1] end end end
            if cible and cible ~= n then d.name = dfhack.utf2df(cible) end
        end
    end
end
function au_chargement()
    if not dfhack.world.isFortressMode() then return end
    pcall(renommer)
    local etat = dfhack.persistent.getSiteData(CLE, {}) or {}
    if etat.fait then return end
    if intacts() then
        local ok, msg = pcall(appliquer, false)
        print(ok and 'pgm-metiers : 16 groupes de métiers PGM créés' or ('pgm-metiers : ' .. tostring(msg)))
    end
    dfhack.persistent.saveSiteData(CLE, { fait = true })
end


registre.enregistrer({
    id = 'metiers', volet = 'interface',
    nom = { fr = 'Groupes de métiers PGM', en = 'PGM work details' },
    demarrer = function() if dfhack.isMapLoaded() then au_chargement() end end,
    arreter = function() end,
    evenement = function(code) if code == SC_MAP_LOADED then au_chargement() end end,
})
