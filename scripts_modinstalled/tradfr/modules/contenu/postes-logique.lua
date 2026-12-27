--@module = true
-- TradFr — Responsables du royaume : ce que vaut un nain à son poste ce jour-là, et ce que cela permet. Aucun accès au jeu ici.
-- Un responsable = { id, nom, service, niveaux = { COMPETENCE = n, arme = n }, focus (100 = normal), stress (0 à bout … 6 serein), sans_bureau }.

local function T(fr, en) return { fr = fr, en = en } end
-- charge : la responsabilité que le jeu donne à ce poste ; savoirs : compétence = poids.
SERVICES = {
    commerce = { charge = 'TRADE', nom = T('Courtier', 'Broker'), un = T('un courtier', 'a broker'), savoirs = { APPRAISAL = 1, NEGOTIATION = 1, JUDGING_INTENT = 0.5 }, gain = 60 },
    prets = { charge = 'ACCOUNTING', nom = T('Comptable', 'Bookkeeper'), un = T('un comptable', 'a bookkeeper'), savoirs = { RECORD_KEEPING = 1 }, gain = 60 },
    travaux = { charge = 'MANAGE_PRODUCTION', nom = T('Gestionnaire', 'Manager'), un = T('un gestionnaire', 'a manager'), savoirs = { ORGANIZATION = 1 }, gain = 120 },
    missions = { charge = 'MILITARY_STRATEGY', nom = T('Chef de milice', 'Militia commander'), un = T('un chef de milice', 'a militia commander'), savoirs = { LEADERSHIP = 1, MILITARY_TACTICS = 1, arme = 0.5 }, gain = 250 },
    voisins = { charge = 'RECEIVE_DIPLOMATS', nom = T('Chef du fort', 'Fort leader'), un = T('un chef', 'a leader'), savoirs = { NEGOTIATION = 1, PERSUASION = 1, SPEAKING = 0.5, JUDGING_INTENT = 0.5 }, gain = 60 },
}
SEUILS = { 0, 3, 6, 10 }   -- niveau demandé pour chaque rang
-- Ce que chaque rang permet, de 0 (personne) à 4. prix, pierres et jours sont des facteurs.
DROITS = {
    commerce = { [0] = { objets = 10, commandes = 0, contrats = 0, prix = 1.25 }, { objets = 10, commandes = 1, contrats = 0, prix = 1.25 }, { objets = 20, commandes = 1, contrats = 1, prix = 1.1 },
        { objets = 30, commandes = 2, contrats = 2, prix = 1 }, { objets = 30, commandes = 2, contrats = 2, prix = 0.9 } },
    prets = { [0] = { sommes = 0 }, { sommes = 0 }, { sommes = 1 }, { sommes = 2 }, { sommes = 3 } },
    travaux = { [0] = { chantiers = 0, distance = 0, pierres = 1.25, jours = 1.5 }, { chantiers = 1, distance = 0, pierres = 1.25, jours = 1.5 }, { chantiers = 1, distance = 12, pierres = 1, jours = 1 },
        { chantiers = 2, distance = 999, pierres = 1, jours = 1 }, { chantiers = 3, distance = 999, pierres = 0.85, jours = 0.75 } },
    missions = { [0] = { risque = 0, prime = 1 }, { risque = 1, prime = 1 }, { risque = 2, prime = 1, allies = true }, { risque = 3, prime = 1, allies = true, libre = true }, { risque = 3, prime = 1.1, allies = true, libre = true } },
    voisins = { [0] = { gain = 0.5 }, { gain = 0.75 }, { gain = 1 }, { gain = 1.15 }, { gain = 1.3 } },
}
-- Ce que le rang apporte, en quelques mots, pour l'écran.
OUVRE = {
    commerce = { T('commandes, prix +25 %', 'orders, prices +25%'), T('contrats, prix +10 %', 'contracts, prices +10%'), T('tout en double', 'twice as many'), T('prix -10 %', 'prices -10%') },
    prets = { T('aucun prêt', 'no loan'), T('petit prêt', 'small loan'), T('prêt moyen', 'medium loan'), T('gros prêt', 'large loan') },
    travaux = { T('murailles seulement', 'walls only'), T('routes de 12 cases', 'roads up to 12 tiles'), T('toutes les routes', 'any road'), T('travaux moins chers', 'cheaper works') },
    missions = { T('missions faciles', 'easy missions'), T('risque moyen, alliés', 'medium risk, allies'), T('tout, compagnie libre', 'all, free company'), T('primes +10 %', 'rewards +10%') },
    voisins = { T('relations -25 %', 'relations -25%'), T('relations normales', 'normal relations'), T('relations +15 %', 'relations +15%'), T('relations +30 %', 'relations +30%') },
}

function niveau(service, niveaux)
    local n = 0
    for s, poids in pairs(SERVICES[service].savoirs) do n = math.max(n, math.floor((niveaux[s] or 0) * poids)) end
    return n
end
-- La compétence qui progresse : la meilleure parmi celles du poste (jamais l'arme).
function principale(service, niveaux)
    local mieux, n
    for s, poids in pairs(SERVICES[service].savoirs) do
        local v = niveaux[s] or 0
        if s ~= 'arme' and poids == 1 and (not n or v > n or v == n and s < mieux) then mieux, n = s, v end
    end
    return mieux
end

-- Besoins, moral et bureau, chacun avec son effet en %. Rend { besoins, moral, bureau }.
function etats(r)
    local f, s = r.focus or 100, r.stress or 3
    return {
        besoins = f >= 140 and 20 or f >= 120 and 10 or f >= 100 and 0 or f >= 80 and -10 or f >= 60 and -25 or -40,
        moral = s <= 0 and -100 or s == 1 and -25 or s == 2 and -10 or 0,
        bureau = r.sans_bureau and -25 or 0,
    }
end
function efficacite(r)
    local e = etats(r)
    if e.moral == -100 then return 0 end
    return math.max(25, 100 + e.besoins + e.moral + e.bureau)
end
-- Rang du jour, et niveau qui compte vraiment. 0 : personne, ou un nain à bout.
function rang(r)
    if not r then return 0, 0 end
    local e = efficacite(r)
    if e == 0 then return 0, 0 end
    local n, k = math.floor(niveau(r.service, r.niveaux) * e / 100 + 0.5), 1
    for i, s in ipairs(SEUILS) do if n >= s then k = i end end
    return k, n
end
