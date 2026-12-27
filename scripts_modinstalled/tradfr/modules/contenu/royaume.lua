--@module = true
-- TradFr — Royaume : une note de -100 à +100 avec chaque peuple, qui suit ce qui se passe vraiment dans la partie.
-- Le jeu garde ses messagers, ses guerres et ses armées. PGM regarde une fois par jour ce qui a changé, tient la note,
-- et peut pousser un voisin très fâché à la guerre, après une saison de menace.
-- Couper le module n'annule rien de ce qui est arrivé : ces guerres et ces alliances appartiennent à la partie.

local registre = reqscript('tradfr/socle/registre')
local L = reqscript('tradfr/modules/contenu/royaume-logique')
local V = reqscript('tradfr/modules/contenu/villes')
local N = reqscript('tradfr/modules/contenu/nouvelles')
local C = reqscript('tradfr/modules/contenu/commerce')
local P = reqscript('tradfr/modules/contenu/prets')
local Rt = reqscript('tradfr/modules/contenu/routes')
local Mi = reqscript('tradfr/modules/contenu/missions')
local function tout_oublier() oublier(); V.oublier(); N.oublier(); C.oublier(); P.oublier(); Rt.oublier(); Mi.oublier(); reqscript('tradfr/modules/contenu/lieux').oublier() end

local CLE = 'tradfr/royaume'
memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}

-- Mémoire du monde ------------------------------------------------------------------------------------------------
-- Le JSON rend les identifiants en texte : on les remet en nombres à la lecture.
local function table_de(t, sorte)
    local r = {}
    if type(t) == 'table' then for k, v in pairs(t) do if tonumber(k) and type(v) == sorte then r[tonumber(k)] = v end end end
    return r
end
local E
function oublier() E = nil end
local function etat()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    m = ok and type(m) == 'table' and m or {}
    local s, c = type(m.suivi) == 'table' and m.suivi or {}, type(m.compte) == 'table' and m.compte or {}
    E = { notes = table_de(m.notes, 'number'), etats = table_de(m.etats, 'string'), an = tonumber(m.an),
        suivi = { vue = tonumber(s.vue), derniere = tonumber(s.derniere) }, compte = { an = tonumber(c.an), gain = table_de(c.gain, 'number') },
        voulues = table_de(m.voulues, 'boolean'), en_cours = table_de(m.en_cours, 'table'), attaques = table_de(m.attaques, 'number'), caravanes = type(m.caravanes) == 'table' and m.caravanes or {},
        evenement = tonumber(m.evenement), reponses = table_de(m.reponses, 'table'), historique = table_de(m.historique, 'table'),
        charges = type(m.charges) == 'table' and m.charges or {} }   -- « fort:poste » à qui PGM a donné la charge de messager
    for id, h in pairs(E.historique) do E.historique[id] = table_de(h, 'table') end
    if type(s.menace) == 'table' and tonumber(s.menace.id) and tonumber(s.menace.depuis) then
        E.suivi.menace = { id = tonumber(s.menace.id), depuis = tonumber(s.menace.depuis) }
    end
    return E
end
local function garder()
    local function texte(t) local r = {}; for k, v in pairs(t) do r[tostring(k)] = v end; return r end
    memoire.garder({ notes = texte(E.notes), etats = texte(E.etats), an = E.an, suivi = E.suivi,
        compte = { an = E.compte.an, gain = texte(E.compte.gain) }, voulues = texte(E.voulues), en_cours = texte(E.en_cours), attaques = texte(E.attaques), caravanes = E.caravanes,
        evenement = E.evenement, reponses = texte(E.reponses), historique = texte(E.historique), charges = E.charges })
end

