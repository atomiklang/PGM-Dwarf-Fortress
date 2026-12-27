--@module = true
-- TradFr — Villes capturées : chaque ville prise envoie au fort, une fois par saison, une part de ses réserves (reserves.lua).
-- Appelé une fois par jour par le module Royaume.

local L = reqscript('tradfr/modules/contenu/villes-logique')
local R = reqscript('tradfr/modules/contenu/reserves')
local RL = reqscript('tradfr/modules/contenu/reserves-logique')
local CLE = 'tradfr/villes'
memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}

local E
function oublier() E = nil end
local CONNU = {}
for _, c in ipairs(L.CHOIX) do CONNU[c] = true end
-- Le JSON peut rendre les listes et les identifiants avec des clés en texte.
local function liste_de(t)
    local r, cles = {}, {}
    if type(t) ~= 'table' then return r end
    for k, v in pairs(t) do if tonumber(k) and type(v) == 'table' then cles[#cles + 1] = { tonumber(k), v } end end
    table.sort(cles, function(a, b) return a[1] < b[1] end)
    for _, x in ipairs(cles) do r[#r + 1] = x[2] end
    return r
end
local function nombres(t)
    local r = {}
    for _, v in pairs(type(t) == 'table' and t or {}) do if tonumber(v) then r[#r + 1] = tonumber(v) end end
    table.sort(r)
    return r
end
local function etat()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    m = ok and type(m) == 'table' and m or {}
    E = { villes = {}, convois = {} }
    for id, v in pairs(type(m.villes) == 'table' and m.villes or {}) do
        if tonumber(id) and type(v) == 'table' and tonumber(v.saison) then
            E.villes[tonumber(id)] = { nom = tostring(v.nom or '?'), choix = CONNU[v.choix] and v.choix or 'equilibre', saison = tonumber(v.saison),
                loyaute = tonumber(v.loyaute) or L.DEPART, vue = tonumber(v.vue) or tonumber(v.saison), gronde = v.gronde == true, revoltee = v.revoltee == true, soldats = nombres(v.soldats) }
        end
    end
    for _, c in ipairs(liste_de(m.convois)) do
        if E.villes[tonumber(c.ville)] and tonumber(c.arrive) then
            local charge = {}
            for _, l in ipairs(liste_de(c.charge)) do
                if type(l.cle) == 'string' and tonumber(l.objets) and tonumber(l.pile) then charge[#charge + 1] = { cle = l.cle:match('^[^:]+') or '', objets = tonumber(l.objets), pile = tonumber(l.pile) } end
            end
            E.convois[#E.convois + 1] = { ville = tonumber(c.ville), arrive = tonumber(c.arrive), trajet = tonumber(c.trajet), perte = tonumber(c.perte) or 0, charge = charge }
        end
    end
    return E
end
local function garder()
    local v = {}
    for id, x in pairs(E.villes) do v[tostring(id)] = x end
    memoire.garder({ villes = v, convois = E.convois })
end

function choix(id) local v = etat().villes[id]; return v and v.choix or 'equilibre' end
function choisir(id, c) local v = etat().villes[id]; if v and CONNU[c] then v.choix = c; garder() end end
function loyaute(id) local v = etat().villes[id]; return v and v.loyaute or L.DEPART end
function gronde(id) local v = etat().villes[id]; return v and v.gronde or false end
function revoltee(id) local v = etat().villes[id]; return v and v.revoltee or false end
-- Vos soldats restés sur place : { { id, nom, talent, gouverneur } }.
function garnison(id) local v = etat().villes[id]; return v and acces.garnison(id, v.soldats) or {} end
-- Effets de la saison à venir et loyauté qui en résulte.
function prevision(id)
    local v, g, chef = etat().villes[id], garnison(id), 0
    for _, s in ipairs(g) do if s.gouverneur then chef = s.talent end end
    local l = L.effets({ demande = choix(id) ~= 'rien', garnison = #g, gouverneur = chef, relation = acces.relation(id) })
    return l, L.apres(v and v.loyaute or L.DEPART, l)
end
function nommer(id, soldat)
    for _, s in ipairs(garnison(id)) do if s.id == soldat then return s.gouverneur or acces.nommer(id, soldat) end end
    return false
end
-- Le convoi en route d'une ville, sinon nil.
function en_route(id) for _, c in ipairs(etat().convois) do if c.ville == id then return c end end end

function jour()
    if not acces.pret() then return end
    local e, villes = etat(), acces.villes()
    local j, s = acces.date()
    local change = false
    local function perdre_convois(id)
        local perdu = false
        for i = #e.convois, 1, -1 do if e.convois[i].ville == id then table.remove(e.convois, i); perdu = true end end
        return perdu
    end
    for id, v in pairs(e.villes) do
        if not villes[id] then
            local perdu = perdre_convois(id)
            e.villes[id] = nil
            acces.annoncer(perdu and 'perdue_convoi' or 'perdue', v.nom)
            change = true
        end
    end
    for id, v in pairs(villes) do
        local x = e.villes[id]
        if not x then
            e.villes[id] = { nom = v.nom, choix = 'equilibre', saison = s, loyaute = L.DEPART, vue = s, soldats = acces.membres(id) }   -- premier convoi à la saison suivante
            acces.annoncer('prise', v.nom)
            change = true
        elseif x.vue < s then
            local _, n = prevision(id)
            x.loyaute, x.vue, change = n, s, true
            local h = L.humeur(n, x.gronde, acces.hasard)
            x.gronde = h ~= 'calme'
            if h == 'gronde' and not x.revoltee then acces.annoncer('gronde', v.nom)
            elseif h == 'revolte' and not x.revoltee then
                perdre_convois(id)
                acces.annoncer('revolte', v.nom)
                -- La ville reste à nous sur la carte mais n'envoie plus rien : le jeu ne garde pas une ville rendue à un
                -- gouvernement dont tous les membres sont morts, il la redonne à nos soldats après quelques heures.
                x.revoltee = true
            end
            if x.revoltee and n >= 50 then x.revoltee = false; acces.annoncer('calme', v.nom) end
        end
        if x and x.saison < s and not x.revoltee then
            local reserves = acces.reserves(id)
            if reserves then
                x.saison = s
                change = true
                local charge = not acces.tribut(id) and L.convoi(reserves, x.choix, function(cle) return acces.pile(id, cle) end, L.part(x.loyaute)) or {}
                local partis = {}
                for _, l in ipairs(charge) do if acces.prelever(id, l.cle, l.objets * l.pile) then partis[#partis + 1] = l end end
                if #partis > 0 then
                    local n = 0
                    for _, l in ipairs(partis) do n = n + l.objets end
                    local jours, perte = acces.depart(id, v.distance, n)
                    e.convois[#e.convois + 1] = { ville = id, arrive = j + jours, trajet = jours, perte = perte, charge = partis }
                    acces.annoncer('part', v.nom, jours)
                end
            end
        end
    end
    for i = #e.convois, 1, -1 do
        local c = e.convois[i]
        if c.arrive <= j then
            local n = acces.livrer(c.ville, L.piller(c.charge, c.perte or 0))
            if n then   -- nil : personne au fort pour recevoir, le convoi attend
                table.remove(e.convois, i)
                change = true
                if (c.perte or 0) > 0 then acces.annoncer('attaque', villes[c.ville].nom, c.perte) end
                if n > 0 then acces.annoncer('arrive', villes[c.ville].nom, n) end
            end
        end
    end
    if change then garder() end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
local function nom(x) return dfhack.df2utf(dfhack.translation.translateName(x.name, true)) end
function acces.pret() return dfhack.isMapLoaded() and dfhack.world.isFortressMode() and df.historical_entity.find(df.global.plotinfo.group_id) ~= nil end
function acces.date()
    local t = df.global.cur_year_tick
    return df.global.cur_year * 336 + math.floor(t / 1200), df.global.cur_year * 4 + math.floor(t / 100800)
end
function acces.annoncer(quoi, ville, n)
    local t = ANNONCES[quoi]
    local s = (t[reqscript('tradfr/socle/reglages').langue()] or t.en):gsub('%%s', function() return ville end):gsub('%%d', tostring(n or 0))
    reqscript('tradfr/modules/contenu/nouvelles').publier(t.theme or 'villes', s, t.couleur, t.grave)
end
ANNONCES = {
    gronde = { fr = '%s gronde contre vous. Relâchez la pression, ou elle pourrait se révolter à la saison prochaine.', en = '%s is restless. Ease the pressure, or it may revolt next season.', couleur = 12, grave = true },
    revolte = { fr = '%s se révolte : plus aucun convoi tant que sa loyauté ne remonte pas à 50.', en = '%s revolts: no more convoys until its loyalty is back to 50.', couleur = 12, grave = true },
    calme = { fr = '%s se calme et vous obéit de nouveau.', en = '%s calms down and obeys you again.', couleur = 10 },
    prise = { fr = '%s est à vous. Un convoi partira chaque saison ; réglez-le dans l\'écran Royaume.', en = '%s is yours. A convoy will leave every season; set it in the Realm screen.', couleur = 10 },
    part = { fr = 'Un convoi a quitté %s. Arrivée dans %d jour(s).', en = 'A convoy has left %s. It arrives in %d day(s).', couleur = 7, theme = 'convois' },
    arrive = { fr = 'Le convoi de %s est arrivé : %d objets vous attendent.', en = 'The convoy from %s has arrived: %d items are waiting for you.', couleur = 10, theme = 'convois' },
    attaque = { fr = 'Le convoi de %s a été attaqué en route : %d objets perdus. Une route ou une muraille le protégerait.', en = 'The convoy from %s was attacked on the way: %d items lost. A road or a wall would protect it.', couleur = 12, theme = 'convois' },
    perdue = { fr = 'Vous avez perdu %s.', en = 'You have lost %s.', couleur = 12, grave = true },
    perdue_convoi = { fr = 'Vous avez perdu %s, et le convoi en route avec elle.', en = 'You have lost %s, and the convoy on its way.', couleur = 12, grave = true },
}

local function distance(st)
    local fort = df.world_site.find(df.global.plotinfo.site_id)
    return math.max(math.abs(st.pos.x - fort.pos.x), math.abs(st.pos.y - fort.pos.y))
end
local function habitants(st) local n = 0; for _, p in ipairs(st.populace.inhabitants) do n = n + p.count end; return n end
local function dirigeant(e)
    for _, a in ipairs(e.positions.assignments) do
        local h = a.histfig >= 0 and df.historical_figure.find(a.histfig)
        if h then return nom(h) end
    end
end

-- Villes prises par le fort : leur gouvernement dépend de notre civilisation et doit un tribut au fort (accord fait par le jeu).
function acces.villes()
    local r, vassaux, trouve = {}, {}, false
    local pi = df.global.plotinfo
    for _, d in ipairs(df.historical_entity.find(pi.group_id).relations.diplomacy.state) do
        if d.relation == df.diplomacy_state_type.AcceptingTribute then
            local e = df.historical_entity.find(d.group_id)
            for _, l in ipairs(e and e.entity_links or {}) do
                if l.type == df.entity_entity_link_type.PARENT and l.target == pi.civ_id then vassaux[d.group_id] = { e = e, saison = d.tribute_season }; trouve = true end
            end
        end
    end
    if not trouve then return r end
    for _, st in ipairs(df.global.world.world_data.sites) do
        local v = vassaux[st.cur_owner_id]
        if v and st.id ~= pi.site_id then
            r[st.id] = { nom = nom(st), distance = distance(st), habitants = habitants(st), dirigeant = dirigeant(v.e), tribut = v.saison }
        end
    end
    return r
end

function acces.hasard() return math.random() end
local function gouvernement(id)
    local st = df.world_site.find(id)
    return st and df.historical_entity.find(st.cur_owner_id), st
end
local function relation_avec(a, b)
    local e = df.historical_entity.find(a)
    for _, d in ipairs(e and e.relations.diplomacy.state or {}) do if d.group_id == b then return d end end
end
-- La ville garde le numéro de son ancien peuple : c'est avec lui que la paix ou la guerre compte.
function acces.relation(id)
    local st = df.world_site.find(id)
    local d = st and relation_avec(df.global.plotinfo.civ_id, st.civ_id)
    if not d then return nil end
    local D = df.diplomacy_state_type
    if d.relation == D.TotalWar or d.relation == D.Skirmishing then return 'guerre' end
    return d.flags.allies and 'alliee' or 'paix'
end
-- Au jour de la prise, le nouveau gouvernement ne compte que nos soldats : on retient qui ils sont.
function acces.membres(id)
    local e, r = gouvernement(id), {}
    for _, h in ipairs(e and e.histfig_ids or {}) do r[#r + 1] = h end
    return r
end
local function poste_dirigeant(e)
    for _, p in ipairs(e.positions.own) do
        if p.code == 'FORCED_ADMINISTRATOR' then
            for _, a in ipairs(e.positions.assignments) do if a.position_id == p.id then return a end end
        end
    end
end
local PARLER = { 'LEADERSHIP', 'SPEAKING', 'PERSUASION', 'NEGOTIATION', 'ORGANIZATION', 'JUDGING_INTENT', 'CONSOLE', 'PACIFY' }
local function talent(h)
    local mieux, utiles = 0, {}
    for _, n in ipairs(PARLER) do local k = df.job_skill[n]; if k then utiles[k] = true end end
    local c = h.info and h.info.skills
    for i, k in ipairs(c and c.skills or {}) do if utiles[k] then mieux = math.max(mieux, L.niveau(c.points[i])) end end
    return L.talent(mieux)
end
function acces.garnison(id, soldats)
    local e, r, ici = gouvernement(id), {}, {}
    if not e then return r end
    for _, h in ipairs(e.histfig_ids) do ici[h] = true end
    local a = poste_dirigeant(e)
    for _, n in ipairs(soldats) do
        local h = ici[n] and df.historical_figure.find(n)
        if h and h.died_year < 0 then
            local ok, t = pcall(talent, h)
            r[#r + 1] = { id = n, nom = nom(h), talent = ok and t or 0, gouverneur = a ~= nil and a.histfig == n }
        end
    end
    return r
end
function acces.nommer(id, soldat)
    local e = gouvernement(id)
    local a, nouveau = e and poste_dirigeant(e), df.historical_figure.find(soldat)
    if not a or not nouveau then return false end
    local ancien = df.historical_figure.find(a.histfig)
    for i = ancien and #ancien.entity_links - 1 or -1, 0, -1 do
        local l = ancien.entity_links[i]
        if df.histfig_entity_link_positionst:is_instance(l) and l.entity_id == e.id and l.assignment_id == a.id then
            ancien.entity_links:erase(i)
            l:delete()
        end
    end
    nouveau.entity_links:insert('#', { new = df.histfig_entity_link_positionst, entity_id = e.id, link_strength = 100, assignment_id = a.id, start_year = df.global.cur_year })
    a.histfig, a.histfig2 = soldat, soldat
    return true
end
-- Le jeu a-t-il déjà livré son propre tribut cette saison ? Alors pas de convoi en plus.
function acces.tribut(id)
    local v = acces.villes()[id]
    local s = math.floor(df.global.cur_year_tick / 100800)
    if not v or v.tribut ~= s then return false end
    for _, x in ipairs(df.global.world.status.spoils_reports) do
        if x.year == df.global.cur_year and math.floor(x.year_tick / 100800) == s then return true end
    end
    return false
end

function acces.depart(id, distance, objets) return reqscript('tradfr/modules/contenu/routes').depart(id, distance, objets) end
function acces.reserves(id) return R.de(id) end
function acces.prelever(id, cle, n) return R.prendre(id, cle, n) end
function acces.pile(_, cle) return RL.BIENS[cle] and RL.BIENS[cle].pile end

-- Pose le chargement au dépôt de commerce, sinon aux pieds d'un citoyen. Rend le nombre d'objets, nil si personne n'est là.
-- Ce que le jeu refuse de fabriquer retourne dans les réserves de la ville.
function acces.livrer(id, charge)
    local porteur = dfhack.units.getCitizens(true)[1]
    if not porteur then return nil end
    local lieu
    for _, b in ipairs(df.global.world.buildings.other.TRADE_DEPOT) do
        if b:getBuildStage() >= b:getMaxBuildStage() then lieu = xyz2pos(b.centerx, b.centery, b.z); break end
    end
    local total = 0
    for _, l in ipairs(charge) do
        local faits = 0
        local ok, erreur = pcall(function()
            for _ = 1, l.objets do
                local objets = R.fabriquer(porteur, id, l.cle)
                if #objets > 0 then faits = faits + 1 end
                for _, o in ipairs(objets) do
                    if l.pile > 1 then o:setStackSize(l.pile) end
                    if lieu then dfhack.items.moveToGround(o, lieu) end
                end
            end
        end)
        if not ok then dfhack.printerr('PGM, convoi (' .. l.cle .. ') : ' .. tostring(erreur)) end
        if faits < l.objets then R.rendre(id, l.cle, (l.objets - faits) * l.pile) end
        total = total + faits
    end
    return total
end

-- Villes d'un peuple que l'on peut attaquer, la plus proche d'abord.
function cibles(civ)
    local r = {}
    for _, st in ipairs(df.global.world.world_data.sites) do
        if st.civ_id == civ and st.id ~= df.global.plotinfo.site_id and habitants(st) > 0 then
            local e = df.historical_entity.find(st.cur_owner_id)
            local a_nous = false
            for _, l in ipairs(e and e.entity_links or {}) do
                if l.type == df.entity_entity_link_type.PARENT and l.target == df.global.plotinfo.civ_id then a_nous = true end
            end
            if not a_nous then r[#r + 1] = { id = st.id, nom = nom(st), distance = distance(st), habitants = habitants(st) } end
        end
    end
    table.sort(r, function(a, b) if a.distance ~= b.distance then return a.distance < b.distance end return a.id < b.id end)
    return r
end
