--@module = true
-- TradFr — Replanter des arbres : le joueur trace une zone avec l'outil « couper des arbres », un planteur y met des pousses.
-- Ce sont de vraies pousses du jeu, d'une espèce de la région. Bien plantées, elles deviennent des arbres en un an et demi
-- (trois ans dans la nature), en un an avec de la potasse, l'engrais du jeu.
-- Éteint par défaut dans Full Overhaul, où Advanced Orchard s'en charge.

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')
local L = reqscript('tradfr/modules/contenu/arbres-logique')
local Ta = reqscript('tradfr/socle/taches')
local CLE = 'tradfr/arbres'
local ATTENTE = 1500   -- instants laissés à un planteur pour arriver
memoire = {
    lire = function() return dfhack.persistent.getSiteData(CLE) end,
    garder = function(v) dfhack.persistent.saveSiteData(CLE, v) end,
}
local function T(fr, en) return { fr = fr, en = en } end

local E, dernier, faits, nourris   -- plants prévus : { x, y, z, qui, sac, trajet, fait, pas_avant } ; E.engrais, E.doses : potasse voulue, doses déjà ouvertes
function oublier() E, dernier, faits, nourris = nil, nil, 0, 0 end
oublier()
local function charger()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    E = { engrais = false, doses = 0 }
    for _, p in pairs(ok and type(m) == 'table' and m or {}) do
        local x, y, z = tostring(p):match('^(%d+),(%d+),(%d+)$')
        local d = tostring(p):match('^doses (%d+)$')
        if p == 'engrais' then E.engrais = true elseif d then E.doses = tonumber(d) end
        if x then E[#E + 1] = { x = tonumber(x), y = tonumber(y), z = tonumber(z) } end
    end
    table.sort(E, function(a, b) if a.z ~= b.z then return a.z < b.z end if a.y ~= b.y then return a.y < b.y end return a.x < b.x end)
    return E
end
local function garder()
    local v = {}
    for i, p in ipairs(E) do v[i] = p.x .. ',' .. p.y .. ',' .. p.z end
    if E.engrais then v[#v + 1] = 'engrais' end
    if E.doses > 0 then v[#v + 1] = 'doses ' .. E.doses end
    memoire.garder(v)
end
local function lacher(p)
    if p.qui then acces.liberer(p.qui) end
    p.qui, p.sac, p.trajet, p.fait = nil, nil, 0, 0
end

function prevus() return charger() end
function engrais() return charger().engrais end
function regler_engrais(oui) charger().engrais = oui; garder() end
function tracer(a, b)
    local e, voisins = charger(), {}
    for _, p in ipairs(e) do voisins[#voisins + 1] = p end
    for _, p in ipairs(acces.arbres(a, b)) do voisins[#voisins + 1] = p end
    local l = L.zone(a, b, acces.libre, voisins, L.MAX - #e)
    for _, p in ipairs(l) do e[#e + 1] = p end
    if #l > 0 then garder() end
    return #l
end
function effacer(a, b)
    local e, n = charger(), 0
    for i = #e, 1, -1 do
        local p = e[i]
        if p.z == a.z and p.x >= math.min(a.x, b.x) and p.x <= math.max(a.x, b.x) and p.y >= math.min(a.y, b.y) and p.y <= math.max(a.y, b.y) then
            lacher(p); table.remove(e, i); n = n + 1
        end
    end
    if n > 0 then garder() end
    return n
end
-- Module coupé : plus personne n'est retenu, les plants prévus restent notés.
function suspendre() for _, p in ipairs(charger()) do lacher(p) end dernier = nil end

-- Un plant confié à un nain. Rend vrai quand le plant quitte la liste.
local function conduire(p, dt, t, alerte)
    local n = acces.nain(p.qui)
    if not n or not n.tache or n.besoin or alerte then lacher(p); return false end
    local ou = p.sac or p   -- la potasse d'abord, puis la place du plant
    if p.sac and n.x == ou.x and n.y == ou.y and n.z == ou.z then
        if acces.prendre(p.sac.id) then E.doses = E.doses + L.DOSES; garder() end
        p.sac, p.trajet, ou = nil, 0, p
    end
    if n.x ~= ou.x or n.y ~= ou.y or n.z ~= ou.z then
        p.trajet = p.trajet + dt
        if p.trajet > ATTENTE then lacher(p); p.pas_avant = t + 1200 else acces.guider(p.qui, ou.x, ou.y, ou.z) end
        return false
    end
    p.fait = p.fait + dt
    acces.tenir(p.qui)
    if p.fait < L.duree(n.niveau) then return false end
    local qui, nourri = p.qui, E.engrais and E.doses > 0
    lacher(p)
    if acces.planter(p.x, p.y, p.z, nourri) then
        faits = faits + 1; acces.apprendre(qui)
        if nourri then nourris = nourris + 1; E.doses = E.doses - 1 end
    else acces.annoncer('rate') end
    return true
end
function avancer()
    if not acces.pret() then return end
    local e, t = charger(), acces.instant()
    if dernier == t then return end   -- jeu en pause
    if not dernier then acces.fantomes({}) end
    local dt = dernier and math.max(0, math.min(200, t - dernier)) or 0
    dernier = t
    if #e == 0 then return end
    local alerte, occupes, change = acces.alerte(), 0, false
    for i = #e, 1, -1 do
        local p = e[i]
        if not acces.libre(p.x, p.y, p.z) then lacher(p); table.remove(e, i); change = true
        elseif p.qui then
            if conduire(p, dt, t, alerte) then table.remove(e, i); change = true elseif p.qui then occupes = occupes + 1 end
        end
    end
    if change then garder() end
    if #e == 0 then
        if faits > 0 then acces.annoncer('fini', faits, nourris) end
        faits, nourris = 0, 0
        return
    end
    if alerte then return end
    for _, p in ipairs(e) do
        if occupes >= L.EN_MEME_TEMPS then return end
        if not p.qui and (p.pas_avant or 0) <= t then
            local c = L.planteur(acces.candidats(p.x, p.y, p.z))
            if not c then return end
            p.qui, p.trajet, p.fait = c.id, 0, 0
            p.sac = e.engrais and e.doses == 0 and acces.potasse(p.x, p.y, p.z) or nil
            local ou = p.sac or p
            acces.appeler(c.id, ou.x, ou.y, ou.z)
            occupes = occupes + 1
        end
    end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
local TACHE = df and df.job_type and df.job_type.UNUSED_32
if TACHE then Ta.NOMS[TACHE] = T('Plante un arbre', 'Planting a tree') end
function acces.pret() return dfhack.isMapLoaded() and dfhack.world.isFortressMode() and reglages.module_actif('arbres') end
function acces.instant() return df.global.cur_year * 403200 + df.global.cur_year_tick end
acces.alerte = Ta.alerte
function acces.fantomes(connus) Ta.fantomes(TACHE, connus) end
local TERRE = { SOIL = true, GRASS_LIGHT = true, GRASS_DARK = true, ASHES = true, GRASS_DRY = true, GRASS_DEAD = true }
function acces.libre(x, y, z)
    local tt = dfhack.maps.getTileType(x, y, z)
    if not tt then return false end
    local a = df.tiletype.attrs[tt]
    if df.tiletype_shape.attrs[a.shape].basic_shape ~= df.tiletype_shape_basic.Floor or a.shape == df.tiletype_shape.SAPLING or not TERRE[df.tiletype_material[a.material]] then return false end
    local d, o = dfhack.maps.getTileFlags(x, y, z)
    return o.building == 0 and not o.no_grow and not d.hidden and d.outside and not d.subterranean and d.flow_size == 0
end
-- Troncs et pousses autour du rectangle.
function acces.arbres(a, b)
    local r, x1, x2, y1, y2 = {}, math.min(a.x, b.x) - 3, math.max(a.x, b.x) + 3, math.min(a.y, b.y) - 3, math.max(a.y, b.y) + 3
    for _, nom in ipairs({ 'tree_dry', 'tree_wet' }) do
        for _, p in ipairs(df.global.world.plants[nom]) do
            local q = p.pos
            if q.z == a.z and q.x >= x1 and q.x <= x2 and q.y >= y1 and q.y <= y2 then r[#r + 1] = { x = q.x, y = q.y, z = q.z } end
        end
    end
    return r
end
local function niveau(u) return (reqscript('tradfr/modules/contenu/universite').acces.competence(u.id, 'PLANT')) end
function acces.candidats(x, y, z)
    local r, but = {}, xyz2pos(x, y, z)
    for _, u in ipairs(dfhack.units.getCitizens(true)) do
        if u.status.labors.PLANT and dfhack.units.isAdult(u) and dfhack.units.isJobAvailable(u) and not Ta.besoin(u) and dfhack.maps.canWalkBetween(u.pos, but) then
            r[#r + 1] = { id = u.id, niveau = niveau(u), distance = math.max(math.abs(u.pos.x - x), math.abs(u.pos.y - y)) + 3 * math.abs(u.pos.z - z) }
        end
    end
    return r
end
function acces.nain(id)
    local u = df.unit.find(id)
    if not u or dfhack.units.isDead(u) or not dfhack.units.isActive(u) then return nil end
    return { x = u.pos.x, y = u.pos.y, z = u.pos.z, tache = Ta.occupe(u, TACHE), niveau = niveau(u), besoin = Ta.besoin(u) }
end
function acces.appeler(id, x, y, z) Ta.appeler(df.unit.find(id), TACHE, x, y, z) end
function acces.guider(id, x, y, z) Ta.guider(df.unit.find(id), x, y, z) end
function acces.tenir(id) Ta.tenir(df.unit.find(id)) end
function acces.liberer(id) Ta.liberer(df.unit.find(id), TACHE) end
function acces.apprendre(id) reqscript('tradfr/modules/contenu/postes').acces.former(id, 'PLANT', 30) end
-- Espèces possibles ici : celles qui poussent déjà en surface, sinon celles de ce milieu.
local function especes(x, y, z)
    local r, tous = {}, df.global.world.raws.plants.all
    for _, nom in ipairs({ 'tree_dry', 'tree_wet' }) do
        for _, p in ipairs(df.global.world.plants[nom]) do
            local f = tous[p.material].flags
            if not (f.BIOME_SUBTERRANEAN_WATER or f.BIOME_SUBTERRANEAN_CHASM or f.BIOME_SUBTERRANEAN_LAVA) then r[#r + 1] = p.material end
        end
    end
    if #r > 0 then return r end
    local bx, by = dfhack.maps.getTileBiomeRgn(x, y, z)
    local cle = bx and 'BIOME_' .. (df.biome_type[dfhack.maps.getBiomeType(bx, by)] or '')
    for i, p in ipairs(tous) do
        local f = p.flags
        if f.TREE and f.DRY and not (f.GOOD or f.EVIL or f.SAVAGE) and cle and df.plant_raw_flags[cle] and f[cle] then r[#r + 1] = i end
    end
    return r
end
-- Barres de potasse que personne n'utilise.
local function barres()
    local r = {}
    for _, o in ipairs(df.global.world.items.other.BAR) do
        local f = o.flags
        if o:getMaterial() == df.builtin_mats.POTASH and not (f.forbid or f.in_job or f.in_building or f.construction or f.trader or f.garbage_collect or f.removed or f.hidden or f.dump) then r[#r + 1] = o end
    end
    return r
end
function acces.potasses() return #barres() end
function acces.potasse(x, y, z)
    local mieux, d
    for _, o in ipairs(barres()) do
        local a, b, c = dfhack.items.getPosition(o)
        if a and dfhack.maps.canWalkBetween(xyz2pos(a, b, c), xyz2pos(x, y, z)) then
            local e = math.max(math.abs(a - x), math.abs(b - y)) + 3 * math.abs(c - z)
            if not d or e < d then mieux, d = { id = o.id, x = a, y = b, z = c }, e end
        end
    end
    return mieux
end
function acces.prendre(id)
    for _, o in ipairs(barres()) do if o.id == id then return dfhack.items.remove(o) end end
    return false
end
function acces.planter(x, y, z, nourri)
    local l, b, tt = especes(x, y, z), dfhack.maps.getTileBlock(x, y, z), dfhack.maps.getTileType(x, y, z)
    -- La commande « plant » refuse l'herbe sèche ou morte, celle de l'hiver : on lui montre de l'herbe, que la pousse remplace.
    b.tiletype[x % 16][y % 16] = df.tiletype.GrassLightFloor1
    for _ = 1, math.min(6, #l) do   -- au bord de l'eau, toutes les espèces ne conviennent pas
        dfhack.run_command_silent('plant', 'create', tostring(l[math.random(#l)]), ('%d,%d,%d'):format(x, y, z))
        if df.tiletype.attrs[dfhack.maps.getTileType(x, y, z)].shape == df.tiletype_shape.SAPLING then
            local p = dfhack.maps.getPlantAtTile(x, y, z)
            if p then p.grow_counter = L.age(nourri) end
            return true
        end
    end
    b.tiletype[x % 16][y % 16] = tt
    return false
end
local ANNONCES = {
    fini = { fr = 'Plantation finie : %d pousses, dont %e avec engrais. Des arbres dans un an et demi, un an avec engrais.', en = 'Planting finished: %d saplings, %e of them fertilized. Trees in a year and a half, one year if fertilized.', couleur = 10 },
    rate = { fr = 'Aucun arbre ne prend racine ici.', en = 'No tree takes root here.', couleur = 7 },
}
function acces.annoncer(quoi, n, e)
    local a = ANNONCES[quoi]
    dfhack.gui.showAnnouncement(dfhack.utf2df(((a[reglages.langue()] or a.en):gsub('%%d', tostring(n)):gsub('%%e', tostring(e)))), a.couleur, false)
end

-- L'outil : un bouton pendant que l'outil « couper des arbres » du jeu est ouvert, puis deux coins à cliquer ------------------
local LARGEUR, HAUT, PAS = 26, 3, 27
local BOUTONS = { 'planter', 'effacer', 'engrais' }
local TOTAL = PAS * #BOUTONS - 1
local outil, coin, note   -- outil : nil, 'planter' ou 'effacer'
local function coupe_ouverte() return df.global.game.main_interface.main_designation_selected == df.main_designation_type.CHOP end
local function place()
    local r = require('gui').get_interface_rect()
    return r.x1 + math.floor((r.x2 - r.x1 + 1 - TOTAL) / 2), r.y2 - 12
end
local function sous_souris()
    local x, y = dfhack.screen.getMousePos()
    local bx, by = place()
    if not x or y < by or y >= by + HAUT or x < bx or x >= bx + TOTAL then return end
    return (x - bx) % PAS < LARGEUR and BOUTONS[math.floor((x - bx) / PAS) + 1] or nil
end
local sacs, vus_a
local function reserve()   -- compté une fois par seconde
    local t = dfhack.getTickCount()
    if not vus_a or t - vus_a > 1000 or t < vus_a then sacs, vus_a = acces.potasses(), t end
    return sacs
end
local images
local function image(i)
    if images == nil then
        images = false
        local ok, sm = pcall(reqscript, 'script-manager')
        local mod = ok and sm.getModSourcePath and sm.getModSourcePath('tradfr')
        for _, d in ipairs({ dfhack.getDFPath() .. '/tradfr', (mod or dfhack.getDFPath()) .. '/art' }) do
            local f = d .. '/pgm-arbres.png'
            if dfhack.filesystem.isfile(f) then local bon, t = pcall(dfhack.textures.loadTileset, f, 32, 32, true); if bon and #t >= 3 then images = t; break end end
        end
    end
    return images and dfhack.textures.getTexposByHandle(images[i])
end
local function marquer(vue, p, i)
    local e = vue:tileToScreen(xyz2pos(p.x, p.y, p.z))
    if e.x < 0 or e.y < 0 or e.x > vue.width or e.y > vue.height then return end
    dfhack.screen.paintTile({ tile = image(i), ch = 5, fg = i == 3 and COLOR_LIGHTRED or COLOR_LIGHTGREEN }, e.x, e.y, nil, nil, true)
end
local function dessiner()
    if not coupe_ouverte() then outil, coin, note = nil, nil, nil; return end
    local V, vue, z = reqscript('tradfr/socle/vitrine'), require('gui.dwarfmode').Viewport.get(), df.global.window_z
    for _, p in ipairs(prevus()) do if p.z == z then marquer(vue, p, 1) end end
    local souris = outil and dfhack.gui.getMousePos()
    if coin and coin.z ~= z then coin = nil end
    if souris and not sous_souris() then
        local a = coin or souris
        for y = math.min(a.y, souris.y), math.max(a.y, souris.y) do for x = math.min(a.x, souris.x), math.max(a.x, souris.x) do
            if y == a.y or y == souris.y or x == a.x or x == souris.x then marquer(vue, { x = x, y = y, z = z }, outil == 'effacer' and 3 or 2) end
        end end
    end
    local x, y = place()
    local p = V.sur_jeu(x, y - 1, TOTAL, HAUT + 1)
    p:bouton{ x = 0, y = 1, w = LARGEUR, texte = V.texte(T('Replanter des arbres', 'Replant trees')), style = outil == 'planter' and 'vert' or 'bouton' }
    p:bouton{ x = PAS, y = 1, w = LARGEUR, texte = V.texte(T('Effacer les plants', 'Remove planned trees')), style = outil == 'effacer' and 'rouge' or 'bouton' }
    p:bouton{ x = 2 * PAS, y = 1, w = LARGEUR, texte = V.texte(engrais() and T('Engrais : ' .. reserve() .. (reserve() > 1 and ' potasses' or ' potasse'), 'Fertilizer: ' .. reserve() .. ' potash') or T('Engrais : non', 'Fertilizer: off')), style = engrais() and 'vert' or 'bouton' }
    local m = sous_souris() == 'engrais' and T('Arbres en un an au lieu d\'un an et demi. Une potasse pour ' .. L.DOSES .. ' plants.', 'Trees in one year instead of a year and a half. One potash feeds ' .. L.DOSES .. '.')
        or outil and (coin and T('Cliquez le coin opposé.', 'Click the opposite corner.') or note or T('Cliquez un premier coin. Clic droit pour arrêter.', 'Click a first corner. Right-click to stop.'))
        or note or #prevus() > 0 and T(#prevus() .. ' plants prévus', #prevus() .. ' trees planned')
    if m then p:centre(0, 0, TOTAL, V.texte(m), 'creme') end
end
local function clic(touches)
    if not coupe_ouverte() then return false end
    if outil and (touches._MOUSE_R or touches.LEAVESCREEN) then
        if coin then coin = nil else outil, note = nil, nil end
        return true
    end
    if not touches._MOUSE_L then return false end
    local b = sous_souris()
    if b == 'engrais' then
        regler_engrais(not engrais()); vus_a, note = nil, nil
        if engrais() and reserve() == 0 then note = T('Pas de potasse : une cendrerie en fait avec de la cendre.', 'No potash: an ashery makes it from ash.') end
        return true
    end
    if b then outil, coin, note = outil ~= b and b or nil, nil, nil; return true end
    if not outil then return false end
    local p = dfhack.gui.getMousePos()
    if not p then return false end
    if not coin then coin, note = { x = p.x, y = p.y, z = p.z }, nil; return true end
    if outil == 'effacer' then
        local n = effacer(coin, p)
        note = T(n .. ' plants effacés.', n .. ' planned trees removed.')
    else
        local n = tracer(coin, p)
        note = n > 0 and T(n .. ' plants prévus. Un nain qui sait cultiver ira les mettre en terre.', n .. ' trees planned. A dwarf allowed to farm will plant them.')
            or #prevus() >= L.MAX and T(L.MAX .. ' plants au plus : attendez que vos nains avancent.', L.MAX .. ' at most: let your dwarves catch up.')
            or T('Il faut de la terre ou de l\'herbe, dehors, loin des autres arbres.', 'Needs soil or grass, outdoors, away from other trees.')
    end
    coin = nil
    return true
end

registre.enregistrer({
    id = 'arbres', volet = 'contenu',
    nom = T('Replanter des arbres', 'Replant trees'),
    eteint = function() return reqscript('tradfr/modules/contenu/ennemis').pack_full() end,
    demarrer = function() oublier() end,
    arreter = function() if dfhack.isMapLoaded() and dfhack.world.isFortressMode() then suspendre() end end,
    evenement = function(code) if code == SC_MAP_LOADED or code == SC_MAP_UNLOADED then oublier(); outil, coin, note = nil, nil, nil end end,
    vues = { 'dwarfmode' },
    dessiner = function() if acces.pret() then dessiner() end end,
    clic = function(touches) return acces.pret() and clic(touches) or false end,
    tick = function(n) if n % 20 == 0 then avancer() end end,
})
