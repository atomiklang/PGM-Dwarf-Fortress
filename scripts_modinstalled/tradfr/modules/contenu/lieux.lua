--@module = true
-- TradFr — Lieux de la carte du monde utiles aux routes et aux missions : camps de bandits, tanières, villes. Lecture seule.

local ML = reqscript('tradfr/modules/contenu/missions-logique')
function nom(id) local st = df.world_site.find(id); return st and dfhack.df2utf(dfhack.translation.translateName(st.name, true)) or '?' end
local function habitants(st) local n = 0; for _, p in ipairs(st.populace.inhabitants) do n = n + p.count end return n end
-- Les personnages vivants du lieu : chefs de bande, ou la bête de la tanière.
local function vivants(st)
    local r = {}
    for _, id in ipairs(st.populace.nemesis) do
        local x = df.nemesis_record.find(id)
        local h = x and x.figure
        if h and h.died_year < 0 then r[#r + 1] = h end
    end
    return r
end
-- Force d'un camp ou d'une tanière : ennemis présents ; 0 si le lieu est vide.
function force(id)
    local st = df.world_site.find(id)
    if not st then return 0 end
    local l = vivants(st)
    if st.type == df.world_site_type.LairShrine then
        local f = 0
        for _, h in ipairs(l) do
            local c = df.creature_raw.find(h.race)
            local g = c and c.flags
            if c then f = math.max(f, ML.force_bete(c.adultsize, g.HAS_ANY_MEGABEAST or g.HAS_ANY_SEMIMEGABEAST or g.HAS_ANY_TITAN or g.HAS_ANY_NIGHT_CREATURE)) end
        end
        return f
    end
    return math.min(60, #l + habitants(st))
end
function bete(id)
    local st = df.world_site.find(id)
    local h = st and vivants(st)[1]
    local c = h and df.creature_raw.find(h.race)
    return c and dfhack.df2utf(c.name[0]) or nil
end

local function fort() return df.world_site.find(df.global.plotinfo.site_id) end
local function loin(a, b) return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) end
-- Le monde a des centaines de lieux : relus une fois par jour au plus.
local garde, garde_villes
function oublier() garde, garde_villes = nil, nil end
local function menaces_du_jour()
    local j, f = df.global.cur_year * 336 + math.floor(df.global.cur_year_tick / 1200), fort()
    if garde and garde.jour == j and garde.fort == f.id then return garde.liste end
    local r, S = {}, df.world_site_type
    for _, st in ipairs(df.global.world.world_data.sites) do
        local sorte = st.type == S.Camp and 'camp' or st.type == S.LairShrine and 'taniere'
        if sorte then
            local n = force(st.id)
            if n > 0 then r[#r + 1] = { id = st.id, sorte = sorte, nom = nom(st.id), x = st.pos.x, y = st.pos.y, force = n, distance = loin(st.pos, f.pos) } end
        end
    end
    garde = { jour = j, fort = f.id, liste = r }
    return r
end
function menaces() return menaces_du_jour() end
-- Villes habitées par peuple, la plus proche du fort d'abord : { [peuple] = { { id, x, y, habitants, distance } } }.
function villes()
    local r, f, j = {}, fort(), df.global.cur_year * 336 + math.floor(df.global.cur_year_tick / 1200)
    if garde_villes and garde_villes.jour == j and garde_villes.fort == f.id then return garde_villes.liste end
    for _, st in ipairs(df.global.world.world_data.sites) do
        local n = st.civ_id >= 0 and st.id ~= f.id and st.type ~= df.world_site_type.Camp and st.type ~= df.world_site_type.LairShrine and habitants(st) or 0
        if n > 0 then r[st.civ_id] = r[st.civ_id] or {}; table.insert(r[st.civ_id], { id = st.id, x = st.pos.x, y = st.pos.y, habitants = n, distance = loin(st.pos, f.pos) }) end
    end
    for _, l in pairs(r) do table.sort(l, function(a, b) if a.distance ~= b.distance then return a.distance < b.distance end return a.id < b.id end) end
    garde_villes = { jour = j, fort = f.id, liste = r }
    return r
end
