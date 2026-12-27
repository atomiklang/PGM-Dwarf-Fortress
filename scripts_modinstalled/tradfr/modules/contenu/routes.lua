--@module = true
-- TradFr — Routes et murailles payées par le fort, entre lui et une ville. Elles servent aux convois de PGM : trajet deux fois
-- plus court, attaques plus rares. Elles appartiennent à PGM et sont dessinées sur la carte : rien n'est ajouté au monde du jeu.
-- Appelé une fois par jour par le module Royaume.

local L = reqscript('tradfr/modules/contenu/routes-logique')
local N = reqscript('tradfr/modules/contenu/nouvelles')
local CLE = 'tradfr/routes'
memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}

local E
function oublier() E = nil; if acces.oublier then acces.oublier() end end
local function entier(x) x = tonumber(x); return x and math.floor(x) end
local function etat()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    m = ok and type(m) == 'table' and m or {}
    E = { an = entier(m.an), routes = {} }
    for id, r in pairs(type(m.routes) == 'table' and m.routes or {}) do
        if entier(id) and type(r) == 'table' then
            local x = { fini = entier(r.fini), dite = r.dite == true, sursis = entier(r.sursis), murs = {} }
            for d, j in pairs(type(r.murs) == 'table' and r.murs or {}) do if entier(d) and entier(j) then x.murs[entier(d)] = entier(j) end end
            if x.fini or next(x.murs) then E.routes[entier(id)] = x end
        end
    end
    return E
end
local function garder()
    local t = {}
    for id, r in pairs(E.routes) do
        local m = {}
        for d, j in pairs(r.murs) do m[tostring(d)] = j end
        t[tostring(id)] = { fini = r.fini, dite = r.dite, sursis = r.sursis, murs = m }
    end
    memoire.garder({ an = E.an, routes = t })
end
local function debout(r, j) local m, n = {}, 0; for d, f in pairs(r and r.murs or {}) do if f <= j then m[d] = true; n = n + 1 end end return m, n end

-- Tout ce qu'il faut savoir sur le trajet vers une ville ; nil si elle n'existe pas.
function de(id)
    local v = acces.ville(id)
    if not v then return nil end
    local r, j = etat().routes[id], acces.date()
    local route = L.chemin(v.fort, v.ici)
    local dangers = L.dangers(route, acces.lieux(), id)
    local faite = r ~= nil and r.fini ~= nil and r.fini <= j
    local murs, n = debout(r, j)
    for _, d in ipairs(dangers) do
        local f = r and r.murs[d.id]
        d.mur = f and (f <= j and 'fait' or 'chantier') or nil
        d.reste = f and math.max(0, f - j) or nil
    end
    local t = L.selon(L.travaux(v.distance), acces.droits())
    return { id = id, nom = v.nom, distance = v.distance, dangers = dangers, etat = faite and 'faite' or r and r.fini and 'chantier' or 'aucune', reste = r and r.fini and math.max(0, r.fini - j) or nil,
        jours = L.trajet(v.distance, faite), risque = L.risque(dangers, faite, murs), sursis = r ~= nil and r.sursis ~= nil,
        apres = { jours = L.trajet(v.distance, true), risque = L.risque(dangers, true, murs) }, pierres = t.pierres, chantier = t.jours, entretien = (faite or r and r.fini) and L.entretien(v.distance, n) or n * 3 }
end
-- Un convoi part de cette ville (ou y va) : jours de voyage, objets qu'il perdra en route.
function depart(id, distance, objets)
    local x = de(id)
    if not x then return L.trajet(distance), 0 end
    return x.jours, L.pertes(objets, x.risque, acces.hasard)
