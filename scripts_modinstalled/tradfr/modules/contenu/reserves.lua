--@module = true
-- TradFr — Réserves des villes dans la partie. Seules les villes où PGM a pris quelque chose sont enregistrées ;
-- les autres sont pleines, et se calculent quand on les regarde.

local L = reqscript('tradfr/modules/contenu/reserves-logique')
local CLE = 'tradfr/reserves'
memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}

local E
function oublier() E = nil end
local function etat()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    E = {}
    for id, v in pairs(ok and type(m) == 'table' and type(m.villes) == 'table' and m.villes or {}) do
        if tonumber(id) and type(v) == 'table' and tonumber(v.saison) and type(v.biens) == 'table' then
            local r = {}
            for cle, n in pairs(v.biens) do if L.BIENS[cle] and tonumber(n) then r[cle] = math.floor(tonumber(n)) end end
            E[tonumber(id)] = { saison = math.floor(tonumber(v.saison)), biens = r }
        end
    end
    return E
end
local function garder(id, biens)
    etat()[id] = { saison = acces.saison(), biens = biens }
    local v = {}
    for i, x in pairs(E) do v[tostring(i)] = x end
    memoire.garder({ villes = v })
end

-- { marchandise = quantité } ; nil si la ville n'existe pas.
function de(id)
    local ville = acces.ville(id)
    if not ville then return nil end
    local x, r = etat()[id], {}
    for cle in pairs(ville.biens) do
        local max = L.plafond(cle, ville.habitants, id)
        local n = x and x.biens[cle]
        if max > 0 then r[cle] = n and L.remonter(n, max, acces.saison() - x.saison) or max end
    end
    return r
end
function prendre(id, cle, n)
    local r = de(id)
    if not r or not r[cle] or r[cle] < n then return false end
    r[cle] = r[cle] - n
    garder(id, r)
    return true
end
function rendre(id, cle, n)
    local r = de(id)
    if r and r[cle] then r[cle] = r[cle] + n; garder(id, r) end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
function acces.saison() return df.global.cur_year * 4 + math.floor(df.global.cur_year_tick / 100800) end

local function paires(v) local r = {}; for i, t in ipairs(v.mat_type) do r[#r + 1] = { t, v.mat_index[i] } end; return r end
local function mineraux(v) local r = {}; for _, i in ipairs(v) do r[#r + 1] = { 0, i } end; return r end
local function ensemble(...) local r = {}; for _, l in ipairs({ ... }) do for _, x in ipairs(l) do r[#r + 1] = x end end; return r end
-- Les armures d'un peuple comprennent ses vêtements : seulement ce qui se fait en métal.
local function en_metal(liste, defs)
    local r = {}
    for _, i in ipairs(liste) do if defs[i].props.flags.METAL then r[#r + 1] = i end end
    return r
end
-- Marchandise -> ce que le peuple sait faire : { { sorte d'objet, sous-types ou nil, matières } }.
local SOURCES = {
    bars = function(r) return { { 'BAR', nil, mineraux(r.metals) } } end,
    weapons = function(r) return { { 'WEAPON', r.weapon_type, paires(r.metal.weapon) } } end,
    armour = function(r)
        local D, m = df.global.world.raws.itemdefs, paires(r.metal.armor)
        return { { 'ARMOR', en_metal(r.armor_type, D.armor), m }, { 'HELM', en_metal(r.helm_type, D.helms), m }, { 'SHIELD', r.shield_type, m } }
    end,
    ammunition = function(r) return { { 'AMMO', r.ammo_type, paires(r.metal.ammo_metal) } } end,
    meat = function(r) return { { 'MEAT', nil, paires(r.misc_mat.meat) } } end,
    crops = function(r) return { { 'PLANT', nil, paires(r.plants) } } end,
    cheese = function(r) return { { 'CHEESE', nil, paires(r.misc_mat.cheese) } } end,
    wood = function(r) return { { 'WOOD', nil, paires(r.organic.wood) } } end,
    stone = function(r) return { { 'BOULDER', nil, mineraux(r.stones) } } end,
    leather = function(r) return { { 'SKIN_TANNED', nil, paires(r.organic.leather) } } end,
    cloth = function(r) return { { 'CLOTH', nil, ensemble(paires(r.organic.fiber), paires(r.organic.silk), paires(r.organic.wool)) } } end,
    cut_gems = function(r) return { { 'SMALLGEM', nil, mineraux(r.gems) } } end,
    crafts = function(r)
        local m, l = paires(r.misc_mat.crafts), {}
        for _, s in ipairs({ 'FIGURINE', 'AMULET', 'SCEPTER', 'CROWN', 'RING', 'EARRING', 'BRACELET' }) do l[#l + 1] = { s, nil, m } end
        return l
    end,
}
-- Choix possibles pour cette marchandise, liste vide si ce peuple ne la connaît pas.
local function choix(civ, cle)
    local e, r = df.historical_entity.find(civ), {}
    if not e or not SOURCES[cle] then return r end
    for _, s in ipairs(SOURCES[cle](e.resources)) do
        if #s[3] > 0 and (not s[2] or #s[2] > 0) then r[#r + 1] = s end
    end
    return r
end
function acces.ville(id)
    local st = df.world_site.find(id)
    if not st then return nil end
    local n, biens = 0, {}
    for _, p in ipairs(st.populace.inhabitants) do n = n + p.count end
    for cle in pairs(L.BIENS) do
        local ok, l = pcall(choix, st.civ_id, cle)
        if ok and #l > 0 then biens[cle] = true end
    end
    return { habitants = n, biens = biens }
end

-- Les sous-types viennent du jeu (comptés à partir de 0) ou de notre propre tri (à partir de 1).
function piocher(l, hasard, types)
    local s = l[hasard(#l)]
    local m, sous = s[3][hasard(#s[3])], -1
    if s[2] then
        local k = hasard(#s[2])
        sous = s[2][type(s[2]) == 'table' and k or k - 1]
    end
    return { types[s[1]], sous, m[1], m[2] }
end
-- Une sorte précise de cette marchandise : { sorte, sous-type, matière, rang }, nil si ce peuple ne la connaît pas.
-- hasard(n) rend un entier de 1 à n.
function variete(id, cle, hasard)
    local st = df.world_site.find(id)
    local l = st and choix(st.civ_id, cle) or {}
    if #l == 0 then return nil end
    return piocher(l, hasard, df.item_type)
end
-- Fabrique une marchandise de cette ville. Rend la liste des objets, vide si le jeu refuse.
function fabriquer(porteur, id, cle, v)
    v = v or variete(id, cle, math.random)
    return v and dfhack.items.createItem(porteur, v[1], v[2], v[3], v[4]) or {}
end