function note(id) return etat().notes[id] or 0 end
function reponse(id) return etat().reponses[id] end   -- { sujet, oui, an } du dernier émissaire
function historique(id) return etat().historique[id] or {} end   -- cinq derniers { motif, de, an, avec }, le plus récent d'abord
function menace() return etat().suivi.menace end
function changer(id, n) etat().notes[id] = n; garder() end   -- pour les essais
-- Un geste envers un peuple (contrat tenu ou manqué) : change la note et l'inscrit dans son historique.
function bouger(id, motif, de)
    if de > 0 then de = math.max(1, math.floor(de * acces.gain() + 0.5)) end   -- un bon chef fait mieux valoir un service rendu
    local avant = note(id)
    local apres = math.max(-100, math.min(100, avant + de))
    etat().notes[id] = apres
    noter(id, motif, apres - avant)
    garder()
end
function apercu(acte, cible) return L.effets(acces.monde(), etat().notes, acte, cible) end

-- Messager -------------------------------------------------------------------------------------------------------
-- Beaucoup de peuples du pack n'ont pas de poste de messager : sans lui, aucun émissaire ne peut partir.
-- On donne la charge aux autres postes occupés du fort, jamais au chef. Un peuple qui a son messager n'est pas touché.
function donner_charge(groupe)
    local postes, inscrits, connu, charges = {}, groupe.assignments_by_type.DELIVER_MESSAGES, {}, etat().charges
    local function cle(p) return groupe.id .. ':' .. p.id end
    for _, a in ipairs(inscrits) do connu[a] = true end
    for _, p in ipairs(groupe.positions.own) do
        postes[p.id] = p
        if p.responsibilities.DELIVER_MESSAGES and not charges[cle(p)] then return true end
    end
    for _, a in ipairs(groupe.positions.assignments) do
        local p = postes[a.position_id]
        if p and a.histfig >= 0 and not p.responsibilities.LAW_MAKING then
            p.responsibilities.DELIVER_MESSAGES = true
            charges[cle(p)] = true
            if not connu[a] then inscrits:insert('#', a) end
        end
    end
end

function retirer_charge(groupe)
    local charges, inscrits, retires = etat().charges, groupe.assignments_by_type.DELIVER_MESSAGES, {}
    for _, p in ipairs(groupe.positions.own) do
        local k = groupe.id .. ':' .. p.id
        if charges[k] then p.responsibilities.DELIVER_MESSAGES = false; charges[k] = nil; retires[p.id] = true end
    end
    local a_oter = {}
    for i, a in ipairs(inscrits) do if retires[a.position_id] then table.insert(a_oter, 1, i) end end
    for _, i in ipairs(a_oter) do inscrits:erase(i) end
end

-- Relations --------------------------------------------------------------------------------------------------------
function noter(id, motif, de, avec)
    if de == 0 then return end
    local h = etat().historique[id] or {}
    table.insert(h, 1, { motif = motif, de = de, an = acces.date(), avec = avec })
    h[6] = nil
    etat().historique[id] = h
end
local function compter(monde, acte, cible)
    local l = L.effets(monde, etat().notes, acte, cible)
    L.appliquer(etat().notes, l)
    for _, x in ipairs(l) do noter(x.id, acte .. '_' .. x.raison, x.apres - x.avant, x.id ~= cible and cible or nil) end
end

local declarees = {}   -- guerres annoncées par la règle des saisons : l'état du jeu ne change que le lendemain

