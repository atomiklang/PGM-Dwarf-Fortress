--@module = true
-- TradFr — Université : jusqu'à cinq nains étudient un métier dans le bâtiment PGM_UNIVERSITY.
-- Chaque élève reçoit une tâche sans atelier, tenue sur sa case (une tâche d'atelier les mettrait tous au même endroit).
-- Les places sont gardées avec le fort ; l'expérience est écrite directement dans la compétence du nain.

local registre = reqscript('tradfr/socle/registre')
local L = reqscript('tradfr/modules/contenu/universite-logique')
local Ta = reqscript('tradfr/socle/taches')
local CLE = 'tradfr/universite'
CODE = 'PGM_UNIVERSITY'
local ATTENTE = 1000   -- instants laissés à un élève pour arriver avant de renoncer pour la journée
local PATIENCE = 300   -- instants laissés à un pêcheur ou un chasseur : ils enchaînent sans jamais être libres
memoire = {
    lire = function() return dfhack.persistent.getSiteData(CLE) end,
    garder = function(v) dfhack.persistent.saveSiteData(CLE, v) end,
}

local E          -- id du bâtiment -> { [1..5] = { u = nain, m = métier, r = reste d'expérience } }
local suivi      -- état du moment, jamais enregistré : 'bâtiment/place' -> { etat, trajet, bloque }
local dernier
function oublier() E, suivi, dernier = nil, {}, nil end
oublier()

local function charger()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    E = {}
    for id, l in pairs(ok and type(m) == 'table' and m or {}) do
        if tonumber(id) and type(l) == 'table' then
            local p = {}
            for n, x in pairs(l) do
                n = tonumber(n)
                if n and L.PLACES[n] and type(x) == 'table' and tonumber(x.u) and L.METIERS[x.m] then p[n] = { u = tonumber(x.u), m = x.m, r = 0 } end
            end
            if next(p) then E[tonumber(id)] = p end
        end
    end
    return E
end
-- Que des entiers : sous un système français, DFHack écrit « 0,5 » et la donnée devient illisible. Le reste d'expérience se perd, tant pis.
local function garder()
    local v = {}
    for id, l in pairs(E) do
        if next(l) then
            v[tostring(id)] = {}
            for n, x in pairs(l) do v[tostring(id)][tostring(n)] = { u = x.u, m = x.m } end
        end
    end
    memoire.garder(v)
end
local function memo(id, n)
    local k = id .. '/' .. n
    suivi[k] = suivi[k] or { trajet = 0 }
    return suivi[k]
end

function places(id) return charger()[id] or {} end
function etat(id, n) return memo(id, n).etat or 'en_chemin' end
function ou_est(unite)
    for id, l in pairs(charger()) do for n, x in pairs(l) do if x.u == unite then return id, n end end end
end
local function peut_apprendre(unite, metier) return L.METIERS[metier] ~= nil and (acces.competence(unite, metier)) < L.MAX end
function placer(id, n, unite, metier)
    if not acces.universites()[id] or not L.PLACES[n] or ou_est(unite) or places(id)[n] or not peut_apprendre(unite, metier) then return false end
    E[id] = E[id] or {}
    E[id][n] = { u = unite, m = metier, r = 0 }
    suivi[id .. '/' .. n] = nil
    garder()
    return true
end
function changer(id, n, metier)
    local x = places(id)[n]
    if not x or not peut_apprendre(x.u, metier) then return false end
    x.m, x.r = metier, 0
    garder()
    return true
end
function retirer(id, n)
    local x = places(id)[n]
    if not x then return end
    acces.liberer(x.u)
    E[id][n], suivi[id .. '/' .. n] = nil, nil
    if not next(E[id]) then E[id] = nil end
    garder()
end
-- Module coupé : plus personne n'est retenu, les places restent enregistrées.
function suspendre()
    for _, l in pairs(charger()) do for _, x in pairs(l) do acces.liberer(x.u) end end
    suivi, dernier = {}, nil
end

local function conduire(id, n, x, b, dt, alerte, jour)
    local e, s = acces.eleve(x.u), memo(id, n)
    if not e then
        local nom = x.nom
        retirer(id, n)
        return acces.annoncer('parti', nom, x.m)
    end
    x.nom = e.nom
    if e.absent then s.etat = 'absent'; return end
    local niveau, exp = acces.competence(x.u, x.m)
    if niveau >= L.MAX then
        retirer(id, n)
        return acces.annoncer('fini', e.nom, x.m)
    end
    local cx, cy, cz = b.x + L.PLACES[n].x, b.y + L.PLACES[n].y, b.z
    if s.bloque and s.bloque ~= jour then s.bloque = nil end
    local place = e.x == cx and e.y == cy and e.z == cz
    local cours = L.jour_de_cours(jour)
    if cours and not s.bloque and not e.tache and e.disponible and not acces.chemin(x.u, cx, cy, cz) then s.bloque = jour end
    if e.tache and not place then
        s.trajet = s.trajet + dt
        if s.trajet > ATTENTE then s.bloque = jour end
    else s.trajet = 0 end
    if cours and not e.tache and not e.disponible and s.etat == 'occupe' then s.attend = (s.attend or 0) + dt else s.attend = 0 end
    if s.attend > PATIENCE and e.pause_facile and not (alerte or e.service or e.besoin) then acces.interrompre(x.u); e.disponible = true end
    local action
    action, s.etat = L.decision{ cours = cours, alerte = alerte, service = e.service, besoin = e.besoin, bloque = s.bloque ~= nil or b.ferme,
        disponible = e.disponible, tache = e.tache, sur_place = place }
    if action == 'appeler' then acces.appeler(x.u, cx, cy, cz)
    elseif action == 'guider' then acces.guider(x.u, cx, cy, cz)
    elseif action == 'liberer' then acces.liberer(x.u); s.trajet = 0
    elseif action == 'tenir' then
        acces.tenir(x.u)
        x.r = x.r + dt * L.PAR_INSTANT
        local gain = math.floor(x.r)
        if gain > 0 then
            x.r = x.r - gain
            acces.former(x.u, x.m, L.gagner(niveau, exp, gain))
        end
    end
end

function avancer()
    if not acces.pret() then return end
    local e, t = charger(), acces.instant()
    if dernier == t then return end   -- jeu en pause
    local dt = dernier and math.max(0, math.min(200, t - dernier)) or 0
    if not dernier then
        local connus = {}
        for _, l in pairs(e) do for _, x in pairs(l) do connus[x.u] = true end end
        acces.fantomes(connus)
    end
    dernier = t
    if not next(e) then return end
    local bats, alerte, jour = acces.universites(), acces.alerte(), math.floor(t / 1200)
    local travail = {}
    for id, l in pairs(e) do for n, x in pairs(l) do travail[#travail + 1] = { id, n, x } end end
    for _, w in ipairs(travail) do
        local b = bats[w[1]]
        if b then conduire(w[1], w[2], w[3], b, dt, alerte, jour) else retirer(w[1], w[2]) end
    end
end
-- Aux autres images : un élève qui attend est pris dès que son travail se termine (sinon le jeu lui en redonne un aussitôt),
-- et si le jeu tourne très vite, on repasse avant que la tâche des élèves n'expire.
function guetter()
    if not dernier or not acces.pret() then return end
    if acces.instant() - dernier >= 50 then return avancer() end
    for id, l in pairs(charger()) do for n, x in pairs(l) do
        if etat(id, n) == 'occupe' and acces.libre(x.u) then return avancer() end
    end end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
local TACHE = df and df.job_type and df.job_type.UNUSED_31
function acces.pret() return dfhack.isMapLoaded() and dfhack.world.isFortressMode() end
function acces.instant() return df.global.cur_year * 403200 + df.global.cur_year_tick end
local function modele()
    for _, d in ipairs(df.global.world.raws.buildings.workshops) do if d.code == CODE then return d.id end end
end
function est_universite(b)
    return b and b:getType() == df.building_type.Workshop and b:getSubtype() == df.workshop_type.Custom and b:getCustomType() == modele()
        and b:getBuildStage() == b:getMaxBuildStage()
end
function acces.universites()
    local r = {}
    if not modele() then return r end
    for _, b in ipairs(df.global.world.buildings.other.WORKSHOP_CUSTOM) do
        if est_universite(b) then
            local ferme = false
            for _, j in ipairs(b.jobs) do if j.job_type == df.job_type.DestroyBuilding then ferme = true end end
            r[b.id] = { x = b.x1, y = b.y1, z = b.z, ferme = ferme }
        end
    end
    return r
end
acces.alerte = Ta.alerte
local function etudie(u) return Ta.occupe(u, TACHE) end
local function nom_de(u) return dfhack.df2utf(dfhack.translation.translateName(dfhack.units.getVisibleName(u))) end
local besoin = Ta.besoin
-- Tâches qu'on peut couper sans rien perdre.
local FACILES = { Fish = true, Hunt = true, HuntVermin = true, CatchLiveFish = true, CatchLiveLandAnimal = true, Clean = true }
function acces.eleve(id)
    local u = df.unit.find(id)
    if not u or dfhack.units.isDead(u) then return nil end
    if not dfhack.units.isActive(u) then return { nom = nom_de(u), absent = true } end   -- en mission
    if not dfhack.units.isFortControlled(u) then return nil end
    local esc = u.military.squad_id ~= -1 and df.squad.find(u.military.squad_id)
    return { nom = nom_de(u), tache = etudie(u), pause_facile = u.job.current_job ~= nil and FACILES[df.job_type[u.job.current_job.job_type]] or false, disponible = dfhack.units.isJobAvailable(u), besoin = besoin(u),
        service = esc and (#esc.orders > 0 or esc.activity ~= -1) or false, x = u.pos.x, y = u.pos.y, z = u.pos.z }
end
function acces.interrompre(id) local u = df.unit.find(id); if u.job.current_job then dfhack.job.removeJob(u.job.current_job) end end
function acces.libre(id) local u = df.unit.find(id); return u and dfhack.units.isJobAvailable(u) or false end
function acces.chemin(id, x, y, z) local u = df.unit.find(id); return dfhack.maps.canWalkBetween(u.pos, xyz2pos(x, y, z)) end
function acces.appeler(id, x, y, z) Ta.appeler(df.unit.find(id), TACHE, x, y, z) end
function acces.guider(id, x, y, z) Ta.guider(df.unit.find(id), x, y, z) end
function acces.tenir(id) Ta.tenir(df.unit.find(id)) end
function acces.liberer(id) Ta.liberer(df.unit.find(id), TACHE) end
function acces.fantomes(connus) Ta.fantomes(TACHE, connus) end
function acces.competence(id, metier)
    local u = df.unit.find(id)
    local s = u and u.status.current_soul
    if not s then return 0, 0 end
    for _, c in ipairs(s.skills) do if c.id == df.job_skill[metier] then return c.rating, c.experience end end
    return 0, 0
end
function acces.former(id, metier, niveau, exp)
    local s = df.unit.find(id).status.current_soul
    if not s then return end
    local num = df.job_skill[metier]
    for _, c in ipairs(s.skills) do if c.id == num then c.rating, c.experience = niveau, exp; return end end
    require('utils').insert_or_update(s.skills, { new = true, id = num, rating = niveau, experience = exp }, 'id')
end
-- Habitants adultes et leur meilleur métier enseigné : { { id, nom, metier, niveau } }, par nom.
function acces.candidats()
    local r, connus = {}, {}
    for m in pairs(L.METIERS) do connus[df.job_skill[m]] = m end
    for _, u in ipairs(dfhack.units.getCitizens(true)) do
        if dfhack.units.isAdult(u) and u.status.current_soul then
            local c = { id = u.id, nom = nom_de(u), niveau = 0 }
            for _, s in ipairs(u.status.current_soul.skills) do
                local m = connus[s.id]
                if m and s.rating > c.niveau then c.metier, c.niveau = m, s.rating end
            end
            r[#r + 1] = c
        end
    end
    table.sort(r, function(a, b) return a.nom < b.nom end)
    return r
end
ANNONCES = {
    fini = { fr = '%s a fini ses études (%m). Une place est libre à l\'université.', en = '%s has finished studying (%m). A university place is free.', couleur = 10 },
    parti = { fr = '%s ne reviendra pas à l\'université. Une place est libre.', en = '%s will not return to the university. A place is free.', couleur = 7 },
}
local function langue() return reqscript('tradfr/socle/reglages').langue() end
function acces.annoncer(quoi, nom, metier)
    local t, m = ANNONCES[quoi], L.NOMS[metier]
    local s = (t[langue()] or t.en):gsub('%%s', function() return nom or '?' end):gsub('%%m', function() return m[langue()] or m.en end)
    dfhack.gui.showAnnouncement(dfhack.utf2df(s), t.couleur, true)
end

-- Bouton « Gérer les cours » sur la fiche du bâtiment, à gauche de « Nouvelle tâche » -----------------------------------
local BOUTON = { fr = 'Gérer les cours', en = 'Manage classes' }
local LARGEUR = 24
-- Élèves au travail sur l'étage affiché : cases du pupitre pour pgm-animations.
function studieux(etage)
    local r = {}
    if not dernier or not next(E or {}) then return r end
    for id, b in pairs(acces.universites()) do
        if b.z == etage then
            for n in pairs(places(id)) do
                if etat(id, n) == 'en_cours' then r[#r + 1] = { x = b.x + L.PLACES[n].x, y = b.y + L.PLACES[n].y, n = n } end
            end
        end
    end
    table.sort(r, function(a, c) if a.y ~= c.y then return a.y < c.y end return a.x < c.x end)
    return r
end
local plugin, pose   -- fonctions de pgm-animations (false si la version installée ne sait pas dessiner) ; image déjà posée
local geste, vu = 0, 0   -- temps des gestes, arrêté avec le jeu
function animer()
    if plugin == false then return end
    local l = studieux(df.global.window_z)
    if #l == 0 and not pose then return end   -- le plugin efface de lui-même ce qu'on ne repose pas
    if plugin == nil then
        local t = {}
        plugin = pcall(dfhack.open_plugin, t, 'pgm-animations') and t.dessins and t or false
        if not plugin then return end
    end
    pose = #l > 0
    local t = dfhack.getTickCount()
    if not df.global.pause_state then geste = geste + math.min(200, t - vu) end
    vu = t
    plugin.dessins(reqscript('tradfr/modules/contenu/universite-gestes').texte(l, geste))
end
function choisie()
    local v = df.global.game.main_interface.view_sheets
    local b = v.open and v.active_sheet == df.view_sheet_type.BUILDING and df.building.find(v.viewing_bldid)
    return acces.pret() and est_universite(b) and b.id or nil
end
-- Coin haut gauche du bouton. La fiche est collée au bord droit de l'interface, son bord gauche à 96 cases.
function place_bouton()
    if not choisie() then return end
    return require('gui').get_interface_rect().x2 - 94, 11
end
-- Le jeu n'a pas de nom pour la tâche des élèves : on écrit « Étudie » là où il laisse un blanc.
if TACHE then Ta.NOMS[TACHE] = { fr = 'Étudie', en = 'Studying' } end
function etudiants_visibles()
    local r, info = {}, df.global.game.main_interface.info
    if not info.open then return r end
    if info.current_mode == df.info_interface_mode_type.CREATURES then
        local table_ = dfhack.gui.getWidget(info.creatures, 'Tabs', 'Residents', 0, 'Unit List')
        local lignes = table_ and dfhack.gui.getWidget(table_, 1)
        if not lignes or not dfhack.gui.getCurFocus(true)[1]:find('CREATURES/CITIZEN') and dfhack.gui.getCurFocus(true)[1] ~= 'dwarfmode/Info/CREATURES' then return r end
        local x
        for _, c in ipairs(dfhack.gui.getWidgetChildren(dfhack.gui.getWidget(table_, 0))) do if c.name == 'Job' then x = c.rect.x1 end end
        if not x then return r end
        local l = dfhack.gui.getWidgetChildren(lignes)
        for i = lignes.scroll + 1, math.min(#l, lignes.scroll + lignes.num_visible) do
            local p = dfhack.gui.getWidget(l[i], 0)
            local j = p.u and p.u.job.current_job
            if j and Ta.NOMS[j.job_type] then r[#r + 1] = { x = x, y = l[i].rect.y1 + 1, nom = Ta.NOMS[j.job_type] } end
        end
    elseif info.current_mode == df.info_interface_mode_type.JOBS then
        local t, haut = info.jobs, require('gui').get_interface_rect()
        for i = t.scroll_position_cri_job, #t.cri_job - 1 do
            local y = 9 + 3 * (i - t.scroll_position_cri_job)
            if y > haut.y2 - 8 then break end
            local j = t.cri_job[i].jb
            if j and Ta.NOMS[j.job_type] then r[#r + 1] = { x = haut.x1 + 6, y = y, nom = Ta.NOMS[j.job_type] } end
        end
    end
    return r
end
local function nommer_taches()
    local ok, l = pcall(etudiants_visibles)   -- un écran du jeu qui change ne doit pas couper les cours
    for _, e in ipairs(ok and l or {}) do
        dfhack.screen.paintString({ fg = COLOR_LIGHTCYAN, bg = COLOR_BLACK, keep_lower = true }, e.x, e.y, dfhack.utf2df(e.nom[langue()] or e.nom.en))
    end
end
local function dessus()
    local x, y = dfhack.screen.getMousePos()
    local bx, by = place_bouton()
    return x and bx and x >= bx and x < bx + LARGEUR and y >= by and y < by + 3
end

registre.enregistrer({
    id = 'universite', volet = 'contenu',
    nom = { fr = 'Université : former vos nains', en = 'University: train your dwarves' },
    demarrer = function() oublier() end,
    arreter = function() if acces.pret() then suspendre() end end,
    evenement = function(code) if code == SC_MAP_LOADED or code == SC_MAP_UNLOADED then oublier() end end,
    vues = { 'dwarfmode' },   -- les élèves restent visibles derrière les panneaux du jeu
    dessiner = function()
        animer()
        local x, y = place_bouton()
        if not x then return nommer_taches() end
        local V = reqscript('tradfr/socle/vitrine')
        V.sur_jeu(x, y, LARGEUR, 3):bouton{ x = 0, y = 0, w = LARGEUR, texte = V.texte(BOUTON), icone = 'livre' }
    end,
    clic = function(touches)
        if touches._MOUSE_L and dessus() then reqscript('gui/tradfr-universite').ouvrir(choisie()); return true end
        return false
    end,
    tick = function(n) if n % 20 == 0 then avancer() else guetter() end end,
})
