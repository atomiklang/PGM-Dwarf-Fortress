--@module = true
-- TradFr — Missions pour les voisins : protéger un village, aider un allié, se louer comme compagnie libre.
-- Ce sont de vraies expéditions du jeu : il fait voyager, se battre et rentrer les escouades. PGM propose, vérifie et paie.
-- Appelé une fois par jour par le module Royaume, avant lui.

local L = reqscript('tradfr/modules/contenu/missions-logique')
local C = reqscript('tradfr/modules/contenu/commerce')
local P = reqscript('tradfr/modules/contenu/prets')
local N = reqscript('tradfr/modules/contenu/nouvelles')
local CLE = 'tradfr/missions'
memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}
local SORTES = { camp = true, taniere = true, renfort = true, mercenaire = true }

local E
function oublier() E = nil end
local function entier(x) x = tonumber(x); return x and math.floor(x) end
local function etat()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    m = ok and type(m) == 'table' and m or {}
    E = { saison = entier(m.saison), suivant = entier(m.suivant) or 1, libre = m.libre == true, liste = {}, paix = {} }
    for id, j in pairs(type(m.paix) == 'table' and m.paix or {}) do if entier(id) and entier(j) then E.paix[entier(id)] = entier(j) end end
    for _, x in pairs(type(m.liste) == 'table' and m.liste or {}) do
        if type(x) == 'table' and SORTES[x.sorte] and entier(x.id) and entier(x.client) and entier(x.ville) and entier(x.cible) and entier(x.force) and entier(x.prime) and (entier(x.contre) or x.sorte == 'camp' or x.sorte == 'taniere') then
            E.liste[#E.liste + 1] = { id = entier(x.id), sorte = x.sorte, client = entier(x.client), ville = entier(x.ville), cible = entier(x.cible), contre = entier(x.contre), force = entier(x.force),
                distance = entier(x.distance) or 0, prime = entier(x.prime), etat = x.etat == 'acceptee' and 'acceptee' or 'offre', avant = entier(x.avant), partis = entier(x.partis), rappele = x.rappele == true, deja = x.deja == true }
        end
    end
    table.sort(E.liste, function(a, b) return a.id < b.id end)
    return E
end
local function garder()
    local p = {}
    for id, j in pairs(E.paix) do p[tostring(id)] = j end
    memoire.garder({ saison = E.saison, suivant = E.suivant, libre = E.libre, liste = E.liste, paix = p })
end
local function T(fr, en) return { fr = fr, en = en } end

local ANNONCES = {
    offre = T('%s vous demande de l\'aide. Réponse dans l\'écran Royaume, onglet Missions.', '%s asks for your help. Answer in the Realm screen, Missions tab.'),
    reussie = T('Mission accomplie pour %s : %d de valeur en pièces vous attendent.', 'Mission accomplished for %s: %d worth of coins await you.'),
    pas_finie = T('Votre troupe est rentrée, mais la menace qui pèse sur %s est toujours là. Vous pouvez repartir.', 'Your troop is back, but the threat to %s remains. You can set out again.'),
    levee = T('La menace qui pesait sur %s a disparu sans vous.', 'The threat to %s is gone without you.'),
    manque = T('Vous n\'avez pas aidé %s comme promis. Votre relation en souffre.', 'You did not help %s as promised. Your relations suffer.'),
    guerre = T('La guerre met fin à votre mission pour %s.', 'War ends your mission for %s.'),
    rappel = T('Votre promesse à %s : il reste %d jours.', 'Your promise to %s: %d days left.'),
    plus_libre = T('Vous êtes en guerre contre %s : votre fort n\'est plus une compagnie libre.', 'You are at war with %s: your fort is no longer a free company.'),
}
local COULEUR = { offre = 14, reussie = 10, pas_finie = 14, levee = 7, manque = 12, guerre = 7, rappel = 14, plus_libre = 12 }
local GRAVE = { manque = true, rappel = true, plus_libre = true }
local function dire(quoi, civ, n)
    local a, nom = ANNONCES[quoi], C.acces.nom(civ)
    N.publier('diplomatie', (a[C.acces.langue()] or a.en):gsub('%%[sd]', function(x) return x == '%s' and nom or tostring(n) end), COULEUR[quoi], GRAVE[quoi])
end

-- Compagnie libre ----------------------------------------------------------------------------------------------------
function libre() return etat().libre end
function pourquoi_pas_libre()
    if not acces.droits().libre then return acces.pourquoi(3) end
    local civ = acces.ennemi()
    return civ and T('Impossible en temps de guerre : faites d\'abord la paix.', 'Not possible in wartime: make peace first.') or nil
end
function changer_libre(oui)
    local non = oui and pourquoi_pas_libre()
    if non then return false, non end
    etat().libre = oui
    garder()
    return true, oui and T('Votre fort loue ses soldats à qui paie, sans prendre parti.', 'Your fort hires out its soldiers to whoever pays, without taking sides.') or T('Votre fort reprend sa place parmi les peuples.', 'Your fort takes its place among the peoples again.')