-- Une fois par jour de jeu ----------------------------------------------------------------------------------------
function jour()
    if not acces.pret() then return end
    acces.charge()
    local e, monde, an, s = etat(), acces.monde(), acces.date()
    local ici = {}
    for _, m in ipairs(acces.missions()) do
        ici[m.id] = true
        e.en_cours[m.id] = e.en_cours[m.id] or { sujet = m.sujet, cible = m.cible }
        if m.sujet == 'guerre' then e.voulues[m.cible] = true end
    end
    -- Attaquer une ville vaut une guerre déclarée par nous ; chaque expédition compte une seule fois.
    local attaques = {}
    for _, a in ipairs(acces.attaques()) do
        attaques[a.id] = a.cible
        if not acces.neutre(a.cible) and not e.attaques[a.id] and e.etats[a.cible] and e.etats[a.cible] ~= 'guerre' then e.voulues[a.cible] = true end
    end
    -- Expédition annulée ou finie sans guerre : elle n'explique plus rien.
    for id, cible in pairs(e.attaques) do if not attaques[id] and monde.civs[cible] and monde.civs[cible].etat ~= 'guerre' then e.voulues[cible] = nil end end
    e.attaques = attaques
    for id, civ in pairs(monde.civs) do
        local avant = e.etats[id]
        if not avant then e.notes[id] = L.depart(civ)
        elseif avant ~= civ.etat then
            local nouvelle = civ.etat == 'guerre' and (declarees[id] and '' or 'guerre_commencee') or civ.etat == 'alliee' and 'alliance' or avant == 'guerre' and 'paix' or ''
            if nouvelle ~= '' then acces.annoncer(nouvelle, civ) end
            declarees[id] = nil
            if civ.etat == 'guerre' then
                if e.voulues[id] then compter(monde, 'guerre', id)
                else noter(id, 'guerre_subie', -100 - (e.notes[id] or 0)); e.notes[id] = -100 end
                e.voulues[id] = nil
            elseif civ.etat == 'alliee' then compter(monde, 'alliance', id)
            elseif avant == 'guerre' then compter(monde, 'paix', id) end
        end
        e.etats[id] = civ.etat
    end
    local accords, prochain = acces.accords(e.evenement or math.huge)
    for _, a in ipairs(accords) do
        if monde.civs[a.avec] then
            e.reponses[a.avec] = { sujet = a.sujet, oui = a.oui, an = an }
            acces.annoncer(a.oui and 'accepte' or 'refuse', monde.civs[a.avec], a.sujet)
            -- alliance, guerre et paix sont déjà comptées par le changement d'état
            if a.oui and (a.sujet == 'contact' or a.sujet == 'commerce') then compter(monde, a.sujet, a.avec) end
        end
    end
    e.evenement = prochain
    for _, a in ipairs(accords) do
        for _, m in pairs(e.en_cours) do if a.oui and m.sujet == a.sujet and m.cible == a.avec then m.accord = true end end
    end
    -- Le jeu n'inscrit pas les refus dans l'histoire : un émissaire rentré sans accord n'a rien obtenu.
    for id, m in pairs(e.en_cours) do
        if not ici[id] then
            if not m.accord and monde.civs[m.cible] then
                e.reponses[m.cible] = { sujet = m.sujet, oui = false, an = an }
                acces.annoncer('refuse', monde.civs[m.cible], m.sujet)
            end
            e.en_cours[id] = nil
        end
    end
    local vues = {}
    for _, c in ipairs(acces.caravanes()) do
        vues[c.cle] = e.caravanes[c.cle] or false
        if c.partie and not vues[c.cle] then
            vues[c.cle] = true
            if c.satisfaite and monde.civs[c.civ] then
                local avant = e.notes[c.civ] or 0
                L.caravane(e.notes, e.compte, c.civ, an)
                noter(c.civ, 'caravane', e.notes[c.civ] - avant)
            end
        end
    end
    e.caravanes = vues
    if e.an and an > e.an then for _ = 1, math.min(an - e.an, 40) do L.annee(monde, e.notes) end end
    e.an = an
    for _, x in ipairs(L.saison(monde, e.notes, e.suivi, s, acces.hasard)) do
        if x.quoi == 'guerre' then declarees[x.id] = true; acces.declarer(x.id) end
        acces.annoncer(x.quoi, monde.civs[x.id])
    end
    garder()
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
local SUJETS = { DeclareWar = 'guerre', SeekAlliance = 'alliance', RequestPeace = 'paix', OpenTrade = 'contact', ImproveTrade = 'commerce' }
local function nous() return df.global.plotinfo.civ_id end
local function etat_diplo(d)
    if d.relation == df.diplomacy_state_type.TotalWar or d.relation == df.diplomacy_state_type.Skirmishing then return 'guerre' end
    return d.flags.allies and 'alliee' or 'paix'
end
local function entre(a, b)
    local e = df.historical_entity.find(a)
    for _, d in ipairs(e and e.relations.diplomacy.state or {}) do if d.group_id == b then return d end end
end

