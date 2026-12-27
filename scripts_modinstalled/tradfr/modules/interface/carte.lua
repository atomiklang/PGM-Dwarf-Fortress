--@module = true
-- TradFr — Carte du monde : noms des lieux, troupes proches, habitants des villes. Affichage seul, rien n'est écrit dans la partie.
-- Quatre boutons au-dessus de « Royaume » ; chaque choix est gardé dans les réglages du joueur.

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')
local L = reqscript('tradfr/modules/interface/carte-logique')

local function T(fr, en) return { fr = fr, en = en } end
local function dit(t) return dfhack.utf2df(t[reglages.langue()] or t.en) end

local MAX_NOMS, PORTEE = 25, 10   -- noms à l'écran ; cases autour du fort où les éclaireurs voient
local BOUTONS = {
    { cle = 'carte_noms', nom = T('Noms', 'Names'), defaut = true },
    { cle = 'carte_troupes', nom = T('Troupes', 'Troops'), defaut = true },
    { cle = 'carte_habitants', nom = T('Habitants', 'People'), defaut = false },
    { cle = 'carte_routes', nom = T('Vos routes', 'Your roads'), defaut = true },
}
local function allume(b) return reglages.lire(b.cle, b.defaut) == true end

-- Données du monde -------------------------------------------------------------------------------------------------
local lieux, sites, troupes, places, routes
function oublier() lieux, sites, troupes, places, routes = nil, nil, nil, nil, nil end

local COULEURS = {
    Ocean = COLOR_LIGHTCYAN, Lake = COLOR_LIGHTCYAN, Mountains = COLOR_WHITE, Forest = COLOR_LIGHTGREEN,
    Glacier = COLOR_WHITE, Tundra = COLOR_WHITE, Desert = COLOR_YELLOW, Swamp = COLOR_YELLOW, Grassland = COLOR_YELLOW, Hills = COLOR_YELLOW,
}
local function nom(n) return dfhack.translation.translateName(n, true) end