end
-- Ce peuple a été attaqué sous contrat : ce n'est pas une guerre à nous.
function neutre(civ) return etat().paix[civ] ~= nil end
-- Sauf si nous étions déjà en guerre avec lui avant le départ : cette guerre-là reste la nôtre. Vrai si la réponse a changé.
local function noter_guerre(m)
    if m.sorte ~= 'mercenaire' or neutre(m.contre) then return false end
    local avant = m.deja
    m.deja = acces.deja_en_guerre(m.contre)
    return m.deja ~= avant
end

-- Missions -----------------------------------------------------------------------------------------------------------
local function trouver(id) for i, m in ipairs(etat().liste) do if m.id == id then return m, i end end end
local function retirer(m) local _, i = trouver(m.id); if i then table.remove(etat().liste, i) end end
function liste()
    local r, j = {}, acces.date()
    for i, m in ipairs(etat().liste) do
        local x = acces.decrire(m)
        for k, v in pairs(m) do x[k] = v end
        x.reste = m.avant and math.max(0, m.avant - j) or L.DELAI
        x.soldats, x.niveau, x.risque, x.gain, x.en_route = L.soldats(m.force), L.niveau(m.force), L.risque(m.force), L.gain(m.sorte, libre()), m.partis ~= nil
        r[i] = x
    end
    return r
end
-- On ne confie une mission qu'à un chef de milice à la hauteur.
function permise(m) local d = acces.droits(); return L.risque(m.force) <= d.risque and (m.sorte ~= 'renfort' or d.allies == true) end
function accepter(id)
    local m = trouver(id)
    if not m or m.etat ~= 'offre' then return false, T('Cette offre n\'est plus là.', 'This offer is gone.') end
    local non = not permise(m) and acces.pourquoi(L.rang(m))
    if non then return false, non end
    m.etat, m.avant = 'acceptee', acces.date() + L.DELAI
    noter_guerre(m)
    garder()
    return true, T('Mission acceptée. Envoyez une escouade quand elle est prête.', 'Mission accepted. Send a squad when it is ready.')
end
function refuser(id)
    local m = trouver(id)
    if not m or m.etat ~= 'offre' then return false, T('Cette offre n\'est plus là.', 'This offer is gone.') end
    retirer(m); garder()
    return true, T('Demande refusée. Cela ne coûte rien.', 'Request declined. It costs nothing.')
end

local function rentree(m, civs)
    local e, reste = etat(), acces.force(m)
    local part = m.partis > 0 and acces.rentres(m) / m.partis or 0
    if not L.reussie(m, reste, part) then
        m.partis = nil
        dire('pas_finie', m.client)
        return
    end
    local verse = P.acces.pieces(m.client, m.prime)
    if not verse then return end   -- personne au fort : payé dès que quelqu'un peut recevoir
    retirer(m)
    acces.apprendre()
    acces.relation(m.client, 'mission', L.gain(m.sorte, e.libre))
    if m.sorte == 'mercenaire' then acces.relation(m.contre, 'mission_contre', L.CONTRE) end
    dire('reussie', m.client, verse)
