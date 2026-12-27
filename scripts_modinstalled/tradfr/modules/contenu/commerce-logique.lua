--@module = true
-- TradFr — Commandes et contrats : prix, choix des objets donnés, demandes des voisins. Aucun accès au jeu ici.

local RL = reqscript('tradfr/modules/contenu/reserves-logique')

MAX_COMMANDES, MAX_CONTRATS, MAX_OBJETS = 2, 2, 30
DELAI, RAPPEL = 168, 14       -- jours pour tenir un contrat (deux saisons) ; rappel avant la date
TENU, MANQUE = 6, -10         -- effet sur la relation
local GENEROSITE, CHANCE = 1.4, 0.5   -- un contrat paie mieux que sa valeur ; chance par saison qu'une demande arrive

-- Du simple au double selon le stock : la moitié quand la ville en a une fois et demie la normale, le double quand elle n'en a plus.
-- La relation (-100 à +100) fait varier le tout de 20 % au plus.
function facteur(cle, stock, habitants, note)
    local normale = RL.BIENS[cle].cent * math.max(60, math.min(habitants, 1000)) / 100
    local rarete = math.max(0.5, math.min(2, 2 - stock / normale))
    return rarete * (1 - math.max(-100, math.min(100, note or 0)) / 500)
end
function prix(valeur, cle, stock, habitants, note, objets)
    return math.max(1, math.ceil(valeur * facteur(cle, stock, habitants, note))) * objets
end
-- Objets que la ville accepte de vendre d'un coup : la moitié de sa réserve, trente au plus.
function disponible(cle, stock) return math.min(MAX_OBJETS, math.floor(stock / 2 / RL.BIENS[cle].pile)) end

-- Quels objets du dépôt donner pour atteindre un total ? objets = { { id, poids, premier } }.
-- Rend { ids }, somme ; nil si tout le dépôt ne suffit pas. « premier » : à donner d'abord (pièces).
function choisir(objets, total)
    local l, somme, pris = {}, 0, {}
    for _, o in ipairs(objets) do if o.poids > 0 then l[#l + 1] = o; somme = somme + o.poids end end
    if somme < total or total <= 0 then return nil end
    table.sort(l, function(a, b)
        if (a.premier or false) ~= (b.premier or false) then return a.premier or false end
        if a.poids ~= b.poids then return a.poids > b.poids end
        return a.id < b.id
    end)
    local reste, laisses = total, {}
    for _, o in ipairs(l) do
        if reste > 0 and o.poids <= reste then pris[#pris + 1] = o; reste = reste - o.poids else laisses[#laisses + 1] = o end
    end
    if reste > 0 then   -- le plus petit objet qui complète
        local mieux
        for _, o in ipairs(laisses) do if o.poids >= reste and (not mieux or o.poids < mieux.poids) then mieux = o end end
        pris[#pris + 1] = mieux
        reste = reste - mieux.poids
        for i = #pris - 1, 1, -1 do   -- rend ce qui n'est plus utile
            if pris[i].poids <= -reste then reste = reste + pris[i].poids; table.remove(pris, i) end
        end
    end
    if not (pris[1] and pris[1].premier) then   -- un seul objet tombe parfois plus juste
        for _, o in ipairs(l) do if o.poids >= total and o.poids < total - reste then pris, reste = { o }, total - o.poids end end
    end
    local ids = {}
    for i, o in ipairs(pris) do ids[i] = o.id end
    return ids, total - reste
end

-- Une demande par saison au plus. voisins = { { civ, ville, note, biens = { cle = { stock, valeur } } } } ; nains = habitants du fort.
-- Le voisin demande ce qui lui manque et paie avec ce qu'il a en trop.
function demande(voisins, ouverts, nains, hasard)
    if ouverts >= MAX_CONTRATS or #voisins == 0 or hasard() >= CHANCE then return nil end
    local v = voisins[1 + math.floor(hasard() * #voisins)]
    local veut, donne = {}, {}
    for cle, b in pairs(v.biens) do
        veut[#veut + 1] = cle
        if disponible(cle, b.stock) > 0 then donne[#donne + 1] = cle end
    end
    if #donne < 2 then return nil end
    table.sort(veut); table.sort(donne)
    local cle = veut[1 + math.floor(hasard() * #veut)]
    for i = #donne, 1, -1 do if donne[i] == cle then table.remove(donne, i) end end
    local paie = donne[1 + math.floor(hasard() * #donne)]
    local objets = 3 + math.floor(hasard() * (4 + math.min(20, nains / 5)))
    local du = v.biens[cle].valeur * objets * GENEROSITE
    local n = math.max(1, math.min(disponible(paie, v.biens[paie].stock), math.ceil(du / v.biens[paie].valeur)))
    return { civ = v.civ, ville = v.ville, cle = cle, unites = objets * RL.BIENS[cle].pile, paie = { cle = paie, objets = n } }
end