acces = {}
function acces.pret() return dfhack.isMapLoaded() and dfhack.world.isFortressMode() and df.historical_entity.find(nous()) ~= nil end
function acces.date()
    local an = df.global.cur_year
    return an, an * 4 + math.floor(df.global.cur_year_tick / 100800)
end
function acces.hasard() return math.random() end

function acces.monde()
    local civs, moi = {}, nous()
    for _, d in ipairs(df.historical_entity.find(moi).relations.diplomacy.state) do
        local e = df.historical_entity.find(d.group_id)
        if e and d.group_id ~= moi and e.type == df.historical_entity_type.Civilization and d.relation ~= df.diplomacy_state_type.NoContact then
            local c = { nom = dfhack.df2utf(dfhack.translation.translateName(e.name, true)), race = e.race, code = e.entity_raw and e.entity_raw.code or '',
                etat = etat_diplo(d), ennemis = {}, allies = {}, guerres_passees = 0 }
            for _, x in ipairs(e.relations.diplomacy.state) do
                if x.group_id ~= moi then
                    local et = etat_diplo(x)
                    if et == 'guerre' then c.ennemis[x.group_id] = true elseif et == 'alliee' then c.allies[x.group_id] = true end
                end
            end
            civs[d.group_id] = c
        end
    end
    -- guerres terminées entre eux et nous
    local function a(v, id) for _, x in ipairs(v) do if x == id then return true end end end
    for _, g in ipairs(df.global.world.history.event_collections.other.WAR) do
        if g.end_year >= 0 then
            for id, c in pairs(civs) do
                if (a(g.attacker_civ, id) and a(g.defender_civ, moi)) or (a(g.attacker_civ, moi) and a(g.defender_civ, id)) then c.guerres_passees = c.guerres_passees + 1 end
            end
        end
    end
    return { civs = civs }
end