local function lire_lieux()
    local w, r = df.global.world.world_data, {}
    local a = L.ancres(w.world_width, w.world_height, function(x, y) return w.region_map[x]:_displace(y).region_id end)
    for id, p in pairs(a) do
        local x = w.regions[id]
        local t = x and nom(x.name) or ''
        if #t > 0 then for i, q in ipairs(p.points) do r[#r + 1] = { texte = t, wx = q.x, wy = q.y, rang = i, poids = p.taille, couleur = COULEURS[df.world_region_type[x.type]] or COLOR_GREY } end end
    end
    for _, x in ipairs(w.rivers) do
        local n = #x.path.x
        if n >= 12 then   -- tous les 4 pas, du milieu vers les bouts ; seules les parties dessinées par le jeu servent
            local t, m = nom(x.name), math.floor(n / 2)
            for i = m % 4, n - 1, 4 do
                r[#r + 1] = { texte = t, wx = x.path.x[i], wy = x.path.y[i], rang = math.abs(i - m), poids = n * 3, couleur = COLOR_CYAN, riviere = true }
            end
        end
    end
    for _, x in ipairs(w.mountain_peaks) do r[#r + 1] = { texte = string.char(30) .. ' ' .. nom(x.name), wx = x.pos.x, wy = x.pos.y, poids = 150, couleur = COLOR_WHITE } end
    return r
end

-- Relation de notre civilisation avec une autre : 'guerre', 'alliee', 'paix', 'nous' ou nil.
local function relation(civ)
    local nous = df.global.plotinfo.civ_id
    if civ == nous then return 'nous' end
    local e = df.historical_entity.find(nous)
    for _, d in ipairs(e and e.relations.diplomacy.state or {}) do
        if d.group_id == civ then
            local D = df.diplomacy_state_type
            if d.relation == D.TotalWar or d.relation == D.Skirmishing then return 'guerre' end
            return d.flags.allies and 'alliee' or 'paix'
        end
    end
end
local TEINTE = { guerre = COLOR_LIGHTRED, alliee = COLOR_LIGHTGREEN, nous = COLOR_LIGHTGREEN, paix = COLOR_WHITE }

local function lire_sites()
    local r, rel = {}, {}
    for _, st in ipairs(df.global.world.world_data.sites) do
        local n = 0
        for _, p in ipairs(st.populace.inhabitants) do n = n + p.count end
        if rel[st.civ_id] == nil then rel[st.civ_id] = relation(st.civ_id) or false end
        r[#r + 1] = { wx = st.pos.x, wy = st.pos.y, tranche = L.tranche(n), couleur = TEINTE[rel[st.civ_id]] or COLOR_GREY }
    end
    return r
end

local BUTS = {
    SITE_INVASION = T('attaque', 'attack'), DIPLOMACY = T('émissaire', 'envoy'), HARASS = T('harcèlement', 'harassment'), PATROL = T('patrouille', 'patrol'),
    CAMP = T('campement', 'camp'), GUARD = T('garde', 'guard'), MOVE_TO_SITE = T('en voyage', 'travelling'),
}
local function lire_troupes()
    local r, pi = {}, df.global.plotinfo
    local fort = df.world_site.find(pi.site_id)
    if not fort then return r end
    for _, a in ipairs(df.global.world.armies.all) do
        local c = df.army_controller.find(a.controller_id)
        if c then
            local x, y = math.floor(a.pos.x / 48), math.floor(a.pos.y / 48)
            local notre, vers_nous = c.entity_id == pi.group_id, c.site_id == pi.site_id
            local pres = math.max(math.abs(x - fort.pos.x), math.abs(y - fort.pos.y)) <= PORTEE
            local but = df.army_controller_goal_type[c.goal]
            local hostile = relation(c.entity_id) == 'guerre' or (vers_nous and (but == 'SITE_INVASION' or but == 'HARASS'))
            if notre or (pres and hostile) then
                local n = #a.members
                for _, q in ipairs(a.squads) do n = n + q.count end
                local e, st = df.historical_entity.find(c.entity_id), df.world_site.find(c.site_id)
                r[#r + 1] = { wx = x, wy = y, notre = notre, vers_nous = vers_nous and not notre, taille = n, but = but,
                    peuple = e and nom(e.name) or '?', cible = st and nom(st.name) or nil }
            end
        end
    end
    return r
end

-- D'une case du monde à une tuile de l'écran --------------------------------------------------------------------------
local function zoom()
    local ok, m = pcall(reqscript, 'gui/worldmap-zoom')
    return ok and m.view or nil
end
local function repere(v)
    local g, z = df.global.gps, zoom()
    local p = g.main_map_port
    if p.dim_x < 1 or p.dim_y < 1 then return end
    local cote = math.ceil(g.screen_pixel_x / p.dim_x)
    local gauche, haut, k = v.region_cent_x - math.floor(p.dim_x / 2), v.region_cent_y - math.floor(p.dim_y / 2), 1
    if z and z.camera and z.camera.zoom > 1 then gauche, haut, k = z.camera:left(), z.camera:top(), z.camera.zoom end
    local tx, ty = math.max(1, math.floor(g.screen_pixel_x / g.dimx)), math.max(1, math.floor(g.screen_pixel_y / g.dimy))
    local g0, h0 = v.region_cent_x - math.floor(p.dim_x / 2), v.region_cent_y - math.floor(p.dim_y / 2)
    return { k = k,
        -- Le jeu dessine-t-il quelque chose là ? couche : screentexpos_site ou screentexpos_river. Un lieu caché reste caché.
        montre = function(couche, wx, wy)
            local c, l = wx - g0, wy - h0
            return c >= 0 and l >= 0 and c < p.dim_x and l < p.dim_y and p[couche][l * p.dim_x + c] ~= 0
        end,
        -- Case du monde sous la souris. Le zoom de carte donne au jeu une souris déjà ramenée à la taille normale.
        souris = function()
            local mx = dfhack.screen.getMousePos()
            if mx then return g0 + math.floor(g.precise_mouse_x / cote), h0 + math.floor(g.precise_mouse_y / cote) end
        end,
        cle = table.concat({ gauche, haut, k, g.dimx, g.dimy }, ':'),
        tuile = function(wx, wy, dx, dy)   -- dx, dy : place dans la case, de 0 à 1
            return math.floor((wx + (dx or 0.5) - gauche) * cote * k / tx), math.floor((wy + (dy or 0.5) - haut) * cote * k / ty)
        end,
        point = function(wx, wy) return (wx + 0.5 - gauche) * cote * k, (wy + 0.5 - haut) * cote * k end, tx = tx, ty = ty, cote = cote * k }
end

local function carte()
    local v = dfhack.gui.getDFViewscreen(true)
    if df.viewscreen_worldst:is_instance(v) and v.view_mode == df.world_view_mode_type.NORMAL and dfhack.isMapLoaded() and dfhack.world.isFortressMode() then return v end
end

-- Dessin ------------------------------------------------------------------------------------------------------------
local places_cle, places_age
local function occupee(x, y)
    local t = dfhack.screen.readTile(x, y)
    return t ~= nil and ((t.ch or 0) ~= 0 and t.ch ~= 32 or (t.tile or 0) ~= 0)
end
-- Coins pris par d'autres fenêtres : zoom de carte, boutons, panneau du jeu en haut à droite
-- (il apparaît dès que la souris est sur la carte : on ne compte jamais dessus, pour que les noms ne sautent pas).
local function reserve(x, y)
    local g = df.global.gps
    return (x < 63 and y < 9) or (x < 50 and y >= g.dimy - 11) or (x >= g.dimx - 21 and y >= g.dimy - 30 - #BOUTONS) or (x >= g.dimx - 59 and y < 32)
end
local vues   -- villes montrées à l'écran, avec leur tuile
local function preparer(r)
    if places and places_cle == r.cle and places_age > 0 then places_age = places_age - 1; return end
    places_cle, places_age = r.cle, 20
    local g, l, villes = df.global.gps, {}, {}
    vues = {}
    for _, s in ipairs(sites) do
        if r.montre('screentexpos_site', s.wx, s.wy) then
            local x, y = r.tuile(s.wx, s.wy)
            if x >= 0 and y >= 0 and x < g.dimx and y < g.dimy then
                if s.tranche and not reserve(x, y) then vues[#vues + 1] = { x = x, y = y, texte = tostring(s.tranche), couleur = s.couleur } end
                local x1, y1 = r.tuile(s.wx, s.wy, 0, 0)
                local x2, y2 = r.tuile(s.wx, s.wy, 0.99, 0.99)
                for ty = y1, y2 do for tx = x1, x2 do villes[ty * g.dimx + tx] = true end end
            end
        end
    end
    if allume(BOUTONS[2]) then
        for _, a in ipairs(troupes) do
            local x, y = r.tuile(a.wx, a.wy)
            for tx = x - 2, x + 2 do villes[y * g.dimx + tx] = true end
        end
    end
    places = {}
    if not allume(BOUTONS[1]) then return end
    lieux = lieux or lire_lieux()
    for _, n in ipairs(lieux) do
        if n.poids * r.k * r.k >= 40 then
            local x, y = r.tuile(n.wx, n.wy)
            if x >= 0 and y >= 0 and x < g.dimx and y < g.dimy and (not n.riviere or r.montre('screentexpos_river', n.wx, n.wy)) then
                l[#l + 1] = { texte = n.texte, x = x, y = y, rang = n.rang, poids = n.poids, couleur = n.couleur }
            end
        end
    end
    places = L.placer(l, g.dimx, g.dimy, function(x, y) return villes[y * g.dimx + x] or reserve(x, y) or occupee(x, y) end, MAX_NOMS)
end
local function dessiner_noms()
    for _, n in ipairs(places) do dfhack.screen.paintString({ fg = n.couleur, bg = COLOR_BLACK }, n.x1, n.y, n.texte) end
end
local function dessiner_habitants()
    for _, s in ipairs(vues) do
        if not occupee(s.x, s.y) then dfhack.screen.paintString({ fg = s.couleur, bg = COLOR_BLACK }, s.x, s.y, s.texte) end
    end
end

local function dessiner_troupes(r)
    local g, sx, sy = df.global.gps, r.souris()
    local dessous
    for _, a in ipairs(troupes) do
        local x, y = r.tuile(a.wx, a.wy)
        if x >= 0 and y >= 0 and x < g.dimx and y < g.dimy and not reserve(x, y) and not occupee(x, y) then
            dfhack.screen.paintString({ fg = COLOR_WHITE, bg = a.notre and COLOR_GREEN or a.vers_nous and COLOR_RED or COLOR_BROWN }, x - 1, y, ' ' .. string.char(2) .. ' ')
            if a.wx == sx and a.wy == sy then dessous = a end
        end
    end
    if not dessous then return end
    local a, lignes = dessous, {}
    lignes[1] = a.notre and dit(T('Votre troupe', 'Your troop')) or a.peuple
    lignes[2] = dit(L.environ(a.taille)) .. (BUTS[a.but] and ', ' .. dit(BUTS[a.but]) or '')
    if a.vers_nous then lignes[3] = dit(T('Vient vers votre fort !', 'Heading for your fort!'))
    elseif a.cible then lignes[3] = dit(T('Destination : ', 'Destination: ')) .. a.cible end
    local n = 0
    for _, s in ipairs(lignes) do n = math.max(n, #s) end
    local x, y = r.tuile(a.wx, a.wy)
    x, y = math.min(x + 2, g.dimx - n - 3), math.min(y + 1, g.dimy - #lignes - 1)
    for i, s in ipairs(lignes) do
        dfhack.screen.paintString({ fg = i == 3 and a.vers_nous and COLOR_LIGHTRED or i == 1 and COLOR_WHITE or COLOR_GREY, bg = COLOR_BLACK }, x, y + i - 1, ' ' .. s .. (' '):rep(n - #s + 1))
    end
end

-- Routes et murailles construites depuis l'écran Royaume : des pavés posés au point près, sans fond et sans cacher les lieux.
local function dessiner_routes(r)
    local g, V, D = df.global.gps, reqscript('tradfr/socle/vitrine'), reqscript('tradfr/socle/dessins')
    local a_poser = {}   -- posés à la fin, pour ne pas se gêner entre eux
    local function poser(px, py, i)
        local x, y = math.floor(px / r.tx), math.floor(py / r.ty)
        if x < 0 or y < 0 or x >= g.dimx or y >= g.dimy or reserve(x, y) then return end
        for a = x, math.floor((px + 7) / r.tx) do for b = y, math.floor((py + 11) / r.ty) do if occupee(a, b) then return end end end   -- jamais à cheval sur un nom
        a_poser[#a_poser + 1] = { px, py, i }
    end
    for _, t in ipairs(routes) do
        local points, i = {}, t.etat == 'faite' and 1 or t.etat == 'chantier' and 2
        for k, c in ipairs(t.cases) do local px, py = r.point(c.x, c.y); points[k] = { px - 4, py - 6 } end   -- coin du pavé
        if i then for _, c in ipairs(L.semer(points, r.tx, r.ty)) do poser(c[1], c[2], i) end end
        for _, m in ipairs(t.murs) do   -- un rempart devant le danger
            local px, py = r.point(m.x, m.y)
            for k = -2, 2 do poser(px + k * r.tx - 4, py - r.cote * 0.8 - 6, m.fait and 3 or 2) end
        end
    end
    for _, c in ipairs(a_poser) do D.poser_au_point(c[1], c[2], V.voie(c[3]), r.tx, r.ty) end
end

local LARGEUR = 19
local function place() return df.global.gps.dimx - LARGEUR - 1, df.global.gps.dimy - 29 - #BOUTONS end   -- au-dessus de « Royaume »
local function dessiner_boutons()
    local V = reqscript('tradfr/socle/vitrine')
    local x, y = place()
    local p = V.sur_jeu(x, y, LARGEUR, #BOUTONS + 2)
    p:cadre(0, 0, LARGEUR, #BOUTONS + 2, 'comptoir')
    for i, b in ipairs(BOUTONS) do
        p:mini_interrupteur(1, i, allume(b))
        p:txt(5, i, V.texte(b.nom), p:dedans(0, i, LARGEUR, 1) and 'or' or allume(b) and 'creme' or 'gris')
    end
end
local function bouton_dessous()
    local mx, my = dfhack.screen.getMousePos()
    local x, y = place()
    if mx and mx >= x and mx < x + LARGEUR then return BOUTONS[my - y] end
end

registre.enregistrer({
    id = 'carte', volet = 'interface',
    nom = { fr = 'Carte du monde : noms, troupes et habitants', en = 'World map: names, troops and people' },
    vues = { 'world' },
    demarrer = function() oublier() end,
    arreter = function() oublier() end,
    evenement = function(code) if code == SC_WORLD_LOADED or code == SC_WORLD_UNLOADED or code == SC_MAP_LOADED then oublier() end end,
    dessiner = function()
        local v = carte()
        if not v then sites, troupes, routes = nil, nil, nil; return end   -- relus à la prochaine ouverture de la carte
        dessiner_boutons()
        -- Le zoom de carte photographie l'interface pour savoir où l'on clique : nos étiquettes ne doivent pas y être.
        local z = zoom()
        if z and (not z.did_render_parent or z.ui_dirty or z.ui_cols ~= df.global.gps.dimx or z.ui_rows ~= df.global.gps.dimy) then return end
        local r = repere(v)
        if not r then return end
        sites, troupes = sites or lire_sites(), troupes or lire_troupes()
        preparer(r)
        dessiner_noms()
        if allume(BOUTONS[4]) then routes = routes or reqscript('tradfr/modules/contenu/routes').tracees(); dessiner_routes(r) end
        if allume(BOUTONS[3]) then dessiner_habitants() end
        if allume(BOUTONS[2]) then dessiner_troupes(r) end
    end,
    clic = function(touches)
        if not touches._MOUSE_L or not carte() then return false end
        local b = bouton_dessous()
        if not b then return false end
        reglages.ecrire(b.cle, not allume(b))
        places = nil
        return true
    end,
})
