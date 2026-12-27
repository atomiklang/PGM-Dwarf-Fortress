--@module = true
-- TradFr — Réparations du monde après sa création (idées de Site Leader Fix et Site Ownership Fix).
--  1. Chefs de site nommés sans être membres de leur gouvernement ni de leur civilisation, avec un nom
--     dans une langue au hasard : adhésions ajoutées, nom remis dans la langue de leur civilisation.
--  2. Propriétaires de site mal enregistrés après une fondation, reprise, conquête ou retraite :
--     corrigés d'après le dernier événement d'histoire du site.
-- Seulement ce qui s'est passé après la création du monde. Au chargement, puis à chaque saison.
-- Arrêt : les réparations déjà faites restent (elles font partie du monde sauvegardé).

local registre = reqscript('tradfr/socle/registre')


local function annee_de_base()   -- fin de la création du monde (ou premier fort du joueur, si plus tôt)
    local y = math.huge
    pcall(function() local e = df.global.world.worldgen.worldgen_parms.end_year; if e > 0 then y = e end end)
    y = math.min(y, df.global.cur_year)
    for _, s in ipairs(df.global.world.world_data.sites) do
        if s.type == df.world_site_type.PlayerFortress and s.created_year >= 0 then y = math.min(y, s.created_year) end
    end
    return y
end

-- ---------- 1. chefs de site ----------
local function dans(vec, cle, champ) for _, x in ipairs(vec) do if (champ and x[champ] or x) == cle then return true end end end
local function ajouter_membre(h, e, pos)
    local l = df.histfig_entity_link_memberst:new()
    l.entity_id = e.id; l.link_strength = 100
    h.entity_links:insert(pos, l)
    if not dans(e.histfig_ids, h.id) then e.histfig_ids:insert('#', h.id) end
    if not dans(e.hist_figures, h.id, 'id') then e.hist_figures:insert('#', h) end
    local nem = h.nemesis_id >= 0 and df.nemesis_record.find(h.nemesis_id)
    if nem then
        if not dans(e.nemesis_ids, nem.id) then e.nemesis_ids:insert('#', nem.id) end
        if not dans(e.nemesis, nem.id, 'id') then e.nemesis:insert('#', nem) end
    end
end
local function civ_parente(e)
    local ET = df.historical_entity_type
    for _, l in ipairs(e.entity_links) do
        if l.type == df.entity_entity_link_type.PARENT then
            local c = df.historical_entity.find(l.target)
            if c and c.type == ET.Civilization then return c end
        end
    end
end
local function renommer(h, langue)   -- le prénom reste le même mot, dans la langue de la civilisation
    local n = h.name
    if not n.has_name or n.language == langue then return end
    local tr = df.global.world.raws.language.translations
    if not tr[n.language] or not tr[langue] then return end
    local mots = tr[n.language].words
    local idx
    for i, w in ipairs(mots) do if w.value == n.first_name then idx = i; break end end
    if idx and idx < #tr[langue].words and tr[langue].words[idx].value ~= '' then n.first_name = tr[langue].words[idx].value end
    n.language = langue
    local u = h.unit_id >= 0 and df.unit.find(h.unit_id)
    if u and u.hist_figure_id == h.id then u.name.first_name = n.first_name; u.name.language = langue end
end
local function reparer_chefs(base)
    local LT, ET = df.histfig_entity_link_type, df.historical_entity_type
    local DIRIGE = { [ET.SiteGovernment] = true, [ET.Civilization] = true }
    local n = 0
    for _, h in ipairs(df.global.world.history.figures) do
        if h.died_year < 0 and h.appeared_year >= base then
            local gouv, pos, membre = nil, nil, false
            for i, l in ipairs(h.entity_links) do
                local t = l:getType()
                if t == LT.MEMBER then membre = true; break end
                if t == LT.POSITION and not gouv then
                    local e = df.historical_entity.find(l.entity_id)
                    if e and DIRIGE[e.type] then gouv, pos = e, i end
                end
            end
            if gouv and not membre then
                local civ = gouv.type == ET.Civilization and gouv or civ_parente(gouv)
                if civ and civ ~= gouv then ajouter_membre(h, civ, pos); pos = pos + 1 end
                ajouter_membre(h, gouv, pos)
                if civ and not df.historical_entity.find(h.civ_id) then h.civ_id = civ.id end
                pcall(renommer, h, (civ or gouv).name.language)
                n = n + 1
            end
        end
    end
    return n
end