-- Émissaires du fort en route.
function acces.missions()
    local r, moi, fort = {}, nous(), df.global.plotinfo.group_id
    for _, c in ipairs(df.global.world.army_controllers.all) do
        if c.goal == df.army_controller_goal_type.DIPLOMACY and (c.entity_id == moi or c.entity_id == fort) and #c.assigned_epp_epp_id > 0 then
            for _, but in pairs(c.data) do
                if df.ac_goal_diplomacyst:is_instance(but) then
                    for i = 0, #but.topic - 1 do
                        local s = SUJETS[df.meeting_topic[but.topic[i]]]
                        if s then r[#r + 1] = { id = c.id, sujet = s, cible = but.topic_id1[i] } end
                    end
                    break
                end
            end
        end
    end
    return r
end

-- Expéditions du fort contre une ville d'un autre peuple, avec au moins une escouade.
function acces.attaques()
    local r, fort = {}, df.global.plotinfo.group_id
    for _, c in ipairs(df.global.world.army_controllers.all) do
        if c.goal == df.army_controller_goal_type.SITE_INVASION and c.entity_id == fort and #c.assigned_squads > 0 then
            local st = df.world_site.find(c.site_id)
            if st then r[#r + 1] = { id = c.id, cible = st.civ_id } end
        end
    end
    return r
end

function acces.charge()
    local g = df.historical_entity.find(df.global.plotinfo.group_id)
    if g then donner_charge(g) end
end

-- Réponses aux émissaires depuis l'événement « depuis » ; rend aussi le prochain numéro à lire.
function acces.accords(depuis)
    local r, moi, fort, evs = {}, nous(), df.global.plotinfo.group_id, df.global.world.history.events
    for i = #evs - 1, 0, -1 do
        local ev = evs[i]
        if ev.id < depuis then break end
        local oui = df.history_event_topicagreement_madest:is_instance(ev)
        if oui or df.history_event_topicagreement_rejectedst:is_instance(ev) then
            local a, b = ev.source, ev.destination
            local avec = (a == moi or a == fort) and b or (b == moi or b == fort) and a
            local s = SUJETS[df.meeting_topic[ev.topic]]
            if avec and s then table.insert(r, 1, { id = ev.id, sujet = s, avec = avec, oui = oui }) end
        end
    end
    return r, df.global.hist_event_next_id
end

function acces.caravanes()
    local r, T = {}, df.caravan_state.T_trade_state
    for _, c in ipairs(df.global.plotinfo.caravans) do
        r[#r + 1] = { cle = tostring(c.entity), civ = c.entity, partie = c.trade_state == T.Leaving,
            satisfaite = c.import_value > 0 or c.export_value_total > 0 }
    end
    return r
end

function acces.gain() return (reqscript('tradfr/modules/contenu/postes').droits('voisins')).gain end
function acces.neutre(civ) return Mi.neutre(civ) end
function acces.declarer(id)
    for _, d in ipairs({ entre(nous(), id) or false, entre(id, nous()) or false }) do
        if d then d.relation = df.diplomacy_state_type.TotalWar; d.flags.allies = false end
    end
end

local function liens(civ)
    local fort = df.global.plotinfo.group_id
    return { entre(nous(), civ) or false, entre(civ, nous()) or false, entre(fort, civ) or false, entre(civ, fort) or false }
end
function en_guerre_avec(civ)
    for _, d in ipairs(liens(civ)) do if d and etat_diplo(d) == 'guerre' then return true end end
    return false
end
-- Raid payé par un autre peuple : la paix d'avant reprend, sans nouvelle guerre dans nos comptes.
function apaiser(civ)
    for _, d in ipairs(liens(civ)) do if d and etat_diplo(d) == 'guerre' then d.relation = df.diplomacy_state_type.Peace end end
end

local ANNONCES = {
    menace = { fr = '%s menace de vous déclarer la guerre à la saison prochaine. Améliorez vos relations pour l\'éviter.',
        en = '%s threatens to declare war on you next season. Improve your relations to avoid it.' },
    guerre = { fr = '%s vous déclare la guerre !', en = '%s declares war on you!' },
    apaise = { fr = '%s renonce à vous faire la guerre.', en = '%s gives up on going to war with you.' },
    guerre_commencee = { fr = 'Vous êtes en guerre contre %s.', en = 'You are at war with %s.' },
    alliance = { fr = '%s est maintenant votre allié.', en = '%s is now your ally.' },
    paix = { fr = 'La paix est revenue avec %s.', en = 'Peace has returned with %s.' },
    accepte = {
        guerre = { fr = 'Votre émissaire a déclaré la guerre à %s.', en = 'Your emissary has declared war on %s.' },
        alliance = { fr = '%s accepte votre alliance.', en = '%s accepts your alliance.' },
        paix = { fr = '%s accepte la paix.', en = '%s accepts peace.' },
        contact = { fr = '%s accepte de commercer avec vous.', en = '%s agrees to trade with you.' },
        commerce = { fr = '%s accepte de développer le commerce.', en = '%s agrees to expand trade.' },
    },
    refuse = {
        guerre = { fr = 'Votre émissaire est rentré de chez %s sans avoir déclaré la guerre.', en = 'Your emissary returned from %s without declaring war.' },
        alliance = { fr = '%s refuse votre alliance.', en = '%s refuses your alliance.' },
        paix = { fr = '%s refuse la paix.', en = '%s refuses peace.' },
        contact = { fr = '%s refuse de commercer avec vous.', en = '%s refuses to trade with you.' },
        commerce = { fr = '%s refuse de développer le commerce.', en = '%s refuses to expand trade.' },
    },
}
local BONNES = { apaise = true, alliance = true, paix = true, accepte = true }
function acces.annoncer(quoi, civ, sujet)
    local t = sujet and ANNONCES[quoi][sujet] or ANNONCES[quoi]
    local s = (t[reqscript('tradfr/socle/reglages').langue()] or t.en):gsub('%%s', function() return civ.nom end)
    N.publier(sujet and 'diplomatie' or 'guerre', s, BONNES[quoi] and 10 or 12, quoi == 'menace' or quoi == 'guerre')
end

-- Émissaires : on se sert des pages du jeu, qui vérifie, équipe et fait voyager le messager lui-même -----------------
function messagers()
    local r, g = {}, df.historical_entity.find(df.global.plotinfo.group_id)
    if not g then return r end
    local prevu = donner_charge(g)   -- vrai : ce peuple a son propre poste de messager
    for _, a in ipairs(g.assignments_by_type.DELIVER_MESSAGES) do
        local h = df.historical_figure.find(a.histfig)
        local u = h and df.unit.find(h.unit_id)
        if u and dfhack.units.isCitizen(u, true) and not dfhack.units.isDead(u) then
            r[#r + 1] = { id = a.id, en_route = a.assigned_army_controller_id >= 0, nom = dfhack.df2utf(dfhack.units.getReadableName(u)) }
        end
    end
    return r, prevu
end

local function ecran_monde()
    local v = dfhack.gui.getDFViewscreen(true)
    return df.viewscreen_worldst:is_instance(v) and v or nil
end
local function cliquer(v, x, y)
    local g, e = df.global.gps, df.global.enabler
    g.mouse_x, g.mouse_y = x, y
    g.precise_mouse_x, g.precise_mouse_y = x * g.tile_pixel_x + 2, y * g.tile_pixel_y + 2
    e.mouse_focus = true
    e.tracking_on, e.mouse_lbut, e.mouse_lbut_down = 1, 1, 1
    require('gui').simulateInput(v, '_MOUSE_L', '_MOUSE_L_DOWN')
    e.mouse_lbut, e.mouse_lbut_down = 0, 0
end

local function ville_proche(civ)
    local fort, mieux, dist = df.world_site.find(df.global.plotinfo.site_id)
    for _, st in ipairs(df.global.world.world_data.sites) do
        if st.civ_id == civ then
            local d = math.max(math.abs(st.pos.x - fort.pos.x), math.abs(st.pos.y - fort.pos.y))
            if not dist or d < dist then mieux, dist = st, d end
        end
    end
    return mieux
end

local TOPIQUES = { guerre = 'DeclareWar', alliance = 'SeekAlliance', paix = 'RequestPeace', contact = 'OpenTrade', commerce = 'ImproveTrade' }
local REFUS = {
    NO_CIVILIZATION_MILITARY_GOALS_HF = { fr = 'votre peuple n\'a personne pour décider d\'une alliance (il faut un chef militaire)', en = 'your people have no one to decide on an alliance (a military leader is needed)' },
    NO_MILITARY_GOALS_HF = { fr = 'il vous faut un chef militaire', en = 'you need a military leader' },
    ALREADY_IN_CONTACT = { fr = 'vous êtes déjà en contact', en = 'you are already in contact' },
    ALREADY_AT_WAR = { fr = 'vous êtes déjà en guerre', en = 'you are already at war' },
    ALREADY_HAVE_PEACE = { fr = 'vous êtes déjà en paix', en = 'you are already at peace' },
    ALREADY_HAVE_ALLIANCE = { fr = 'vous êtes déjà alliés', en = 'you are already allies' },
    ALREADY_TRADING = { fr = 'vous commercez déjà ensemble', en = 'you already trade together' },
    NOT_TRADING = { fr = 'prenez d\'abord contact avec eux', en = 'make contact with them first' },
    AT_WAR = { fr = 'vous êtes en guerre', en = 'you are at war' },
    CANNOT_COMMUNICATE = { fr = 'impossible de se comprendre', en = 'you cannot understand each other' },
    HOSTILE_ENTITY = { fr = 'ce peuple est trop hostile', en = 'this people is too hostile' },
    INACCESSIBLE = { fr = 'aucun chemin ne mène chez eux', en = 'no path leads to them' },
}
local AUTRE_REFUS = { fr = 'refusé par le jeu', en = 'refused by the game' }

-- Le jeu réagit à un clic une ou deux images plus tard : on attend l'effet voulu, 30 images au plus.
local function attendre(vrai, oui, non, n)
    n = n or 0
    local ok, r = pcall(vrai)
    if not ok then return non() end
    if r then return oui() end
    if n >= 30 then return non() end
    dfhack.timeout(1, 'frames', function() attendre(vrai, oui, non, n + 1) end)
end

-- Envoie un émissaire. fini(ok, message {fr, en}) est appelé quand le jeu a répondu.
function envoyer(acte, civ, messager, fini)
    local v, ville = ecran_monde(), ville_proche(civ)
    local MODE, OKAY = df.world_view_mode_type, df.world_new_mission_type.OKAY
    local function echec(fr, en) return fini(false, { fr = fr, en = en }) end
    if not v or v.view_mode ~= MODE.NORMAL then return echec('Ouvrez d\'abord la carte du monde.', 'Open the world map first.') end
    if not ville then return echec('Ce peuple n\'a aucune ville connue.', 'This people has no known town.') end
    local g, n = df.global.gps, #v.army_controller
    local sujet = df.meeting_topic[TOPIQUES[acte]]
    local function rendre_carte() if ecran_monde() then ecran_monde().view_mode = MODE.NORMAL end end
    local function rate(fr, en) return function() rendre_carte(); echec(fr, en) end end
    -- Retire la mission ouverte par le bouton du jeu, puis explique pourquoi.
    local function annuler(fr, en)
        cliquer(v, g.dimx - 7, 2)
        attendre(function() return #v.army_controller == n end, rate(fr, en), rate(fr, en))
    end
    local function remplir()
        local raison = v.diplomacy_topic[sujet]
        if raison ~= OKAY then
            local r = REFUS[df.world_new_mission_type[raison]] or AUTRE_REFUS
            return annuler('Impossible : ' .. r.fr .. '.', 'Not possible: ' .. r.en .. '.')
        end
        local c, rang, but = v.army_controller[n]
        for i = 0, #v.messenger_epp - 1 do
            if v.messenger_epp[i].id == messager and v.messenger_epp[i].assigned_army_controller_id < 0 then rang = i end
        end
        for _, x in pairs(c.data) do if df.ac_goal_diplomacyst:is_instance(x) then but = x; break end end
        if not rang or not but then return annuler('Ce messager est déjà en route.', 'This messenger is already on the way.') end
        but.topic:insert('#', sujet); but.topic_id1:insert('#', civ); but.topic_id2:insert('#', -1)
        c.assigned_epp_entity_id:insert('#', v.messenger_ent[rang].id)
        c.assigned_epp_epp_id:insert('#', messager)
        v.messenger_epp[rang].assigned_army_controller_id = c.id   -- sans lui, le messager ne se met jamais en route
        rendre_carte()
        fini(true, { fr = 'L\'émissaire se prépare à partir. Vous serez averti à son retour.', en = 'The envoy is getting ready to leave. You will be told when they return.' })
    end
    -- Page « nouvelle mission » du jeu, ouverte sur la ville voulue avec la seule ligne « Diplomatie » (la dernière).
    -- Le clic sur la carte n'est pas fiable : il dépend de la souris, du zoom et des fenêtres d'autres mods.
    local dernier = #v.new_mission - 1
    v.focus_ax, v.focus_ay, v.focus_site = ville.pos.x, ville.pos.y, ville
    for i = 0, dernier do v.new_mission[i] = df.world_new_mission_type.NOT_DISPLAYED end
    v.new_mission[dernier] = OKAY
    v.view_mode = MODE.NEW_MISSION
    cliquer(v, g.dimx - 6, 6)
    attendre(function() return v.view_mode == MODE.MISSION_DETAILS and #v.army_controller == n + 1
            and v.army_controller[n].goal == df.army_controller_goal_type.DIPLOMACY end, remplir,
        rate('Le jeu n\'a pas ouvert la mission.', 'The game did not open the mission.'))
end

-- Ouvre la page de mission du jeu sur un lieu, réglée sur ce qu'on veut y faire : le joueur y coche ses escouades.
local LIGNE_RAID = 2   -- ligne du menu
local BUTS = {         -- hauteur du bouton, invasion_intent qu'il écrit (relevés en jeu)
    prendre = { 21, 2, { fr = 'Conquérir et occuper', en = 'Conquer and occupy' } }, raser = { 12, 0, { fr = 'Raser', en = 'Raze' } }, piller = { 6, 4, { fr = 'Raid', en = 'Raid' } },
}
function attaquer(ville, fini, sorte)
    local vise = BUTS[sorte or 'prendre']
    local v, st = ecran_monde(), df.world_site.find(ville)
    local MODE, T = df.world_view_mode_type, df.world_new_mission_type
    local function echec(fr, en) return fini(false, { fr = fr, en = en }) end
    if not st or not v or v.view_mode ~= MODE.NORMAL then return echec('Ouvrez d\'abord la carte du monde.', 'Open the world map first.') end
    local g, n, but = df.global.gps, #v.army_controller
    v.focus_ax, v.focus_ay, v.focus_site = st.pos.x, st.pos.y, st
    for i = 0, #v.new_mission - 1 do v.new_mission[i] = T.NOT_DISPLAYED end
    v.new_mission[LIGNE_RAID] = T.OKAY
    v.view_mode = MODE.NEW_MISSION
    cliquer(v, g.dimx - 6, 6)
    attendre(function()
        if v.view_mode ~= MODE.MISSION_DETAILS or #v.army_controller ~= n + 1 then return false end
        for _, x in pairs(v.army_controller[n].data) do if df.army_controller_goal_site_invasionst:is_instance(x) then but = x; break end end
        return but
    end, function()
        cliquer(v, g.dimx - 6, vise[1])
        attendre(function() return but.invasion_intent == vise[2] end, function()
            fini(true, { fr = 'Cochez les escouades à envoyer.', en = 'Tick the squads to send.' })
        end, function() fini(true, { fr = 'Choisissez « ' .. vise[3].fr .. ' », puis les escouades.', en = 'Choose "' .. vise[3].en .. '", then the squads.' }) end)
    end, function()
        if ecran_monde() then ecran_monde().view_mode = MODE.NORMAL end
        echec('Le jeu n\'a pas ouvert la mission.', 'The game did not open the mission.')
    end)
end

-- Module -----------------------------------------------------------------------------------------------------------
local LARGEUR = 19
local BOUTON = { fr = 'Royaume', en = 'Realm' }
local function place() return df.global.gps.dimx - LARGEUR - 1, df.global.gps.dimy - 27 end   -- juste au-dessus de « Votre fort »
local function carte_libre() local v = ecran_monde(); return v and v.view_mode == df.world_view_mode_type.NORMAL and acces.pret() end
local function dessus()
    local x, y = dfhack.screen.getMousePos()
    local bx, by = place()
    return x and x >= bx and x < bx + LARGEUR and y >= by and y < by + 3
end
local vu

registre.enregistrer({
    id = 'royaume', volet = 'contenu',
    nom = { fr = 'Royaume : relations, émissaires et villes', en = 'Realm: relations, envoys and towns' },
    vues = { 'world' }, intervalle = 60,
    demarrer = function() tout_oublier(); vu = nil end,
    arreter = function()
        if not acces.pret() then return end
        local g = df.historical_entity.find(df.global.plotinfo.group_id)
        if g then retirer_charge(g); garder() end
    end,
    evenement = function(code) if code == SC_WORLD_LOADED or code == SC_WORLD_UNLOADED or code == SC_MAP_LOADED then tout_oublier(); vu = nil end end,
    tick = function()
        if not acces.pret() then return end
        local j = df.global.cur_year * 336 + math.floor(df.global.cur_year_tick / 1200)
        if j ~= vu then vu = j; Mi.jour(); jour(); V.jour(); Rt.jour(); C.jour(); P.jour() end
    end,
    dessiner = function()
        if not carte_libre() then return end
        local x, y = place()
        local V = reqscript('tradfr/socle/vitrine')
        V.sur_jeu(x, y, LARGEUR, 3):bouton{ x = 0, y = 0, w = LARGEUR, texte = V.texte(BOUTON), icone = 'couronne' }
    end,
    clic = function(touches)
        if touches._MOUSE_L and carte_libre() and dessus() then dfhack.run_script('gui/tradfr-royaume'); return true end
        return false
    end,
})
