--@module = true
-- TradFr — Commandes et contrats avec les peuples voisins.
-- Commande : on paie avec ce qui est au dépôt de commerce, le lot arrive quelques jours plus tard.
-- Contrat : un voisin demande un lot avant une date et paie avec ses marchandises. Appelé une fois par jour par le module Royaume.

local L = reqscript('tradfr/modules/contenu/commerce-logique')
local R = reqscript('tradfr/modules/contenu/reserves')
local RL = reqscript('tradfr/modules/contenu/reserves-logique')
local VL = reqscript('tradfr/modules/contenu/villes-logique')
local N = reqscript('tradfr/modules/contenu/nouvelles')
local CLE = 'tradfr/commerce'
memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}

-- Mémoire ----------------------------------------------------------------------------------------------------------
local E
function oublier() E = nil end
local function entier(x) x = tonumber(x); return x and math.floor(x) end
local function liste_de(t)
    local cles, r = {}, {}
    for k, v in pairs(type(t) == 'table' and t or {}) do if tonumber(k) then cles[#cles + 1] = { tonumber(k), v } end end
    table.sort(cles, function(a, b) return a[1] < b[1] end)
    for i, x in ipairs(cles) do r[i] = x[2] end
    return r
end
local function lot(t)
    if type(t) ~= 'table' or not RL.BIENS[t.cle] then return nil end
    local v = liste_de(t.variete)
    for i = 1, 4 do v[i] = entier(v[i]); if not v[i] then return nil end end
    local n = entier(t.objets)
    return n and n > 0 and { cle = t.cle, objets = n, variete = v } or nil
end
local function etat()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    m = ok and type(m) == 'table' and m or {}
    E = { commandes = {}, contrats = {}, saison = entier(m.saison) }
    for _, c in ipairs(liste_de(m.commandes)) do
        local l = type(c) == 'table' and lot(c.lot)
        if l and entier(c.civ) and entier(c.ville) and entier(c.arrive) then E.commandes[#E.commandes + 1] = { civ = entier(c.civ), ville = entier(c.ville), arrive = entier(c.arrive), trajet = entier(c.trajet), perte = entier(c.perte) or 0, lot = l } end
    end
    for _, c in ipairs(liste_de(m.contrats)) do
        local l = type(c) == 'table' and lot(c.paie)
        if l and RL.BIENS[c.cle] and entier(c.civ) and entier(c.ville) and entier(c.unites) and entier(c.avant) then
            E.contrats[#E.contrats + 1] = { civ = entier(c.civ), ville = entier(c.ville), cle = c.cle, unites = entier(c.unites), avant = entier(c.avant), accepte = c.accepte == true, rappele = c.rappele == true, paie = l }
        end
    end
    return E
end
local function garder() memoire.garder({ commandes = E.commandes, contrats = E.contrats, saison = E.saison }) end

function commandes() return etat().commandes end
function contrats() return etat().contrats end   -- proposés (accepte = false) et acceptés

-- Textes -----------------------------------------------------------------------------------------------------------
NOMS = {
    bars = { fr = 'barres de métal', en = 'metal bars' }, weapons = { fr = 'armes', en = 'weapons' }, armour = { fr = 'armures', en = 'armor' }, ammunition = { fr = 'munitions', en = 'ammunition' },
    meat = { fr = 'viande', en = 'meat' }, crops = { fr = 'récoltes', en = 'crops' }, cheese = { fr = 'fromage', en = 'cheese' }, wood = { fr = 'bois', en = 'wood' }, stone = { fr = 'pierre', en = 'stone' },
    leather = { fr = 'cuir', en = 'leather' }, cloth = { fr = 'étoffe', en = 'cloth' }, cut_gems = { fr = 'gemmes taillées', en = 'cut gems' }, crafts = { fr = 'objets d\'artisanat', en = 'crafts' },
}
local ANNONCES = {
    commande = { fr = 'Commande passée à %s : %s. Arrivée dans %s jour(s).', en = 'Order placed with %s: %s. It arrives in %s day(s).', couleur = 7 },
    attaquee = { fr = 'Le convoi de %s a été attaqué en route : %s perdues. Une route ou une muraille le protégerait.', en = 'The convoy from %s was attacked on the way: %s lost. A road or a wall would protect it.', couleur = 12 },
    livree = { fr = 'La commande de %s est arrivée : %s.', en = 'The order from %s has arrived: %s.', couleur = 10 },
    perdue = { fr = 'La guerre a emporté votre commande à %s : %s.', en = 'War has cost you your order with %s: %s.', couleur = 12, grave = true },
    propose = { fr = '%s vous propose un contrat : %s. Réponse dans l\'écran Royaume, onglet Commerce.', en = '%s offers you a contract: %s. Answer in the Realm screen, Trade tab.', couleur = 14 },
    tenu = { fr = 'Contrat tenu avec %s. Vous recevez : %s.', en = 'Contract fulfilled with %s. You receive: %s.', couleur = 10 },
    manque = { fr = 'Contrat manqué avec %s : %s. Votre relation en souffre.', en = 'Contract missed with %s: %s. Your relations suffer.', couleur = 12, grave = true },
    rappel = { fr = 'Contrat avec %s : %s. Il reste %s jour(s).', en = 'Contract with %s: %s. %s day(s) left.', couleur = 14, grave = true },
    rompu = { fr = 'La guerre met fin au contrat avec %s : %s.', en = 'War ends the contract with %s: %s.', couleur = 7 },
}
local function dire(quoi, civ, cle, unites, jours)
    local langue, a = acces.langue(), ANNONCES[quoi]
    local valeurs = { acces.nom(civ), unites .. ' ' .. (NOMS[cle][langue] or NOMS[cle].en), tostring(jours or '') }
    local i = 0
    local s = (a[langue] or a.en):gsub('%%s', function() i = i + 1; return valeurs[i] end)
    N.publier('commerce', s, a.couleur, a.grave)
end
local function unites(l) return l.objets * RL.BIENS[l.cle].pile end
local function T(fr, en) return { fr = fr, en = en } end

-- Commandes ----------------------------------------------------------------------------------------------------------
-- Ce que ce voisin vend cette saison : { { cle, variete, valeur, prix (un objet), max } }, trié par nom de marchandise.
function offres(v)
    local r, d = {}, acces.droits()
    for cle, b in pairs(v.biens) do
        local max = math.min(d.objets, L.disponible(cle, b.stock))
        if max > 0 then r[#r + 1] = { cle = cle, variete = b.variete, valeur = b.valeur, max = max, prix = math.ceil(L.prix(b.valeur, cle, b.stock, v.habitants, v.note, 1) * d.prix) } end
    end
    table.sort(r, function(a, b) return a.cle < b.cle end)
    return r
end
local function voisin(civ) for _, v in ipairs(acces.voisins()) do if v.civ == civ then return v end end end

-- Valeur de ce que le dépôt contient, ce qui serait donné pour ce prix (nil si trop peu), ce que cela coûte, et la monnaie rendue sur une pile de pièces.
function payer_avec(prix)
    local objets, total = {}, 0
    for i, o in ipairs(acces.depot()) do objets[i] = { id = o.id, poids = o.valeur, premier = o.piece }; total = total + o.valeur end
    local ids, somme = L.choisir(objets, prix)
    if not ids then return total end
    local trop, donnes = somme - prix, {}
    for _, id in ipairs(ids) do donnes[id] = true end
    for _, o in ipairs(objets) do if trop > 0 and donnes[o.id] and o.premier and o.poids > trop then return total, ids, prix, trop end end
    return total, ids, somme, 0
end
function commander(civ, cle, objets)
    local e, v, d = etat(), voisin(civ), acces.droits()
    if d.commandes == 0 then return false, acces.pourquoi(1) end
    if d.commandes == 1 and #e.commandes == 1 then return false, acces.pourquoi(3) end
    if #e.commandes >= L.MAX_COMMANDES then return false, T('Deux commandes sont déjà en route : attendez-en une.', 'Two orders are already on their way: wait for one.') end
    local o
    for _, x in ipairs(v and offres(v) or {}) do if x.cle == cle then o = x end end
    if not o or objets < 1 or objets > o.max then return false, T('Cette ville ne peut plus vous vendre ce lot.', 'This town can no longer sell you this lot.') end
    if not acces.a_un_depot() then return false, T('Il vous faut un dépôt de commerce terminé.', 'You need a finished trade depot.') end
    local _, ids, _, rendu = payer_avec(o.prix * objets)
    if not ids then return false, T('Le dépôt ne contient pas assez de marchandises pour payer.', 'The depot does not hold enough goods to pay.') end
    if not R.prendre(v.ville, cle, objets * RL.BIENS[cle].pile) then return false, T('Cette ville ne peut plus vous vendre ce lot.', 'This town can no longer sell you this lot.') end
    acces.donner(ids, rendu)
    local jours, perte = acces.depart(v.ville, v.distance, objets)
    e.commandes[#e.commandes + 1] = { civ = civ, ville = v.ville, arrive = acces.date() + jours, trajet = jours, perte = perte, lot = { cle = cle, objets = objets, variete = o.variete } }
    garder()
    acces.apprendre()
    dire('commande', civ, cle, objets * RL.BIENS[cle].pile, jours)
    return true, T('Commande passée. Elle arrivera au dépôt.', 'Order placed. It will arrive at the depot.')
end

-- Contrats -----------------------------------------------------------------------------------------------------------
-- Unités de cette marchandise au dépôt, et objets à donner (nil si trop peu). Les moins chers d'abord à quantité égale.
function au_depot(contrat)
    local objets, total = {}, 0
    for _, o in ipairs(acces.depot()) do
        if o.cle == contrat.cle then objets[#objets + 1] = { id = o.id, poids = o.unites, valeur = o.valeur }; total = total + o.unites end
    end
    table.sort(objets, function(a, b) return a.valeur < b.valeur end)
    for i, o in ipairs(objets) do o.vrai, o.id = o.id, i end   -- le rang départage : le moins cher part d'abord
    local rangs, ids = L.choisir(objets, contrat.unites), {}
    if not rangs then return total end
    for i, k in ipairs(rangs) do ids[i] = objets[k].vrai end
    return total, ids
end
-- Un contrat ne se signe qu'avec un courtier assez habile ; une fois signé, tout le monde peut le livrer.
function accepter(c)
    if c.accepte then return true end
    local non = acces.droits().contrats == 0 and acces.pourquoi(2)
    if non then return false, non end
    c.accepte = true
    garder()
    return true, T('Contrat accepté. Faites porter le lot au dépôt.', 'Contract accepted. Have the lot brought to the depot.')
end
local function retirer(liste, x) for i = #liste, 1, -1 do if liste[i] == x then table.remove(liste, i) end end end
function refuser(c) if not c.accepte then retirer(etat().contrats, c); garder() end end
function livrer(c)
    local _, ids = au_depot(c)
    if not ids then return false, T('Le dépôt ne contient pas encore tout le lot demandé.', 'The depot does not hold the whole lot yet.') end
    local n = acces.poser(c.ville, c.paie)
    if not n or n == 0 then return false, T('Le paiement n\'a pas pu arriver : vous gardez votre lot.', 'The payment could not arrive: you keep your lot.') end
    acces.donner(ids)
    retirer(etat().contrats, c)
    garder()
    acces.apprendre()
    acces.relation(c.civ, 'contrat', L.TENU)
    dire('tenu', c.civ, c.paie.cle, n * RL.BIENS[c.paie.cle].pile)
    return true, T('Contrat tenu : le paiement est au dépôt.', 'Contract fulfilled: the payment is at the depot.')
end

-- Une fois par jour ----------------------------------------------------------------------------------------------------
function jour()
    if not acces.pret() then return end
    local e, j, s, change = etat(), acces.date()
    for i = #e.commandes, 1, -1 do
        local c = e.commandes[i]
        if acces.en_guerre(c.civ) then
            table.remove(e.commandes, i); change = true
            dire('perdue', c.civ, c.lot.cle, unites(c.lot))
        elseif c.arrive <= j then
            local perte, pile = math.min(c.perte or 0, c.lot.objets), RL.BIENS[c.lot.cle].pile
            local reste = c.lot.objets - perte
            local n = reste == 0 and 0 or acces.poser(c.ville, { cle = c.lot.cle, objets = reste, variete = c.lot.variete })
            if n and (n > 0 or reste == 0) then   -- personne pour recevoir : elle attend
                table.remove(e.commandes, i); change = true
                if perte > 0 then dire('attaquee', c.civ, c.lot.cle, perte * pile) end
                if n > 0 then dire('livree', c.civ, c.lot.cle, n * pile) end
            end
        end
    end
    for i = #e.contrats, 1, -1 do
        local c = e.contrats[i]
        if acces.en_guerre(c.civ) then
            table.remove(e.contrats, i); change = true
            if c.accepte then dire('rompu', c.civ, c.cle, c.unites) end
        elseif c.avant < j then
            table.remove(e.contrats, i); change = true
            if c.accepte then acces.relation(c.civ, 'contrat_manque', L.MANQUE); dire('manque', c.civ, c.cle, c.unites) end
        elseif c.accepte and not c.rappele and c.avant - j <= L.RAPPEL then
            c.rappele = true; change = true
            dire('rappel', c.civ, c.cle, c.unites, c.avant - j)
        end
    end
    if e.saison ~= s then
        local premiere = e.saison == nil   -- pas de demande le jour même de l'arrivée
        e.saison, change = s, true
        for i = #e.contrats, 1, -1 do if not e.contrats[i].accepte then table.remove(e.contrats, i) end end   -- offre laissée sans réponse
        if not premiere and #e.contrats < acces.droits().contrats then
            local voisins = acces.voisins()
            local d = L.demande(voisins, #e.contrats, acces.nains(), acces.hasard)
            if d then
                for _, v in ipairs(voisins) do if v.civ == d.civ then d.paie.variete = v.biens[d.paie.cle].variete end end
                d.avant, d.accepte, d.rappele = j + L.DELAI, false, false
                e.contrats[#e.contrats + 1] = d
                dire('propose', d.civ, d.cle, d.unites)
            end
        end
    end
    if change then garder() end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
local function royaume() return reqscript('tradfr/modules/contenu/royaume') end
function acces.pret() return royaume().acces.pret() end
local function postes() return reqscript('tradfr/modules/contenu/postes') end
function acces.droits() return (postes().droits('commerce')) end
function acces.pourquoi(rang) return postes().pourquoi('commerce', rang) end
function acces.apprendre() postes().apprendre('commerce') end
function acces.langue() return reqscript('tradfr/socle/reglages').langue() end
function acces.hasard() return math.random() end
function acces.nains() return #dfhack.units.getCitizens(true) end
function acces.date()
    local t = df.global.cur_year_tick
    return df.global.cur_year * 336 + math.floor(t / 1200), df.global.cur_year * 4 + math.floor(t / 100800)
end
function acces.depart(ville, distance, objets) return reqscript('tradfr/modules/contenu/routes').depart(ville, distance, objets) end
function acces.nom(civ)
    local e = df.historical_entity.find(civ)
    return e and dfhack.df2utf(dfhack.translation.translateName(e.name, true)) or '?'
end
function acces.en_guerre(civ) local c = royaume().acces.monde().civs[civ]; return c ~= nil and c.etat == 'guerre' end
function acces.relation(civ, motif, de) royaume().bouger(civ, motif, de) end

-- Toujours la même sorte pendant une saison : le joueur voit ce qu'il achète.
local function tirage(graine)
    return function(n) graine = (graine * 1103515 + 12345) % 2147483; return graine % n + 1 end
end
function acces.valeur(cle, v) return math.max(1, dfhack.items.getItemBaseValue(v[1], v[2], v[3], v[4])) * RL.BIENS[cle].pile end
-- Peuples en paix qui nous apprécient assez, avec leur ville la plus proche.
function acces.voisins()
    local r, fort, _, s = {}, df.world_site.find(df.global.plotinfo.site_id), acces.date()
    local proches = {}
    for _, st in ipairs(df.global.world.world_data.sites) do
        if #st.populace.inhabitants > 0 and st.id ~= fort.id then
            local d = math.max(math.abs(st.pos.x - fort.pos.x), math.abs(st.pos.y - fort.pos.y))
            local p = proches[st.civ_id]
            if not p or d < p.d then proches[st.civ_id] = { d = d, st = st } end
        end
    end
    for civ, c in pairs(royaume().acces.monde().civs) do
        local p, note = proches[civ], royaume().note(civ)
        if p and c.etat ~= 'guerre' and note >= 0 then
            local id, biens, n, quelque = p.st.id, {}, 0, false
            for _, h in ipairs(p.st.populace.inhabitants) do n = n + h.count end
            for cle, stock in pairs(R.de(id) or {}) do
                local graine = id * 131 + s * 17
                for i = 1, #cle do graine = graine + cle:byte(i) * i end
                local v = R.variete(id, cle, tirage(graine))
                if v then biens[cle] = { stock = stock, variete = v, valeur = acces.valeur(cle, v) }; quelque = true end
            end
            if quelque then r[#r + 1] = { civ = civ, nom = c.nom, ville = id, distance = p.d, habitants = n, note = note, biens = biens } end
        end
    end
    table.sort(r, function(a, b) if a.note ~= b.note then return a.note > b.note end return a.civ < b.civ end)
    return r
end

local TYPES = {}
for cle, l in pairs({ bars = { 'BAR' }, weapons = { 'WEAPON' }, armour = { 'ARMOR', 'HELM', 'SHIELD', 'SHOES', 'GLOVES', 'PANTS' }, ammunition = { 'AMMO' }, meat = { 'MEAT' }, crops = { 'PLANT', 'PLANT_GROWTH' },
    cheese = { 'CHEESE' }, wood = { 'WOOD' }, stone = { 'BOULDER', 'BLOCKS' }, leather = { 'SKIN_TANNED' }, cloth = { 'CLOTH' }, cut_gems = { 'SMALLGEM' },
    crafts = { 'FIGURINE', 'AMULET', 'SCEPTER', 'CROWN', 'RING', 'EARRING', 'BRACELET' } }) do for _, t in ipairs(l) do TYPES[t] = cle end end
local METAL = { BAR = true, ARMOR = true, HELM = true, SHIELD = true, SHOES = true, GLOVES = true, PANTS = true }   -- ni charbon, ni vêtements
local function marchandise(o)
    local t = df.item_type[o:getType()]
    if METAL[t] then
        local m = dfhack.matinfo.decode(o)
        if not m or not m.material.flags.IS_METAL then return nil end
    end
    return TYPES[t]
end
local function depot()
    for _, b in ipairs(df.global.world.buildings.other.TRADE_DEPOT) do if b:getBuildStage() >= b:getMaxBuildStage() then return b end end
end
function acces.a_un_depot() return depot() ~= nil end
function acces.lieu() local b = depot(); return b and xyz2pos(b.centerx, b.centery, b.z) or nil end
-- Ce que le joueur a fait porter au dépôt et qui peut partir : { { id, valeur, unites, cle, piece } }.
-- Jamais les marchandises d'une caravane, les objets interdits, réservés par une tâche, artefacts ou objets sous mandat.
function acces.depot()
    local r, b = {}, depot()
    if not b then return r end
    local function voir(o)
        local f = o.flags
        if f.trader or f.forbid or f.in_job or f.artifact or f.garbage_collect or f.removed or f.on_fire then return end
        local dedans = dfhack.items.getContainedItems(o)
        if #dedans > 0 then for _, x in ipairs(dedans) do voir(x) end return end   -- un bac plein : son contenu seulement
        if f.owned or f.spider_web or not dfhack.items.checkMandates(o) then return end   -- pas canTrade : il refuse tout ce qui est déjà dans un bâtiment
        r[#r + 1] = { id = o.id, valeur = dfhack.items.getValue(o), unites = o:getStackSize(), cle = marchandise(o), piece = o:getType() == df.item_type.COIN }
    end
    for _, c in ipairs(b.contained_items) do if c.use_mode == df.building_item_role_type.TEMP then voir(c.item) end end
    for _, o in ipairs(df.global.world.items.other.COIN) do   -- pièces d'un prêt ou d'une prime, encore au sol du dépôt
        local q = o.pos
        if o.flags.on_ground and q.z == b.z and q.x >= b.x1 and q.x <= b.x2 and q.y >= b.y1 and q.y <= b.y2 then voir(o) end
    end
    return r
end
function acces.decrire(id) local o = df.item.find(id); return o and dfhack.items.getReadableDescription(o) or '?' end   -- texte du jeu
function acces.donner(ids, rendu)   -- rendu : valeur à laisser sur une pile de pièces
    rendu = rendu or 0
    for _, id in ipairs(ids) do
        local o = df.item.find(id)
        local valeur = o and rendu > 0 and o:getType() == df.item_type.COIN and dfhack.items.getValue(o) or 0
        local reste = valeur > rendu and math.floor(o:getStackSize() * rendu / valeur) or 0
        if reste > 0 then o:setStackSize(reste); rendu = 0 elseif o then dfhack.items.remove(o) end
    end
end
-- Pose un lot au dépôt, sinon aux pieds d'un citoyen. Rend le nombre d'objets, nil si personne n'est là.
function acces.poser(ville, l)
    local porteur = dfhack.units.getCitizens(true)[1]
    if not porteur then return nil end
    local b, faits, pile = depot(), 0, RL.BIENS[l.cle].pile
    local ok, erreur = pcall(function()
        for _ = 1, l.objets do
            local objets = R.fabriquer(porteur, ville, l.cle, l.variete)
            if #objets > 0 then faits = faits + 1 end
            for _, o in ipairs(objets) do
                if pile > 1 then o:setStackSize(pile) end
                if b then dfhack.items.moveToGround(o, xyz2pos(b.centerx, b.centery, b.z)) end
            end
        end
    end)
    if not ok then dfhack.printerr('PGM, commerce (' .. l.cle .. ') : ' .. tostring(erreur)) end
    return faits
end
