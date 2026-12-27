-- Prêt : sommes, intérêts, remboursement, manquement.
local T = {}
local function essai(f) return function(F)
    local C, P, N = reqscript('tradfr/modules/contenu/commerce'), reqscript('tradfr/modules/contenu/prets'), reqscript('tradfr/modules/contenu/nouvelles')
    local J = { jour = 1000, richesse = 20000, relations = {}, dits = {}, partie = {}, donnes = {}, depot = {} }
    local vieux = { P.acces, P.memoire, C.acces, N.publier }
    P.acces = { droits = function() return reqscript('tradfr/modules/contenu/postes-logique').DROITS.prets[J.rang or 3] end, pourquoi = function(r) return { fr = 'rang ' .. r } end, apprendre = function() J.appris = (J.appris or 0) + 1 end,
        date = function() return J.jour end, nom = function(c) return 'Peuple ' .. c end, langue = function() return 'fr' end, en_guerre = function() return J.guerre end,
        relation = function(c, m, d) J.relations[#J.relations + 1] = c .. m .. d end, richesse = function() return J.richesse end, pieces = function(_, v) return not J.personne and v or nil end }
    P.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end, garder = function(x) J.partie.t = F.json.encode(x) end }
    C.acces = { depot = function() return J.depot end, donner = function(ids, r) J.rendu = r; for _, i in ipairs(ids) do J.donnes[i] = true end end }
    N.publier = function(_, s) J.dits[#J.dits + 1] = s end
    P.oublier()
    local ok, e = pcall(f, P, J)
    P.acces, P.memoire, C.acces, N.publier = vieux[1], vieux[2], vieux[3], vieux[4]
    P.oublier()
    assert(ok, e)
end end
local AMI = { civ = 4, note = 30 }
T.test_calculs = essai(function(P)
    local s = P.sommes(20000); assert(#s == 3 and s[1] == 500 and s[2] == 1000 and s[3] == 2000)
    assert(#P.sommes(500) == 0 and P.sommes(1e7)[3] == 20000)
    assert(P.a_rendre(1000, 0) == 1025 and P.a_rendre(1000, 336) == 1100 and P.a_rendre(1000, 672) == 1200)
end)
T.test_emprunter_et_rendre = essai(function(P, J)
    assert(not P.emprunter({ civ = 4, note = 10 }, 1000) and not P.emprunter(nil, 1000) and not P.emprunter(AMI, 999))
    assert(P.emprunter(AMI, 1000)); assert(not P.emprunter(AMI, 1000), 'un seul prêt')
    P.oublier(); J.jour = 1100; local p = P.en_cours(); assert(p.civ == 4 and p.du == 1050 and p.reste == 572)
    assert(not P.rembourser()); J.depot = { { id = 1, valeur = 2000 } }; assert(P.rembourser() and J.donnes[1] and not P.en_cours() and J.relations[1] == '4pret8')
    assert(not P.rembourser())
end)
T.test_monnaie_rendue = essai(function(P, J)
    assert(P.emprunter(AMI, 1000)); local du = P.en_cours().du
    J.depot = { { id = 1, valeur = 800, piece = true }, { id = 2, valeur = 800, piece = true } }
    assert(P.rembourser() and J.donnes[1] and J.donnes[2] and J.rendu == 1600 - du, J.rendu)
end)
T.test_personne_pour_recevoir = essai(function(P, J) J.personne = true; assert(not P.emprunter(AMI, 1000) and not P.en_cours()) end)
T.test_rappel_puis_manquement = essai(function(P, J)
    P.emprunter(AMI, 1000); J.jour = 1645; P.jour(); P.jour(); assert(#J.dits == 2, 'un seul rappel')
    J.jour = 1672; P.jour(); assert(P.en_cours()); J.jour = 1673; P.jour(); assert(not P.en_cours() and J.relations[1] == '4pret_manque-60')
    P.oublier(); assert(not P.emprunter(AMI, 1000), 'plus de confiance'); J.jour = 1673 + 1008; assert(P.emprunter(AMI, 1000))
end)
T.test_guerre = essai(function(P, J) P.emprunter(AMI, 1000); J.guerre = true; P.jour(); assert(not P.en_cours() and #J.relations == 0) end)
T.test_selon_le_comptable = essai(function(P, J)
    J.rang = 1; assert(P.refus(AMI).fr == 'rang 2' and not P.emprunter(AMI, 500)); J.rang = 2; assert(#P.proposees() == 1 and not P.emprunter(AMI, 1000) and P.emprunter(AMI, 500))
    J.rang = 0; J.depot = { { id = 1, valeur = 2000 } }; assert(P.rembourser(), 'on peut toujours rendre')
end)
return T