end
function jour()
    if not acces.pret() then return end
    local e, j, s = etat(), acces.date()
    local dehors, change = acces.expeditions(), false
    for i = #e.liste, 1, -1 do
        local m = e.liste[i]
        local n = dehors[m.cible]
        if C.acces.en_guerre(m.client) then
            table.remove(e.liste, i); change = true
            if m.etat == 'acceptee' then dire('guerre', m.client) end
        elseif m.etat == 'acceptee' then
            if not n and not m.partis and noter_guerre(m) then change = true end
            if n and not m.partis then
                m.partis, change = n, true
                acces.compter(m)
            end
            if n and m.sorte == 'mercenaire' and not m.deja then e.paix[m.contre], change = j + 28, true end
            if m.partis and not n then rentree(m); change = true
            elseif not m.partis and (m.sorte == 'camp' or m.sorte == 'taniere') and acces.force(m) == 0 then table.remove(e.liste, i); change = true; dire('levee', m.client)
            elseif not m.partis and m.avant < j then
                table.remove(e.liste, i); change = true
                acces.relation(m.client, 'mission_manque', L.MANQUE)
                dire('manque', m.client)
            elseif not m.partis and not m.rappele and m.avant - j <= 28 then m.rappele, change = true, true; dire('rappel', m.client, m.avant - j) end
        end
    end
    for civ, fin in pairs(e.paix) do   -- le jeu y voit une guerre : on la referme, le contrat n'engage que le client
        acces.apaiser(civ)
        if fin < j then e.paix[civ] = nil; change = true end
    end
    local ennemi = e.libre and acces.ennemi()
    if ennemi then e.libre, change = false, true; dire('plus_libre', ennemi) end
    if e.saison ~= s then
        local premiere = e.saison == nil
        e.saison, change = s, true
        for i = #e.liste, 1, -1 do if e.liste[i].etat == 'offre' then table.remove(e.liste, i) end end
        if not premiere then
            local prises = {}
            for _, m in ipairs(e.liste) do prises[m.cible] = true end
            local possibles, droits = {}, acces.droits()
            for _, c in ipairs(#e.liste < L.au_plus(e.libre) and acces.candidats(e.libre) or {}) do if permise(c) then possibles[#possibles + 1] = c end end
            local d = L.demande(possibles, #e.liste, prises, e.libre, acces.hasard)
            if d then
                d.prime = math.floor(d.prime * droits.prime)
                d.id, d.etat, e.suivant = e.suivant, 'offre', e.suivant + 1
                e.liste[#e.liste + 1] = d
                dire('offre', d.client)
            end
        end
    end
    if change then garder() end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
local function royaume() return reqscript('tradfr/modules/contenu/royaume') end
local function lieux() return reqscript('tradfr/modules/contenu/lieux') end
local function postes() return reqscript('tradfr/modules/contenu/postes') end
function acces.droits() return (postes().droits('missions')) end
function acces.pourquoi(rang) return postes().pourquoi('missions', rang) end
function acces.apprendre() postes().apprendre('missions') end
function acces.pret() return royaume().acces.pret() end
function acces.date() return C.acces.date() end
function acces.hasard() return math.random() end
function acces.relation(civ, motif, de) royaume().bouger(civ, motif, de) end
function acces.ennemi()
    local r
    for id, c in pairs(royaume().acces.monde().civs) do if c.etat == 'guerre' and not etat().paix[id] and (not r or id < r) then r = id end end
    return r
end
function acces.apaiser(civ) royaume().apaiser(civ) end
function acces.deja_en_guerre(civ) return royaume().en_guerre_avec(civ) end
function acces.force(m)
    if m.sorte == 'camp' or m.sorte == 'taniere' then return lieux().force(m.cible) end
    return m.force
end
-- Expéditions du fort : { [lieu visé] = nombre de soldats }.
function acces.expeditions()
    local r, fort = {}, df.global.plotinfo.group_id
    for _, c in ipairs(df.global.world.army_controllers.all) do
        if c.goal == df.army_controller_goal_type.SITE_INVASION and c.entity_id == fort and #c.assigned_squads > 0 then
            local n = 0
            for _, id in ipairs(c.assigned_squads) do
                local q = df.squad.find(id)
                for _, p in ipairs(q and q.positions or {}) do if p.occupant >= 0 then n = n + 1 end end
            end
            r[c.site_id] = math.max(1, n)
        end
    end
    return r
end
-- Qui est parti : gardé le temps de la mission, pour compter ceux qui rentrent.
local partis = {}
function acces.compter(m)
    local l, fort = {}, df.global.plotinfo.group_id
    for _, c in ipairs(df.global.world.army_controllers.all) do
        if c.site_id == m.cible and c.entity_id == fort then
            for _, id in ipairs(c.assigned_squads) do
                local q = df.squad.find(id)
                for _, p in ipairs(q and q.positions or {}) do if p.occupant >= 0 then l[#l + 1] = p.occupant end end
            end
        end
    end
    partis[m.id] = l
end
function acces.rentres(m)
    local l = partis[m.id]
    if not l then return m.partis end   -- partie rechargée entre-temps : on ne sait plus qui, on ne pénalise pas
    local n = 0
    for _, id in ipairs(l) do local h = df.historical_figure.find(id); if h and h.died_year < 0 then n = n + 1 end end
    return n
end
function acces.candidats(compagnie)
    local r, monde, X = {}, royaume().acces.monde().civs, lieux()
    local dangers, villes = X.menaces(), X.villes()
    for civ, c in pairs(monde) do
        local v = villes[civ]
        if v and c.etat ~= 'guerre' and royaume().note(civ) >= (compagnie and L.NOTE_LIBRE or L.NOTE) then
            for _, d in ipairs(dangers) do
                for _, st in ipairs(v) do
                    if d.distance <= 25 and math.max(math.abs(d.x - st.x), math.abs(d.y - st.y)) <= 6 then
                        r[#r + 1] = { sorte = d.sorte, client = civ, ville = st.id, cible = d.id, force = d.force, distance = d.distance }
                        break
                    end
                end
            end
            for e in pairs(c.ennemis) do
                local sorte = compagnie and 'mercenaire' or c.etat == 'alliee' and 'renfort'   -- une compagnie libre se bat pour l'argent, pas pour une alliance
                local cible = villes[e] and villes[e][1]   -- la plus proche du fort
                if sorte and cible and cible.distance <= 30 and not (monde[e] and monde[e].etat == 'alliee') then
                    r[#r + 1] = { sorte = sorte, client = civ, ville = v[1].id, cible = cible.id, contre = e, force = math.min(40, 6 + math.ceil(cible.habitants / 12)), distance = cible.distance }
                end
            end
        end
    end
    table.sort(r, function(a, b) if a.cible ~= b.cible then return a.cible < b.cible end return a.client < b.client end)
    return r
end
function acces.decrire(m)
    local X = lieux()
    return { nom_client = C.acces.nom(m.client), nom_ville = X.nom(m.ville), nom_cible = X.nom(m.cible), nom_contre = m.contre and C.acces.nom(m.contre) or nil, bete = m.sorte == 'taniere' and X.bete(m.cible) or nil }
end