-- ---------- 2. propriétaires de site ----------
local FONDE, REPRIS, RETRAITE, CONQUIS, DETRUIT, AUTRE = 1, 2, 3, 4, 5, 6
local GENRE = nil
local function genres()
    if GENRE then return GENRE end
    GENRE = {}
    for nom, g in pairs({ CREATED_SITE = { FONDE, 'civ' }, RECLAIM_SITE = { REPRIS, 'civ' }, SITE_RETIRED = { RETRAITE, 'civ' },
                      WAR_SITE_TAKEN_OVER = { CONQUIS, 'defender_civ' }, WAR_SITE_NEW_LEADER = { CONQUIS, 'defender_civ' },
                      WAR_DESTROYED_SITE = { DETRUIT, 'defender_civ' }, HF_DESTROYED_SITE = { DETRUIT, 'defender_civ' },
                      SITE_DIED = { DETRUIT, 'civ' }, SITE_SURRENDERED = { AUTRE }, INSURRECTION_STARTED = { AUTRE },
                      INSURRECTION_ENDED = { AUTRE }, ENTITY_OVERTHROWN = { AUTRE } }) do
        local id = df.history_event_type[nom]; if id then GENRE[id] = { genre = g[1], champ = g[2] } end
    end
    return GENRE
end
local function valide(id) return id and id >= 0 and df.historical_entity.find(id) ~= nil end
local function reparer_proprietaires(base)
    local GENRE = genres()
    local ev = df.global.world.history.events
    local tenus, fondateur, dernier = {}, {}, {}   -- par site : gouvernements qui l'ont tenu, fondateur, dernier événement
    for i = 0, #ev - 1 do
        local e = ev[i]; local g = GENRE[e:getType()]
        if g and e.site >= 0 then
            if g.genre ~= AUTRE then
                local t = tenus[e.site] or {}; tenus[e.site] = t; t[e.site_civ] = true
                if g.genre == CONQUIS then t[e.new_site_civ] = true end
                if g.genre == FONDE then fondateur[e.site] = e.civ end
            end
            if e.year >= base then dernier[e.site] = e end
        end
    end
    local n = 0
    for sid, e in pairs(dernier) do
        local g = GENRE[e:getType()]; local site = g.genre ~= AUTRE and df.world_site.find(sid)
        if site then
            local civ, prop = site.civ_id, site.cur_owner_id
            local ncv, npr = civ, prop
            local function perime(aussi) return not valide(prop) or prop == aussi or (tenus[sid] and tenus[sid][prop]) end
            local function civ_a_reparer()
                if valide(civ) then return end
                if valide(fondateur[sid]) then ncv = fondateur[sid] elseif valide(e[g.champ]) then ncv = e[g.champ] end
            end
            if g.genre == FONDE or g.genre == RETRAITE then
                if not valide(prop) or not valide(civ) then
                    if valide(e.civ) then ncv = e.civ end
                    if not valide(prop) and valide(e.site_civ) then npr = e.site_civ end
                end
            elseif g.genre == REPRIS then
                civ_a_reparer()
                if prop ~= e.site_civ and valide(e.site_civ) and perime(nil) then npr = e.site_civ; if valide(e.civ) then ncv = e.civ end end
            elseif g.genre == CONQUIS then
                if prop ~= e.new_site_civ and valide(e.new_site_civ) and perime(e.site_civ) then npr = e.new_site_civ end
                civ_a_reparer()
            elseif g.genre == DETRUIT then
                civ_a_reparer()
            end
            if ncv ~= civ or npr ~= prop then site.civ_id = ncv; site.cur_owner_id = npr; n = n + 1 end
        end
    end
    return n
end

function appliquer(bavard)
    if not dfhack.isWorldLoaded() then return end
    local base = annee_de_base()
    local ok1, a = pcall(reparer_chefs, base)
    local ok2, b = pcall(reparer_proprietaires, base)
    if not ok1 then dfhack.printerr('[TradFr] sites (chefs) : ' .. tostring(a)) end
    if not ok2 then dfhack.printerr('[TradFr] sites (propriétaires) : ' .. tostring(b)) end
    return ok1 and a or 0, ok2 and b or 0
end

local saison_vue = -1

registre.enregistrer({
    id = 'sites', volet = 'interface',
    nom = { fr = 'Réparation des chefs et propriétaires de sites', en = 'Site leader and owner repairs' },
    intervalle = 600,
    demarrer = function() saison_vue = -1 end,
    arreter = function() end,
    evenement = function(code) if code == SC_WORLD_LOADED then saison_vue = -1 end end,
    tick = function()
        if not dfhack.isWorldLoaded() then return end
        local s = df.global.cur_season
        if s ~= saison_vue then saison_vue = s; appliquer() end
    end,
})
