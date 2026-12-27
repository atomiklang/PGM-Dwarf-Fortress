-- Commandes et contrats dans la partie.
local T = {}
local function prepare(F, partie)
    local M = reqscript('tradfr/modules/contenu/commerce')
    local J = { jour = 1000, saison = 12, partie = partie or {}, guerre = {}, poses = {}, donnes = {}, relations = {}, dits = {}, hasard = 0.99, recoit = true,
        objets = { { id = 1, valeur = 100, unites = 1, cle = 'bars' }, { id = 2, valeur = 40, unites = 10, cle = 'wood' }, { id = 3, valeur = 90, unites = 10, cle = 'wood' } }, reserves = { bars = 60, wood = 60 } }
    local v = { 1, -1, 0, 7 }
    M.acces = { droits = function() return reqscript('tradfr/modules/contenu/postes-logique').DROITS.commerce[J.rang or 3] end, pourquoi = function(r) return { fr = 'rang ' .. r } end, apprendre = function() J.appris = (J.appris or 0) + 1 end,
        pret = function() return true end, langue = function() return 'fr' end, hasard = function() return J.hasard end, nains = function() return 40 end,
        date = function() return J.jour, J.saison end, nom = function(c) return 'Peuple ' .. c end, depart = function() return 3, J.perte or 0 end, en_guerre = function(c) return J.guerre[c] or false end,
        relation = function(c, m, d) J.relations[#J.relations + 1] = c .. m .. d end, a_un_depot = function() return J.depot ~= false end,
        voisins = function() return J.guerre[4] and {} or { { civ = 4, nom = 'Peuple 4', ville = 8, distance = 12, habitants = 100, note = 0,
            biens = { bars = { stock = J.reserves.bars, variete = v, valeur = 20 }, wood = { stock = J.reserves.wood, variete = v, valeur = 5 } } } } end,
        depot = function() local r = {}; for _, o in ipairs(J.objets) do if not J.donnes[o.id] then r[#r + 1] = o end end return r end,
        donner = function(ids) for _, i in ipairs(ids) do J.donnes[i] = true end end,
        poser = function(ville, l) if not J.recoit then return nil end J.poses[#J.poses + 1] = l.objets .. l.cle; return l.objets end }
    M.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end, garder = function(x) J.partie.t = F.json.encode(x) end }
    local R = reqscript('tradfr/modules/contenu/reserves')
    J.prendre = R.prendre; R.prendre = function(_, cle, n) if J.reserves[cle] < n then return false end J.reserves[cle] = J.reserves[cle] - n; return true end
    local N = reqscript('tradfr/modules/contenu/nouvelles')
    J.publier = N.publier; N.publier = function(theme, s) J.dits[#J.dits + 1] = theme .. ' ' .. s end
    M.oublier()
    J.fin = function() R.prendre, N.publier = J.prendre, J.publier end
    return M, J
end
local function essai(f) return function(F) local fin; local ok, e = pcall(f, function(p) local M, J = prepare(F, p); fin = J.fin; return M, J end); if fin then fin() end; assert(ok, e) end end

T.test_commander_payer_recevoir = essai(function(prep)
    local M, J = prep()
    local o = M.offres(M.acces.voisins()[1])
    assert(o[1].cle == 'bars' and o[1].prix == 20 and o[1].max == 30)
    assert(M.commander(4, 'bars', 5), 'cent de valeur'); assert(J.donnes[1] and not J.donnes[2] and not J.donnes[3] and J.reserves.bars == 55)
    J.jour = 1002; M.jour(); assert(#J.poses == 0)
    M.oublier(); J.jour = 1003; M.jour(); assert(J.poses[1] == '5bars' and #M.commandes() == 0)
    assert(J.dits[#J.dits] == 'commerce La commande de Peuple 4 est arrivée : 5 barres de métal.', J.dits[#J.dits])
    M.jour(); assert(#J.poses == 1)
end)
T.test_convoi_attaque = essai(function(prep)
    local M, J = prep(); J.perte = 2; M.commander(4, 'bars', 5); M.oublier(); J.jour = 1003; M.jour()
    assert(J.poses[1] == '3bars' and J.dits[#J.dits - 1]:find('attaqué en route : 2 barres'), J.dits[#J.dits - 1])
    J.perte = 1; M.commander(4, 'wood', 1); J.jour = 1010; M.jour(); assert(#J.poses == 1 and #M.commandes() == 0 and J.dits[#J.dits]:find('attaqué'))
end)
T.test_refus_sans_rien_prendre = essai(function(prep)
    local M, J = prep()
    assert(not M.commander(4, 'bars', 30), 'trop cher'); assert(not M.commander(4, 'bars', 0) and not M.commander(4, 'meat', 1) and not M.commander(99, 'bars', 1))
    J.depot = false; assert(not M.commander(4, 'bars', 1))
    assert(next(J.donnes) == nil and J.reserves.bars == 60 and #M.commandes() == 0)
end)
T.test_deux_commandes_au_plus = essai(function(prep)
    local M = prep(); assert(M.commander(4, 'bars', 1) and M.commander(4, 'wood', 1)); assert(not M.commander(4, 'wood', 1))
end)
T.test_guerre_et_attente = essai(function(prep)
    local M, J = prep(); M.commander(4, 'bars', 1)
    J.recoit = false; J.jour = 1010; M.jour(); assert(#M.commandes() == 1, 'elle attend quelqu’un')
    J.recoit = true; J.guerre[4] = true; M.jour(); assert(#M.commandes() == 0 and #J.poses == 0)
end)
local function contrat(M, J) J.hasard = 0; M.jour(); assert(#M.contrats() == 0, 'pas le jour de l’arrivée'); J.saison = 13; M.jour(); return M.contrats()[1] end
T.test_contrat_tenu = essai(function(prep)
    local M, J = prep(); local c = contrat(M, J)
    assert(c and not c.accepte and c.cle == 'bars' and c.paie.cle == 'wood' and c.paie.variete[4] == 7 and c.avant == 1168)
    c.cle, c.unites = 'wood', 10; M.accepter(c); M.oublier(); c = M.contrats()[1]; assert(c.accepte)
    local n, ids = M.au_depot(c); assert(n == 20 and #ids == 1 and ids[1] == 2, 'le moins cher suffit')
    assert(M.livrer(c)); assert(J.donnes[2] and not J.donnes[3] and #J.poses == 1 and J.relations[1] == '4contrat6' and #M.contrats() == 0)
end)
T.test_paiement_impossible_on_garde_tout = essai(function(prep)
    local M, J = prep(); local c = contrat(M, J); c.cle, c.unites = 'wood', 10; M.accepter(c)
    local poser = M.acces.poser
    M.acces.poser = function() return 0 end; assert(not M.livrer(c)); J.recoit = false; M.acces.poser = poser; assert(not M.livrer(c))
    assert(next(J.donnes) == nil and #M.contrats() == 1 and #J.relations == 0)
    J.recoit = true; M.commander(4, 'bars', 1); M.acces.poser = function() return 0 end; J.jour = 1100; M.jour(); assert(#M.commandes() == 1, 'jamais perdue en silence')
end)
T.test_contrat_incomplet_puis_manque = essai(function(prep)
    local M, J = prep(); local c = contrat(M, J); c.unites = 50; M.accepter(c)
    assert(not M.livrer(c) and next(J.donnes) == nil and #J.poses == 0)
    J.jour = c.avant - 10; M.jour(); M.jour(); local n = 0; for _, d in ipairs(J.dits) do if d:find('Il reste 10') then n = n + 1 end end; assert(n == 1, 'un seul rappel')
    J.jour = c.avant; M.jour(); assert(#M.contrats() == 1); J.jour = c.avant + 1; M.jour(); assert(#M.contrats() == 0 and J.relations[1] == '4contrat_manque-10')
end)
T.test_refuser_ou_ignorer_ne_coute_rien = essai(function(prep)
    local M, J = prep(); M.refuser(contrat(M, J)); assert(#M.contrats() == 0)
    J.saison = 14; M.jour(); assert(#M.contrats() == 1); J.hasard = 0.99; J.saison = 15; M.jour(); assert(#M.contrats() == 0 and #J.relations == 0)
end)
T.test_memoire_abimee = essai(function(prep)
    local F = { json = nil }
    for _, t in ipairs({ '7', '{["commandes"]=3}', '{["commandes"]={{["civ"]=4},9},["contrats"]={{["cle"]="or"}}}' }) do local M = prep({ t = t }); assert(#M.commandes() == 0 and #M.contrats() == 0); M.jour() end
end)
T.test_selon_le_courtier = essai(function(prep)
    local M, J = prep(); local v = M.acces.voisins()[1]
    J.rang = 0; local ok, m = M.commander(4, 'bars', 1); assert(not ok and m.fr == 'rang 1')
    J.rang = 1; assert(M.offres(v)[1].prix == 25 and M.offres(v)[1].max == 10); assert(M.commander(4, 'bars', 1) and J.appris == 1)
    ok, m = M.commander(4, 'wood', 1); assert(not ok and m.fr == 'rang 3', 'une seule commande')
    J.rang = 4; assert(M.offres(v)[1].prix == 18 or M.offres(v)[1].prix == 19)
end)
T.test_contrat_sans_courtier = essai(function(prep)
    local M, J = prep(); local c = contrat(M, J); J.rang = 1; local ok, m = M.accepter(c); assert(not ok and m.fr == 'rang 2' and not c.accepte)
    J.rang = 2; assert(M.accepter(c)); J.rang = 0; assert(M.accepter(c), 'déjà signé')
end)
T.test_pas_de_contrat_au_debutant = essai(function(prep) local M, J = prep(); J.rang = 1; assert(not contrat(M, J)) end)
return T