end
-- Les routes à dessiner : { { cases, faite, murs = { { x, y, fait } } } }.
function tracees()
    local r = {}
    for id in pairs(etat().routes) do
        local x, v = de(id), acces.ville(id)
        if x then
            local t = { cases = L.chemin(v.fort, v.ici), etat = x.etat, murs = {} }
            for _, d in ipairs(x.dangers) do if d.mur then local c = t.cases[d.case]; t.murs[#t.murs + 1] = { x = c.x, y = c.y, fait = d.mur == 'fait' } end end
            r[#r + 1] = t
        end
    end
    return r
end

local function T(fr, en) return { fr = fr, en = en } end
local ANNONCES = {
    faite = { fr = 'La route vers %s est finie : trajets deux fois plus courts, attaques deux fois plus rares.', en = 'The road to %s is finished: trips take half the time, attacks are half as likely.', couleur = 10 },
    sursis = { fr = 'Il manque de la pierre pour entretenir la route de %s : %d à trouver avant la fin de la saison, sinon elle sera perdue.', en = 'There is not enough stone to maintain the road to %s: find %d before the season ends, or it will be lost.', couleur = 14, grave = true },
    perdue = { fr = 'Faute d\'entretien, la route vers %s n\'est plus qu\'un chemin.', en = 'For want of upkeep, the road to %s is a mere track again.', couleur = 12 },
}
local function dire(quoi, nom, n)
    local a = ANNONCES[quoi]
    N.publier('convois', (a[acces.langue()] or a.en):gsub('%%[sd]', function(x) return x == '%s' and nom or tostring(n) end), a.couleur, a.grave)
end
local function ouvrir(id) local e = etat(); e.routes[id] = e.routes[id] or { murs = {}, dite = false }; return e.routes[id] end
-- Travaux en cours, toutes routes confondues, et ce que coûte une muraille aujourd'hui.
function chantiers()
    local n, j = 0, acces.date()
    for _, r in pairs(etat().routes) do
        if r.fini and r.fini > j then n = n + 1 end
        for _, f in pairs(r.murs) do if f > j then n = n + 1 end end
    end
    return n
end
function muraille() return L.selon(L.MUR, acces.droits()) end
-- Pourquoi ces travaux sont impossibles ({ fr, en }), nil sinon. distance : pour une route seulement.
function empeche(distance)
    local d, n = acces.droits(), chantiers()
    if d.chantiers == 0 then return acces.pourquoi(1) end
    if distance and distance > d.distance then return acces.pourquoi(d.distance == 0 and distance <= 12 and 2 or 3) end
    if n >= d.chantiers then return n < 3 and acces.pourquoi(n + 2) or T('Trop de chantiers à la fois : attendez-en un.', 'Too many works at once: wait for one.') end
end
local MANQUE = T('Il n\'y a pas assez de pierre libre au fort.', 'There is not enough free stone at the fort.')

function construire(id)
    local x = de(id)
    if not x or x.etat ~= 'aucune' then return false, T('Cette route existe déjà.', 'This road already exists.') end
    local non = empeche(x.distance)
    if non then return false, non end
    if not acces.prendre(x.pierres) then return false, MANQUE end
    acces.apprendre()
    local r = ouvrir(id)
    r.fini, r.dite, r.sursis = acces.date() + x.chantier, false, nil
    garder()
    return true, T('Le chantier commence : ' .. x.chantier .. ' jours.', 'Work begins: ' .. x.chantier .. ' days.')
end
function murer(id, danger)
    local x, bon = de(id)
    for _, d in ipairs(x and x.dangers or {}) do if d.id == danger and not d.mur then bon = true end end
    if not bon then return false, T('Ce passage est déjà gardé.', 'This passage is already guarded.') end
    local non, mur = empeche(), muraille()
    if non then return false, non end
    if not acces.prendre(mur.pierres) then return false, MANQUE end
    acces.apprendre()
    ouvrir(id).murs[danger] = acces.date() + mur.jours
    garder()
    return true, T('La muraille sera debout dans ' .. mur.jours .. ' jours.', 'The wall will stand in ' .. mur.jours .. ' days.')
end

function jour()
    local e, j, s, an = etat(), acces.date()
    local change = e.an ~= an
    local nouvel_an = e.an ~= nil and change
    e.an = an
    local ids = {}
    for id in pairs(e.routes) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local r, x = e.routes[id], de(id)
        if not x then e.routes[id] = nil; change = true
        else
            if r.fini and r.fini <= j and not r.dite then r.dite, change = true, true; dire('faite', x.nom) end
            if nouvel_an and x.entretien > 0 and not r.sursis and not acces.prendre(x.entretien) then
                r.sursis, change = s, true
                dire('sursis', x.nom, x.entretien)
            elseif r.sursis and acces.prendre(x.entretien) then r.sursis, change = nil, true
            elseif r.sursis and s > r.sursis then e.routes[id] = nil; change = true; dire('perdue', x.nom) end
        end
    end
    if change then garder() end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
local function postes() return reqscript('tradfr/modules/contenu/postes') end
function acces.droits() return (postes().droits('travaux')) end
function acces.pourquoi(rang) return postes().pourquoi('travaux', rang) end
function acces.apprendre() postes().apprendre('travaux') end
function acces.langue() return reqscript('tradfr/socle/reglages').langue() end
function acces.hasard() return math.random() end
function acces.date()
    local t, an = df.global.cur_year_tick, df.global.cur_year
    return an * 336 + math.floor(t / 1200), an * 4 + math.floor(t / 100800), an
end
local function nom(x) return dfhack.df2utf(dfhack.translation.translateName(x.name, true)) end
function acces.ville(id)
    local st, fort = df.world_site.find(id), df.world_site.find(df.global.plotinfo.site_id)
    if not st or not fort then return nil end
    local a, b = { x = fort.pos.x, y = fort.pos.y }, { x = st.pos.x, y = st.pos.y }
    return { nom = nom(st), fort = a, ici = b, distance = math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) }
end
-- Camps, tanières et villes de peuples en guerre contre nous. Relus une fois par jour : l'écran les demande pour chaque trajet.
local vus
function acces.lieux()
    local X, j = reqscript('tradfr/modules/contenu/lieux'), acces.date()
    if vus and vus.jour == j then return vus.liste end
    local r, v = {}, X.villes()
    for _, d in ipairs(X.menaces()) do r[#r + 1] = d end
    for civ, c in pairs(reqscript('tradfr/modules/contenu/royaume').acces.monde().civs) do
        if c.etat == 'guerre' then for _, st in ipairs(v[civ] or {}) do r[#r + 1] = { id = st.id, sorte = 'ennemi', nom = X.nom(st.id), x = st.x, y = st.y } end end
    end
    vus = { jour = j, liste = r }
    return r
end
function acces.oublier() vus = nil end
-- Pierres et blocs de pierre libres. Jamais les minerais ni les pierres que le joueur garde pour un autre usage.
local function libres(assez)
    local r, eco, F = {}, df.global.plotinfo.economic_stone, df.global.world.items.other
    for _, l in ipairs({ F.BLOCKS, F.BOULDER }) do
        for _, o in ipairs(l) do
            if assez and #r >= assez then return r end
            local f = o.flags
            if o.mat_type == 0 and not (f.forbid or f.in_job or f.in_building or f.construction or f.trader or f.artifact or f.garbage_collect or f.removed or f.hidden or f.dump)
                and (o.mat_index >= #eco or eco[o.mat_index] == 0)   -- 0 ou 1, jamais vrai ou faux
                and df.inorganic_raw.find(o.mat_index).material.flags.IS_STONE then r[#r + 1] = o end
        end
    end
    return r
end
function acces.pierres() return #libres() end
function acces.prendre(n)
    local l = libres(n)
    if #l < n then return false end
    for i = 1, n do dfhack.items.remove(l[i]) end
    return true
end
