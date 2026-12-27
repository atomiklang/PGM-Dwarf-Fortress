--@module = true
-- PGM — escouades commandées sur la carte, façon jeu de stratégie.
-- Choisir : bouton à droite, touche 1 à 9, ou cadre au clic gauche glissé. Clic droit : aller là, ou attaquer
-- la créature visée. Attaquer, ennemi suivant, tenir, repli, fin de service : barre du bas ou touches.
-- Échap : ne plus rien choisir.
-- Ce sont les ordres du jeu, donnés soldat par soldat ; couper le module n'en efface aucun.

local registre = reqscript('tradfr/socle/registre')
local logique = reqscript('tradfr/modules/interface/escouades-logique')
local reglages = reqscript('tradfr/socle/reglages')

local function tr(fr, en)
    local s = reglages.langue() == 'fr' and fr or en
    return dfhack.utf2df and dfhack.utf2df(s) or s
end

-- ---------- lecture du jeu et ordres ----------
local function vider(ordres)
    for i = #ordres - 1, 0, -1 do local o = ordres[i]; ordres:erase(i); o:delete() end
end

local function escouades_du_jeu()
    local r = {}
    local fort = df.historical_entity.find(df.global.plotinfo.group_id)
    if not fort then return r end
    for _, id in ipairs(fort.squads) do
        local sq = df.squad.find(id)
        if sq then
            local e = { id = id, nom = dfhack.military.getSquadName(id), soldats = {}, total = 0 }
            for i, poste in ipairs(sq.positions) do
                if poste.occupant >= 0 then
                    e.total = e.total + 1
                    local hf = df.historical_figure.find(poste.occupant)
                    local u = hf and df.unit.find(hf.unit_id)
                    if u and dfhack.units.isActive(u) and dfhack.units.isAlive(u) then
                        local ordre = #poste.orders > 0 and poste.orders[0] or #sq.orders > 0 and sq.orders[0] or nil
                        local x, y, z = dfhack.units.getPosition(u)
                        e.soldats[#e.soldats + 1] = { id = u.id, poste = i, pos = { x = x, y = y, z = z },
                            ordre = ordre and df.squad_order_type[ordre:getType()] or nil,
                            but = ordre and df.squad_order_movest:is_instance(ordre)
                                and { x = ordre.pos.x, y = ordre.pos.y, z = ordre.pos.z } or nil,
                            route = ordre and df.squad_order_patrol_routest:is_instance(ordre) and ordre.route_id or nil,
                            cible = ordre and df.squad_order_kill_listst:is_instance(ordre) and #ordre.units > 0 and ordre.units[0] or nil }
                    end
                end
            end
            r[#r + 1] = e
        end
    end
    return r
end

local function poste_de(id)
    local u = df.unit.find(id)
    local sq = u and df.squad.find(u.military.squad_id)
    local i = u and u.military.squad_position or -1
    if sq and i >= 0 and i < #sq.positions then return sq, i end
end

-- Un ordre donné à toute l'escouade est réparti sur ses soldats : ceux qu'on ne commande pas gardent le leur.
local function repartir(sq)
    if #sq.orders == 0 then return end
    for _, poste in ipairs(sq.positions) do
        if poste.occupant >= 0 and #poste.orders == 0 then
            for _, o in ipairs(sq.orders) do poste.orders:insert('#', o:clone()) end
        end
    end
    vider(sq.orders)
end

local function ordre_du_jeu(o)
    local q
    if o.quoi == 'aller' then
        q = df.squad_order_movest:new()
        q.pos.x, q.pos.y, q.pos.z = o.pos.x, o.pos.y, o.pos.z
        q.point_id = -1
    elseif o.quoi == 'patrouille' then
        q = df.squad_order_patrol_routest:new()
        q.route_id = o.route
    else
        q = df.squad_order_kill_listst:new()
        for _, c in ipairs(o.cibles) do
            q.units:insert('#', c.id)
            local u = df.unit.find(c.id)
            if u and u.hist_figure_id >= 0 then q.histfigs:insert('#', u.hist_figure_id) end
        end
        q.title = #o.cibles == 1 and o.cibles[1].titre or tr('Ennemis visibles', 'Visible enemies')
    end
    q.year, q.year_tick = df.global.cur_year, df.global.cur_year_tick
    return q
end

-- Hostile, enragée ou sauvage, et déjà vue par le fort. Jamais marchand, visiteur, prisonnier ni bête du fort.
local function attaquable(u)
    return dfhack.units.isActive(u) and dfhack.units.isAlive(u) and not u.flags1.caged
        and not dfhack.units.isHidden(u) and dfhack.units.isVisible(u)
        and (dfhack.units.isDanger(u) or dfhack.units.isWildlife(u))
end

-- Nom montré au joueur, traduit comme le reste de l'écran si la langue est le français.
local function nom_traduit(u)
    local nom = dfhack.units.getReadableName(u)
    local ok, moteur = pcall(reqscript, 'tradfr/traduction/moteur')
    if not ok or reglages.langue() ~= 'fr' then return nom end
    local enragee = nom:match('^Agitated (.+)$')   -- animaux enragés par nos coupes de bois
    local base = enragee or nom
    local t = moteur.traduire(base)
    if not t or t == base then t = moteur.traduire(base:lower()) end
    if not t or t == base:lower() then return nom end
    return t:sub(1, 1):upper() .. t:sub(2) .. (enragee and tr(' (enragé)', '') or '')
end
local function fiche_cible(u) return { id = u.id, nom = nom_traduit(u), titre = dfhack.units.getReadableName(u) } end

-- À signaler : hostile ou enragée, grand prédateur, ou bête sauvage en plein combat. Pas une biche qui broute.
local function menacante(u)
    if not attaquable(u) then return false end
    if dfhack.units.isDanger(u) then return true end
    local race = df.creature_raw.find(u.race)
    local caste = race and race.caste[u.caste]
    return caste ~= nil and caste.flags.LARGE_PREDATOR or u.opponent.unit_id >= 0
end

local CLE = 'pgm-escouades'
local CAMERA = { 'CURSOR_UP', 'CURSOR_DOWN', 'CURSOR_LEFT', 'CURSOR_RIGHT', 'CURSOR_UP_Z', 'CURSOR_DOWN_Z' }
-- Déplacements qu'on peut corriger sans interrompre un combat, un soin ou un repas.
local AU_REPOS = { SquadStation = true, SeekStation = true, None = true, Wander = true }

-- Rondes : celles du jeu, à notre nom. Les nôtres que plus rien n'utilise sont effacées, jamais celles du joueur.
local NOM_RONDE = 'PGM patrouille '
local function rondes_utilisees()
    local r = {}
    local function noter(o) if df.squad_order_patrol_routest:is_instance(o) then r[o.route_id] = true end end
    for _, sq in ipairs(df.global.world.squads.all) do
        for _, o in ipairs(sq.orders) do noter(o) end
        for _, poste in ipairs(sq.positions) do for _, o in ipairs(poste.orders) do noter(o) end end
        for _, routine in ipairs(sq.schedule.routine) do for _, mois in ipairs(routine.month) do
            for _, o in ipairs(mois.orders) do if o.order then noter(o.order) end end
        end end
    end
    return r
end
local function menage_rondes()
    local W, utiles, retires = df.global.plotinfo.waypoints, rondes_utilisees(), {}
    for i = #W.routes - 1, 0, -1 do
        local x = W.routes[i]
        if x.name:sub(1, #NOM_RONDE) == NOM_RONDE and not utiles[x.id] then
            for _, id in ipairs(x.points) do retires[id] = true end
            W.routes:erase(i); x:delete()
        end
    end
    for _, x in ipairs(W.routes) do for _, id in ipairs(x.points) do retires[id] = nil end end
    for i = #W.points - 1, 0, -1 do
        local x = W.points[i]
        if retires[x.id] then W.points:erase(i); x:delete() end
    end
end
local function patrouiller(ids, points)
    local W = df.global.plotinfo.waypoints
    local route = df.routest:new()
    route.id = W.next_route_id
    W.next_route_id = route.id + 1
    route.name = NOM_RONDE .. route.id
    for _, p in ipairs(points) do
        local x = df.pointst:new()
        x.id, x.tile, x.fg_color, x.bg_color = W.next_point_id, 88, 7, 0
        x.pos.x, x.pos.y, x.pos.z = p.x, p.y, p.z
        W.next_point_id = x.id + 1
        W.points:insert('#', x)
        route.points:insert('#', x.id)
    end
    W.routes:insert('#', route)
    local ordres = {}
    for i, id in ipairs(ids) do ordres[i] = { soldat = id, quoi = 'patrouille', route = route.id } end
    _api.donner(ordres)
    menage_rondes()
end
local function points_de(route)
    local W, r = df.global.plotinfo.waypoints, {}
    for _, x in ipairs(W.routes) do if x.id == route then
        for _, id in ipairs(x.points) do for _, q in ipairs(W.points) do
            if q.id == id then r[#r + 1] = { x = q.pos.x, y = q.pos.y, z = q.pos.z } end
        end end
    end end
    return r
end

local rejeu = false
_api = _api or {
    escouades = escouades_du_jeu,
    patrouiller = patrouiller,
    points_de = points_de,
    souris = function()
        local col, lig = dfhack.screen.getMousePos()
        local g = df.global.gps
        local pos = dfhack.gui.getMousePos()
        if pos then
            local t = math.max(1, math.floor(g.viewport_zoom_factor / 4))   -- place exacte dans la case, pour le cadre
            pos = { x = pos.x, y = pos.y, z = pos.z, fx = pos.x + g.precise_mouse_x % t / t, fy = pos.y + g.precise_mouse_y % t / t }
        end
        return { px = g.precise_mouse_x, py = g.precise_mouse_y, col = col, lig = lig, pos = pos,
            bas = df.global.enabler.mouse_lbut_down ~= 0 }
    end,
    ecran = function() return dfhack.screen.getWindowSize() end,
    majuscule = function() return dfhack.internal.getModifiers().shift end,
    rejouer = function() require('gui').simulateInput(dfhack.gui.getDFViewscreen(true), '_MOUSE_L') end,
    centrer = function(p) dfhack.gui.revealInDwarfmodeMap(xyz2pos(p.x, p.y, p.z), true, true) end,
    -- la créature sous la souris, sinon une voisine immédiate (une bête en marche est difficile à viser)
    cible_sous = function(p)
        local proche
        for _, u in ipairs(df.global.world.units.active) do
            local x, y, z = dfhack.units.getPosition(u)
            if z == p.z and math.abs(x - p.x) <= 1 and math.abs(y - p.y) <= 1 and attaquable(u) then
                if x == p.x and y == p.y then return fiche_cible(u) end
                proche = proche or u
            end
        end
        return proche and fiche_cible(proche) or nil
    end,
    libre = function(c, depart)
        local q = xyz2pos(c.x, c.y, c.z)
        if not dfhack.maps.isValidTilePos(q) then return false end
        local g = dfhack.maps.getWalkableGroup(q)
        return g > 0 and g == dfhack.maps.getWalkableGroup(xyz2pos(depart.x, depart.y, depart.z))
    end,
    donner = function(liste)
        for _, o in ipairs(liste) do
            local sq, i = poste_de(o.soldat)
            if sq then
                repartir(sq)
                vider(sq.positions[i].orders)
                sq.positions[i].orders:insert('#', ordre_du_jeu(o))
            end
        end
    end,
    liberer = function(ids)
        for _, id in ipairs(ids) do
            local sq, i = poste_de(id)
            if sq then repartir(sq); vider(sq.positions[i].orders) end
        end
    end,
    temps = function() return dfhack.getTickCount() end,
    ennemis = function()
        local r = {}
        for _, u in ipairs(df.global.world.units.active) do
            if menacante(u) then
                local x, y, z = dfhack.units.getPosition(u)
                r[#r + 1] = { id = u.id, unite = u, pos = { x = x, y = y, z = z } }
            end
        end
        return r
    end,
    lettres_camera = function()
        local r = {}
        for _, k in ipairs(CAMERA) do
            local t = dfhack.screen.getKeyDisplay(df.interface_key[k])
            if t and #t == 1 then r[t:lower()] = true end
        end
        return r
    end,
    cible_visible = function(id)
        local u = df.unit.find(id)
        if u and attaquable(u) then local x, y, z = dfhack.units.getPosition(u); return { x = x, y = y, z = z } end
    end,
    -- Coins du cadre en cases, au pixel près côté souris.
    cadre_fin = function(a, b)
        local g = df.global.gps
        local t = math.max(1, math.floor(g.viewport_zoom_factor / 4))
        local x, y = df.global.window_x + g.precise_mouse_x / t, df.global.window_y + g.precise_mouse_y / t
        return a.fx or a.x, a.fy or a.y, x, y
    end,
    controle = function() local m = dfhack.internal.getModifiers(); return m.ctrl or m.alt end,
    lire = function() return dfhack.persistent.getSiteData(CLE, {}) end,
    garder = function(m) dfhack.persistent.saveSiteData(CLE, m) end,
    repli_par_defaut = function(id)
        local sq = poste_de(id)
        if sq then
            for _, s in ipairs(sq.rooms) do
                local b = df.building.find(s.building_id)
                if b then return { x = b.centerx, y = b.centery, z = b.z } end
            end
        end
        for _, b in ipairs(df.global.world.buildings.other.ZONE_MEETING_HALL) do
            return { x = b.centerx, y = b.centery, z = b.z }
        end
    end,
    facteur = function() return reqscript('tradfr/modules/interface/vitesse').facteur() end,
    vitesse = function(f) reqscript('tradfr/modules/interface/vitesse').regler(f) end,
    position = function(id)
        local u = df.unit.find(id)
        if u then local x, y, z = dfhack.units.getPosition(u); return { x = x, y = y, z = z } end
    end,
    rappeler = function(id, c)
        local u = df.unit.find(id)
        if not u or u.job.current_job or not AU_REPOS[df.unit_path_goal[u.path.goal]] then return end
        u.path.dest.x, u.path.dest.y, u.path.dest.z = c.x, c.y, c.z
        u.path.goal = df.unit_path_goal.SquadStation
        u.path.path.x:resize(0); u.path.path.y:resize(0); u.path.path.z:resize(0)
    end,
}

-- ---------- état ----------
local liste, choix, geste = {}, {}, logique.Geste()
local note, dernier_bouton, images = nil, nil, 0
local ennemis, vus, cible_montree, lettres = {}, {}, nil, nil
local points     -- patrouille en cours de tracé : cases posées, sinon nil
local memoire   -- gardée dans la partie : { repli = case, tenus = { [soldat] = case } }
local a_rendre = false   -- simple clic à rendre au jeu

local function oublier()
    liste, choix, geste, note, dernier_bouton = {}, {}, logique.Geste(), nil, nil
    a_rendre, points = false, nil
    ennemis, vus, cible_montree, lettres, memoire = {}, {}, nil, nil, nil
end

local function souvenir()
    if not memoire then memoire = _api.lire() or {}; memoire.tenus = memoire.tenus or {} end
    return memoire
end

-- Oublie la place tenue par ces soldats (autre ordre, mort, escouade dissoute).
local function ne_plus_tenir(ids)
    local m, change = souvenir(), false
    for _, id in ipairs(ids) do local k = tostring(id); if m.tenus[k] then m.tenus[k] = nil; change = true end end
    if change then _api.garder(m) end
end

local function relire()
    liste = _api.escouades()
    ennemis = #liste > 0 and _api.ennemis() or {}
    if cible_montree then
        local trouve
        for _, e in ipairs(ennemis) do if e.id == cible_montree.id then trouve = e end end
        if trouve then cible_montree.pos = trouve.pos else cible_montree = nil end
    end
    local vivants = {}
    for _, e in ipairs(liste) do for _, s in ipairs(e.soldats) do vivants[s.id] = true end end
    for id in pairs(choix) do if not vivants[id] then choix[id] = nil end end
    if not next(choix) then points = nil end
end

function choisis()
    local l = {}
    for _, e in ipairs(liste) do for _, s in ipairs(e.soldats) do if choix[s.id] then l[#l + 1] = s.id end end end
    return l
end

function marque() return cible_montree end
function trace() return points end
function message() return note and _api.temps() < note.fin and note.texte or nil end
local function dire(texte) note = { texte = texte, fin = _api.temps() + 3000 } end

-- ---------- place à l'écran ----------
-- Colonne de boutons sous la minicarte, à gauche de l'échelle d'altitude.
local LARG, HAUT = 18, 4
local BARRE_BAS = 5
function boutons()
    local W, H = _api.ecran()
    local r, y = {}, 22   -- sous le bouton PGM
    for i, e in ipairs(liste) do
        if y + HAUT > H - BARRE_BAS then break end
        r[#r + 1] = { x1 = W - 3 - LARG, x2 = W - 4, y1 = y, y2 = y + HAUT - 1, escouade = e, numero = i }
        y = y + HAUT
    end
    return r
end

function nom_affiche(e, numero)
    return e.nom ~= '' and e.nom or tr('Escouade ', 'Squad ') .. numero
end

function bouton_ennemis()
    if #ennemis == 0 or #liste == 0 then return nil end
    local W, H = _api.ecran()
    local l = boutons()
    local y = l[#l] and l[#l].y2 + 1 or 22
    if y + 3 > H - BARRE_BAS then return nil end
    return { x1 = W - 3 - LARG, x2 = W - 4, y1 = y, y2 = y + 2 }
end

-- Barre d'ordres : un bouton par action, sa touche devant.
local function mes_lettres()
    if not lettres then lettres = logique.lettres(_api.lettres_camera()) end
    return lettres
end
local ACTIONS = {
    { 'attaquer', 'Attaquer', 'Attack', 'Attaque l\'ennemi montré, sinon le plus proche - Maj : tous les ennemis visibles',
        'Attack the shown enemy, or the nearest - Shift: all visible enemies' },
    { 'suivant', 'Ennemi suivant', 'Next enemy', 'Montre les ennemis visibles, du plus proche au plus loin', 'Show visible enemies, nearest first' },
    { 'tenir', 'Tenir', 'Hold', 'Chaque soldat garde la case où il se trouve', 'Each soldier keeps the tile they stand on' },
    { 'patrouille', 'Patrouille', 'Patrol', 'Clic gauche : poser un point, puis Entrée : les soldats tournent de point en point',
        'Left-click to set points, then Enter: soldiers walk from point to point' },
    { 'repli', 'Repli', 'Fall back', 'Retour au point de repli - Maj + la touche : poser ce point sous la souris',
        'Return to the rally point - Shift + key: set it under the mouse' },
    { 'fin', 'Fin de service', 'Off duty', 'Efface les ordres : les nains reprennent leur vie', 'Clear orders: dwarves go back to their lives' },
}
local ACTIONS_TRACE = {
    { 'valider', 'Valider', 'Confirm', 'Entrée', 'Enter' }, { 'retirer', 'Retirer', 'Undo', 'Clic droit', 'Right-click' },
    { 'annuler', 'Annuler', 'Cancel', 'Échap', 'Esc' },
}
local VITESSES = { { 'x0,25', 0.25 }, { 'x0,5', 0.5 }, { 'x1', 1 } }
function barre()
    local W, H = _api.ecran()
    local r, x, y = {}, 0, H - BARRE_BAS - 5   -- au-dessus des info-bulles de la barre du jeu
    for _, a in ipairs(points and ACTIONS_TRACE or ACTIONS) do
        local touche = points and tr(a[4], a[5]) or mes_lettres()[a[1]]:upper()
        local texte = touche .. ' ' .. tr(a[2], a[3])
        r[#r + 1] = { cle = a[1], texte = texte, touche = #touche, aide = not points and tr(a[4], a[5]) or nil, x1 = x, x2 = x + #texte - 1, y = y }
        x = x + #texte + 2
    end
    for _, v in ipairs(VITESSES) do
        r[#r + 1] = { cle = v[1], texte = v[1], facteur = v[2], aide = tr('Vitesse du jeu', 'Game speed'), x1 = x, x2 = x + #v[1] - 1, y = y }
        x = x + #v[1] + 1
    end
    local decalage = math.floor((W - (x - 1)) / 2)
    for _, b in ipairs(r) do b.x1, b.x2 = b.x1 + decalage, b.x2 + decalage end
    return r
end

local function dans(b, s) return s.col >= b.x1 and s.col <= b.x2 and s.lig >= (b.y1 or b.y) and s.lig <= (b.y2 or b.y) end

-- La carte, hors des bandeaux, de la minicarte, des alertes et des barres du jeu.
local function sur_carte(s)
    if not s.pos or not s.col then return false end
    local W, H = _api.ecran()
    if s.lig < 5 or s.lig >= H - BARRE_BAS or s.col < 5 or s.col >= W - 3 then return false end
    return not (s.lig < 21 and s.col >= W - 34)
end

-- Le cadre de la barre d'ordres : ni clic ni ordre à travers.
local function sur_barre(s)
    local l = barre()
    return s.lig >= l[1].y - 2 and s.lig <= l[1].y + 1 and s.col >= l[1].x1 - 2 and s.col <= l[#l].x2 + 2
end

-- ---------- actions ----------
local function choisir(soldats, ajouter)
    points = nil
    if not ajouter then choix = {} end
    for _, s in ipairs(soldats) do choix[s.id] = true end
end

local function centrer_sur(e)
    local s = e.soldats[1]
    if s then _api.centrer(s.pos) end
end

local function position_de(id)
    for _, e in ipairs(liste) do for _, s in ipairs(e.soldats) do if s.id == id then return s.pos end end end
end

local function envoyer(pos, texte)
    local ids, ordres = choisis(), {}
    local depart = position_de(ids[1])
    local cases = logique.cases_autour(pos, #ids, function(c) return _api.libre(c, depart) end)
    if #cases == 0 then dire(tr('Endroit inaccessible', 'Cannot reach that place')); return end
    for i, id in ipairs(ids) do ordres[i] = { soldat = id, quoi = 'aller', pos = cases[i] } end
    ne_plus_tenir(ids)
    _api.donner(ordres)
    dire(texte)
    relire()
end

local function nommer(e)
    if not e.nom then
        local f = fiche_cible(e.unite)
        e.nom, e.titre = f.nom, f.titre
    end
    return e
end

local function attaquer(cibles)
    local ids, ordres = choisis(), {}
    for i, id in ipairs(ids) do ordres[i] = { soldat = id, quoi = 'tuer', cible = cibles[1], cibles = cibles } end
    ne_plus_tenir(ids)
    _api.donner(ordres)
    dire(tr('Attaquer : ', 'Attack: ') .. (#cibles == 1 and cibles[1].nom or #cibles .. tr(' ennemis', ' enemies')))
    relire()
end

local function commander(pos)
    local cible = _api.cible_sous(pos)
    if cible then attaquer({ cible }) else envoyer(pos, tr('En route', 'On the way')) end
end

local function point_de_depart()
    local id = choisis()[1]
    if id then return position_de(id) end
    for _, e in ipairs(liste) do if e.soldats[1] then return e.soldats[1].pos end end
    return ennemis[1] and ennemis[1].pos
end

local function montrer_suivant()
    relire()
    local e = #ennemis > 0 and logique.suivant(ennemis, point_de_depart(), vus)
    if not e then dire(tr('Aucun ennemi visible', 'No visible enemy')); return end
    cible_montree = nommer(e)
    _api.centrer(e.pos)
    dire(e.nom .. tr(' à ', ', ') .. logique.distance(e.pos, point_de_depart()) .. tr(' cases', ' tiles away'))
end

local function poser_point(pos)
    local depart = position_de(choisis()[1])
    if not depart then return end
    local c = logique.cases_autour(pos, 1, function(q) return _api.libre(q, depart) end)[1]
    if not c then dire(tr('Endroit inaccessible', 'Cannot reach that place')); return end
    local d = points[#points]
    if d and logique.distance(c, d) == 0 then return end
    points[#points + 1] = { x = c.x, y = c.y, z = c.z }
end

local faire
faire = {
    patrouille = function()
        if points then faire.valider() else points, note = {}, nil end
    end,
    valider = function()
        if #points < 2 then dire(tr('Posez au moins deux points', 'Set at least two points')); return end
        local ids = choisis()
        ne_plus_tenir(ids)
        _api.patrouiller(ids, points)
        points = nil
        dire(tr('En patrouille', 'On patrol'))
        relire()
    end,
    retirer = function() if #points > 0 then points[#points] = nil else points = nil end end,
    annuler = function() points = nil end,
    attaquer = function(maj)
        relire()
        if #ennemis == 0 then dire(tr('Aucun ennemi visible', 'No visible enemy')); return end
        if maj then
            for _, e in ipairs(ennemis) do nommer(e) end
            attaquer(ennemis)
        else
            attaquer({ cible_montree or nommer(logique.suivant(ennemis, point_de_depart(), {})) })
        end
    end,
    suivant = montrer_suivant,
    tenir = function()
        relire()
        local ids, ordres, m = choisis(), {}, souvenir()
        for i, id in ipairs(ids) do
            local p = position_de(id)
            ordres[i] = { soldat = id, quoi = 'aller', pos = p }
            m.tenus[tostring(id)] = { x = p.x, y = p.y, z = p.z }
        end
        _api.garder(m)
        _api.donner(ordres)
        dire(tr('Position tenue', 'Holding position'))
        relire()
    end,
    repli = function(maj)
        if maj then
            local s = _api.souris()
            if not sur_carte(s) then return end
            local m = souvenir()
            m.repli = { x = s.pos.x, y = s.pos.y, z = s.pos.z }
            _api.garder(m)
            dire(tr('Point de repli posé', 'Rally point set'))
            return
        end
        local p = souvenir().repli or _api.repli_par_defaut(choisis()[1])
        if not p then
            local t = mes_lettres().repli:upper()
            dire(tr('Pas de point de repli : Maj+' .. t .. ' pour le poser', 'No rally point: Shift+' .. t .. ' to set it'))
            return
        end
        envoyer(p, tr('Repli', 'Falling back'))
    end,
    fin = function()
        local ids = choisis()
        ne_plus_tenir(ids)
        _api.liberer(ids)
        dire(tr('Fin de service', 'Off duty'))
        relire()
    end,
}

-- Le soldat a-t-il toujours l'ordre donné par « Tenir » ? Un ordre du menu du jeu passe avant.
local function tient(s)
    local c = souvenir().tenus[tostring(s.id)]
    return c and s.ordre == 'MOVE' and s.but and logique.distance(c, s.but) == 0 and c or nil
end

-- Un soldat posté flâne autour de sa case : on y ramène ceux qui la tiennent.
function surveiller()
    for _, e in ipairs(liste) do for _, s in ipairs(e.soldats) do
        local c = tient(s)
        local p = c and _api.position(s.id) or s.pos
        if c and (p.x ~= c.x or p.y ~= c.y or p.z ~= c.z) then _api.rappeler(s.id, c) end
    end end
end

-- Appelé à chaque image : suit le bouton gauche ; relit les escouades de temps en temps.
function suivre(tout_de_suite)
    images = images + 1
    if tout_de_suite or images % 15 == 0 then relire() end
    -- Rendu à l'image suivante : DFHack ignore encore le bouton gauche au moment où il se relâche,
    -- et les boutons des autres modules posés sur la carte ne recevraient pas le clic.
    if a_rendre then
        a_rendre, rejeu = false, true
        local ok, err = pcall(_api.rejouer)
        rejeu = false
        if not ok then error(err, 0) end
    end
    if not geste.actif() then return end
    local s = _api.souris()
    if s.bas then geste.bouge(s.px, s.py, s.pos); return end
    local quoi, a, b = geste.relache()
    if quoi == 'cadre' then
        relire()
        local c, pris = logique.cadre(a, b), {}
        for _, e in ipairs(liste) do for _, x in ipairs(e.soldats) do if logique.dans_cadre(c, x.pos) then pris[#pris + 1] = x end end end
        choisir(pris, _api.majuscule())
    elseif quoi == 'clic' then
        a_rendre = true
    end
end

function clic(touches)
    if rejeu then return false end
    if #liste == 0 then return false end
    if touches._MOUSE_R then
        if geste.actif() then geste.annuler(); return true end
        local s = _api.souris()
        if next(choix) == nil or not sur_carte(s) then return false end
        if sur_barre(s) then return true end
        if points then faire.retirer(); return true end
        commander(s.pos)
        return true
    end
    if touches._MOUSE_L then
        local s = _api.souris()
        if not s.col then return false end
        for _, b in ipairs(boutons()) do
            if dans(b, s) then
                local t = _api.temps()
                if dernier_bouton and dernier_bouton.id == b.escouade.id and t - dernier_bouton.t < 400 then centrer_sur(b.escouade) end
                dernier_bouton = { id = b.escouade.id, t = t }
                choisir(b.escouade.soldats, _api.majuscule())
                return true
            end
        end
        local be = bouton_ennemis()
        if be and dans(be, s) then montrer_suivant(); return true end
        if next(choix) then
            for _, b in ipairs(barre()) do
                if dans(b, s) then
                    if b.facteur then _api.vitesse(b.facteur) else faire[b.cle](_api.majuscule()) end
                    return true
                end
            end
            if sur_barre(s) then return true end
        end
        if not sur_carte(s) then return false end
        if points then poser_point(s.pos); return true end
        geste.appui(s.px, s.py, s.pos)
        return true   -- un simple clic est rendu au jeu quand le bouton est relâché
    end
    if touches.LEAVESCREEN then
        if geste.actif() then geste.annuler(); return true end
        if points then points = nil; return true end
        if next(choix) then choix = {}; return true end
        return false
    end
    if points and touches.SELECT then faire.valider(); return true end
    local code = touches._STRING
    if not code or _api.controle() then return false end
    local n = logique.numero_touche(code)
    if n and liste[n] then choisir(liste[n].soldats); return true end
    if next(choix) and code < 128 then
        local c = string.char(code)
        for action, lettre in pairs(mes_lettres()) do
            if c:lower() == lettre then if action ~= 'patrouille' then points = nil end; faire[action](c ~= lettre); return true end
        end
    end
    return false
end

-- ---------- dessin ----------
local crayons   -- cercle vert, cercle rouge, 16 cases de cadre ; false si l'image manque
local function charger_images()
    if crayons ~= nil then return crayons end
    crayons = false
    local ok, sm = pcall(require, 'script-manager')
    local mod = ok and sm.getModSourcePath and sm.getModSourcePath('tradfr')
    for _, d in ipairs({ dfhack.getDFPath() .. '/tradfr', (mod or dfhack.getDFPath()) .. '/art' }) do
        local f = d .. '/pgm-escouades.png'
        if dfhack.filesystem.isfile(f) then
            local ok2, t = pcall(dfhack.textures.loadTileset, f, 32, 32, true)
            if ok2 and #t >= 18 then crayons = t; break end
        end
    end
    return crayons
end

local function sur_la_carte(vue, pos, image, secours)
    if pos.z ~= df.global.window_z then return end
    local e = vue:tileToScreen(xyz2pos(pos.x, pos.y, pos.z))
    if e.x < 0 or e.y < 0 or e.x > vue.width or e.y > vue.height then return end
    local t = charger_images()
    if t and dfhack.screen.inGraphicsMode() then
        dfhack.screen.paintTile({ tile = dfhack.textures.getTexposByHandle(t[image]), ch = 32 }, e.x, e.y, nil, nil, true)
    else
        dfhack.screen.paintTile({ ch = secours or 'O', fg = image == 2 and COLOR_LIGHTRED or COLOR_LIGHTGREEN, bg = COLOR_BLACK }, e.x, e.y, nil, nil, true)
    end
end

-- Marques dessinées au pixel par pgm-animations, collées aux nains qui glissent. Une par ligne, en cases :
--   C soldat x y style | P x y style | L style id x y id x y (id -1 : point fixe) | R x1 y1 x2 y2 (millièmes de case)
-- style 1 vert, 2 rouge, 3 jaune (patrouille), 4 vert discret, 5 rouge discret, 6 blanc.
local function deplier(pts, etage, style, fermer, lignes)
    for i, a in ipairs(pts) do
        if a.z == etage then lignes[#lignes + 1] = ('P %d %d %d'):format(a.x, a.y, style) end
        local b = pts[i + 1] or fermer and #pts > 2 and pts[1]
        if b and a.z == etage and b.z == etage then
            lignes[#lignes + 1] = ('L %d -1 %d %d -1 %d %d'):format(style, a.x, a.y, b.x, b.y)
        end
    end
end
function marques(etage)
    local l, cibles, routes = {}, {}, {}
    local function ou(id, sinon) return _api.position(id) or sinon end
    for _, e in ipairs(liste) do for _, s in ipairs(e.soldats) do
        if s.cible then cibles[s.cible] = true end
        if choix[s.id] then
            local p = ou(s.id, s.pos)
            if p.z == etage then
                local c = s.cible and _api.position(s.cible)
                if c and c.z == etage then
                    l[#l + 1] = ('L 5 %d %d %d %d %d %d'):format(s.id, p.x, p.y, s.cible, c.x, c.y)
                elseif s.but and s.but.z == etage and logique.distance(p, s.but) > 1 then
                    l[#l + 1] = ('L 4 %d %d %d -1 %d %d'):format(s.id, p.x, p.y, s.but.x, s.but.y)
                end
                l[#l + 1] = ('C %d %d %d 1'):format(s.id, p.x, p.y)
            end
            if s.route then routes[s.route] = true end
        end
    end end
    for id in pairs(routes) do deplier(_api.points_de(id) or {}, etage, 3, true, l) end
    if points then deplier(points, etage, 3, true, l) end
    if cible_montree then cibles[cible_montree.id] = true end
    for id in pairs(cibles) do
        local p = _api.cible_visible(id)
        if p and p.z == etage then l[#l + 1] = ('C %d %d %d 2'):format(id, p.x, p.y) end
    end
    local repli = next(choix) and souvenir().repli
    if repli and repli.z == etage then l[#l + 1] = ('P %d %d 1'):format(repli.x, repli.y) end
    if geste.en_cadre() then
        local a, b = geste.coins()
        local x1, y1, x2, y2 = _api.cadre_fin(a, b)
        -- en millièmes de case : avec une langue à virgule décimale, « %.3f » serait illisible pour le plugin
        local function m(v) return math.floor(v * 1000 + 0.5) end
        l[#l + 1] = ('R %d %d %d %d'):format(m(x1), m(y1), m(x2), m(y2))
    end
    return table.concat(l, '\n')
end

local plugin   -- fonctions de pgm-animations ; false si la version installée ne sait pas dessiner nos marques
local function dessiner_fin()
    if plugin == nil then
        local t = {}
        plugin = pcall(dfhack.open_plugin, t, 'pgm-animations') and t.marques and t or false
    end
    return plugin and plugin.marques(marques(df.global.window_z)) or false
end

local function dessiner_carte()
    if dessiner_fin() then return end   -- sinon : dessin par cases, comme avant
    local vue = require('gui.dwarfmode').Viewport.get()
    local cibles = {}
    for _, e in ipairs(liste) do for _, s in ipairs(e.soldats) do
        local u = choix[s.id] and df.unit.find(s.id)
        if u then
            local x, y, z = dfhack.units.getPosition(u)
            sur_la_carte(vue, { x = x, y = y, z = z }, 1)
        end
        if s.cible then cibles[s.cible] = true end
    end end
    if cible_montree then cibles[cible_montree.id] = true end
    local repli = next(choix) and souvenir().repli
    if repli then sur_la_carte(vue, repli, 18, 'R') end   -- point de repli : un carré
    for _, p in ipairs(points or {}) do sur_la_carte(vue, p, 18, 'X') end
    for id in pairs(cibles) do
        local u = df.unit.find(id)
        if u and attaquable(u) then
            local x, y, z = dfhack.units.getPosition(u)
            sur_la_carte(vue, { x = x, y = y, z = z }, 2)
        end
    end
    if geste.en_cadre() then
        local a, b = geste.coins()
        local c = logique.cadre(a, b)
        c.z = df.global.window_z
        for y = math.max(c.y1, vue.y1), math.min(c.y2, vue.y2) do for x = math.max(c.x1, vue.x1), math.min(c.x2, vue.x2) do
            local bords = (y == c.y1 and 1 or 0) + (x == c.x2 and 2 or 0) + (y == c.y2 and 4 or 0) + (x == c.x1 and 8 or 0)
            sur_la_carte(vue, { x = x, y = y, z = c.z }, 3 + bords, '.')
        end end
    end
end

local ETATS = { MOVE = { 'en place', 'posted' }, KILL_LIST = { 'attaque', 'attacking' }, PATROL_ROUTE = { 'patrouille', 'on patrol' },
    DEFEND_BURROWS = { 'défense', 'defending' }, TRAIN = { 'entraînement', 'training' } }
function etat_de(e)
    for _, s in ipairs(e.soldats) do
        if s.cible or s.ordre == 'KILL_LIST' then return tr('attaque', 'attacking'), COLOR_LIGHTRED end
    end
    for _, s in ipairs(e.soldats) do
        if tient(s) then return tr('tient', 'holding'), COLOR_YELLOW end
    end
    for _, s in ipairs(e.soldats) do
        -- 4 cases : un soldat arrivé flâne autour de son poste.
        if s.but and logique.distance(s.pos, s.but) > 4 then return tr('en route', 'on the way'), COLOR_YELLOW end
    end
    for _, s in ipairs(e.soldats) do
        local t = s.ordre and ETATS[s.ordre]
        if t then return tr(t[1], t[2]), COLOR_YELLOW end
    end
    return tr('au repos', 'at ease'), COLOR_GREY
end

local V = reqscript('tradfr/socle/vitrine')
local TEINTES = { [14] = 'or', [10] = 'vert', [15] = 'creme', [7] = 'gris', [12] = 'rouge', [11] = 'bleu' }   -- couleurs du jeu -> les nôtres
local function encadrer(x1, y1, x2, y2, choisi)   -- cadre posé sur le jeu ; clair sous la souris, orange quand il est choisi
    local p = V.sur_jeu(x1, y1, x2 - x1 + 1, y2 - y1 + 1)
    p:cadre(0, 0, p.w, p.h, choisi and 'fiche_choisie' or p:dedans(0, 0, p.w, p.h) and 'fiche_survol' or 'fiche')
end
local function ecrire(x, y, texte, couleur) V.peintre(x, y, #texte, 1):txt(0, 0, texte, TEINTES[couleur] or 'creme') end

local function peindre_boutons()
    for _, b in ipairs(boutons()) do
        local e, pris = b.escouade, 0
        for _, s in ipairs(e.soldats) do if choix[s.id] then pris = pris + 1 end end
        encadrer(b.x1, b.y1, b.x2, b.y2, pris > 0)
        local x, place = b.x1 + 1, LARG - 2
        ecrire(x, b.y1 + 1, b.numero <= 9 and tostring(b.numero) or ' ', COLOR_YELLOW)
        ecrire(x + 2, b.y1 + 1, nom_affiche(e, b.numero):sub(1, place - 2), pris > 0 and COLOR_LIGHTGREEN or COLOR_WHITE)
        if pris > 0 then ecrire(b.x2 - 1, b.y1 + 1, string.char(17), COLOR_LIGHTGREEN) end   -- flèche : escouade choisie
        local compte = ('%d/%d'):format(#e.soldats, e.total)
        local mot, couleur = etat_de(e)
        ecrire(x, b.y1 + 2, compte, COLOR_WHITE)
        ecrire(x + #compte + 1, b.y1 + 2, mot:sub(1, place - #compte - 1), couleur)
    end
end

local function peindre_ennemis()
    local b = bouton_ennemis()
    if not b then return end
    encadrer(b.x1, b.y1, b.x2, b.y2)
    local t = #ennemis == 1 and tr('1 ennemi', '1 enemy') or #ennemis .. tr(' ennemis', ' enemies')
    ecrire(b.x1 + 1, b.y1 + 1, t, COLOR_LIGHTRED)
    ecrire(b.x2 - 5, b.y1 + 1, tr('voir', 'show'), COLOR_YELLOW)
end

local function peindre_barre()
    local l, n = barre(), #choisis()
    local x1, x2, y = l[1].x1, l[#l].x2, l[1].y
    local s, aide, survol = _api.souris(), nil, nil
    for _, b in ipairs(l) do if s.col and dans(b, s) then aide, survol = b.aide, b end end
    local note_en_cours = message()
    if points then aide = aide or tr('Patrouille : cliquez les points de passage (', 'Patrol: click the waypoints (') .. #points .. ')' end
    aide = note_en_cours or aide or (n == 1 and tr('1 soldat choisi', '1 soldier selected') or tr(n .. ' soldats choisis', n .. ' soldiers selected'))
        .. tr(' - clic droit : aller ou attaquer', ' - right-click: move or attack')
    encadrer(x1 - 2, y - 2, x2 + 2, y + 1)
    ecrire(math.max(x1, x1 + math.floor((x2 - x1 + 1 - #aide) / 2)), y - 1, aide:sub(1, x2 - x1 + 1), note_en_cours and COLOR_YELLOW or COLOR_WHITE)
    local f = _api.facteur()
    for _, b in ipairs(l) do
        ecrire(b.x1, y, b.texte, (b == survol or b.facteur == f) and COLOR_LIGHTGREEN or b.facteur and COLOR_GREY or COLOR_WHITE)
        if not b.facteur then ecrire(b.x1, y, b.texte:sub(1, b.touche), COLOR_YELLOW) end
    end
end

registre.enregistrer({
    id = 'escouades', volet = 'interface',
    nom = { fr = 'Escouades façon jeu de stratégie', en = 'Strategy-game squads' },
    vues = { 'dwarfmode/Default' }, dernier = true,   -- la carte après les panneaux des autres modules
    demarrer = function() oublier(); if dfhack.isMapLoaded == nil or dfhack.isMapLoaded() then relire() end end,
    arreter = oublier,
    evenement = function(code)
        if code == SC_MAP_UNLOADED or code == SC_WORLD_UNLOADED or code == SC_MAP_LOADED then oublier() end
    end,
    dessiner = function()
        suivre()
        if #liste == 0 then return end
        dessiner_carte()
        peindre_boutons()
        peindre_ennemis()
        if next(choix) then peindre_barre() end
    end,
    tick = function() if #liste > 0 and not df.global.pause_state then surveiller() end end, intervalle = 10,
    clic = clic,
})
