-- Missions : calculs, offres de la saison, expédition, prime, manquement, compagnie libre.
local T = {}
local function essai(f) return function(F)
    local C, P, M, N = reqscript('tradfr/modules/contenu/commerce'), reqscript('tradfr/modules/contenu/prets'), reqscript('tradfr/modules/contenu/missions'), reqscript('tradfr/modules/contenu/nouvelles')
    local J = { jour = 1000, saison = 1, relations = {}, dits = {}, partie = {}, dehors = {}, force = 10, rentres = 6, paix = {}, hasard = 0, guerre = {},
        candidats = { { sorte = 'camp', client = 4, ville = 40, cible = 90, force = 10, distance = 3 } } }
    local vieux = { P.acces, C.acces, N.publier, M.acces, M.memoire }
    C.acces = { nom = function(c) return 'Peuple ' .. c end, langue = function() return 'fr' end, en_guerre = function(c) return J.guerre[c] end }
    P.acces = { pieces = function(c, v) if J.personne then return nil end J.verse = c .. ':' .. v; return v end }
    N.publier = function(_, s) J.dits[#J.dits + 1] = s end
    M.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end, garder = function(x) J.partie.t = F.json.encode(x) end }
    M.acces = { droits = function() return reqscript('tradfr/modules/contenu/postes-logique').DROITS.missions[J.rang or 3] end, pourquoi = function(r) return { fr = 'rang ' .. r } end, apprendre = function() J.appris = (J.appris or 0) + 1 end,
        pret = function() return true end, date = function() return J.jour, J.saison end, hasard = function() return J.hasard end, relation = function(c, m, d) J.relations[#J.relations + 1] = c .. m .. d end,
        ennemi = function() return J.ennemi end, apaiser = function(c) J.paix[c] = (J.paix[c] or 0) + 1 end, deja_en_guerre = function(c) return J.vraie_guerre == c end, force = function() return J.force end, expeditions = function() return J.dehors end,
        compter = function() end, rentres = function() return J.rentres end, candidats = function() return J.candidats end, decrire = function() return {} end }
    M.oublier()
    local ok, e = pcall(f, M, J, reqscript('tradfr/modules/contenu/missions-logique'))
    P.acces, C.acces, N.publier, M.acces, M.memoire = vieux[1], vieux[2], vieux[3], vieux[4], vieux[5]
    M.oublier()
    assert(ok, e)
end end
local function offre(M, J) M.jour(); J.saison = J.saison + 1; M.jour(); return M.liste()[1] end
T.test_calculs = essai(function(_, _, L)
    assert(L.force_bete(50000) == 3 and L.force_bete(2000000) == 20 and L.force_bete(1, true) == 30)
    assert(L.soldats(1) == 3 and L.soldats(10) == 6 and L.soldats(60) == 20 and L.risque(6) == 1 and L.risque(16) == 2 and L.risque(17) == 3)
    local m = { sorte = 'camp', force = 10, distance = 3 }
    assert(L.prime(m) == 550 and L.prime(m, true) == 700 and L.prime({ sorte = 'mercenaire', force = 60, distance = 200 }, true) == 6000)
    assert(L.gain('camp') == 8 and L.gain('camp', true) == 4)
    assert(L.reussie(m, 5, 0) and not L.reussie(m, 6, 1) and L.reussie({ sorte = 'renfort', force = 20 }, 20, 0.5) and not L.reussie({ sorte = 'renfort', force = 20 }, 20, 0.4))
end)
T.test_demande = essai(function(_, J, L)
    local h = function() return 0 end
    assert(L.demande(J.candidats, 0, {}, false, h).prime == 550)
    assert(not L.demande(J.candidats, 2, {}, false, h) and L.demande(J.candidats, 2, {}, true, h), 'deux au plus, trois pour une compagnie')
    assert(not L.demande(J.candidats, 0, { [90] = true }, false, h) and not L.demande({}, 0, {}, false, h) and not L.demande(J.candidats, 0, {}, false, function() return 0.7 end))
end)
T.test_offre_puis_expedition_reussie = essai(function(M, J)
    M.jour(); assert(#M.liste() == 0, 'rien le premier jour'); local m = offre(M, J); assert(m.etat == 'offre' and m.prime == 550 and m.soldats == 6 and #J.dits == 1)
    assert(M.accepter(m.id) and not M.accepter(m.id) and not M.refuser(m.id)); M.oublier(); assert(M.liste()[1].etat == 'acceptee' and M.liste()[1].reste == 336)
    J.dehors = { [90] = 6 }; M.jour(); assert(M.liste()[1].en_route); M.oublier(); J.dehors, J.force = {}, 2
    J.personne = true; M.jour(); assert(#M.liste() == 1 and not J.verse, 'on attend quelqu\'un pour payer'); J.personne = false; M.jour()
    assert(#M.liste() == 0 and J.verse == '4:550' and J.relations[1] == '4mission8'); M.jour(); assert(#J.relations == 1, 'payé une seule fois')
end)
T.test_echec_puis_nouvel_essai = essai(function(M, J)
    local m = offre(M, J); M.accepter(m.id); J.dehors = { [90] = 6 }; M.jour(); J.dehors = {}; M.jour()
    assert(#M.liste() == 1 and not M.liste()[1].en_route and #J.relations == 0 and not J.verse)
    J.force = 0; M.jour(); assert(#M.liste() == 0 and #J.relations == 0, 'menace disparue sans nous')
end)
T.test_offre_oubliee_et_promesse_oubliee = essai(function(M, J)
    offre(M, J); J.candidats = {}; J.saison = 3; M.jour(); assert(#M.liste() == 0 and #J.relations == 0, 'une offre expire sans frais')
    J.candidats = { { sorte = 'camp', client = 4, ville = 40, cible = 90, force = 10, distance = 3 } }; J.saison = 4; M.jour(); M.accepter(M.liste()[1].id)
    J.candidats = {}; J.jour = 1336 - 20; M.jour(); local n = #J.dits; M.jour(); assert(#J.dits == n, 'un seul rappel')
    J.jour = 1337; M.jour(); assert(#M.liste() == 0 and J.relations[1] == '4mission_manque-8')
end)
T.test_refus_et_guerre = essai(function(M, J)
    assert(M.refuser(offre(M, J).id) and #M.liste() == 0 and #J.relations == 0)
    J.saison = 5; M.jour(); M.accepter(M.liste()[1].id); J.guerre[4] = true; M.jour(); assert(#M.liste() == 0 and #J.relations == 0)
end)
T.test_contrat_contre_un_vrai_ennemi = essai(function(M, J)
    M.changer_libre(true); J.vraie_guerre = 5
    J.candidats = { { sorte = 'mercenaire', client = 4, ville = 40, cible = 91, contre = 5, force = 10, distance = 3 } }
    M.accepter(offre(M, J).id); M.oublier(); J.dehors = { [91] = 6 }; M.jour(); assert(not M.neutre(5) and not J.paix[5], 'notre propre guerre continue')
end)
T.test_guerre_venue_avant_le_depart = essai(function(M, J)
    M.changer_libre(true)
    J.candidats = { { sorte = 'mercenaire', client = 4, ville = 40, cible = 91, contre = 5, force = 10, distance = 3 } }
    M.accepter(offre(M, J).id); J.vraie_guerre = 5; M.jour(); M.oublier(); J.dehors = { [91] = 6 }; M.jour(); assert(not M.neutre(5) and not J.paix[5])
end)
T.test_compagnie_libre = essai(function(M, J)
    J.ennemi = 7; assert(not M.changer_libre(true) and not M.libre()); J.ennemi = nil; assert(M.changer_libre(true)); M.oublier(); assert(M.libre())
    J.candidats = { { sorte = 'mercenaire', client = 4, ville = 40, cible = 91, contre = 5, force = 10, distance = 3 } }
    local m = offre(M, J); assert(m.prime == 1000); M.accepter(m.id); assert(not M.neutre(5)); J.dehors = { [91] = 6 }; M.jour(); assert(M.neutre(5) and J.paix[5] == 1); M.oublier(); assert(M.neutre(5))
    J.dehors = {}; J.jour = 1010; M.jour(); assert(J.relations[1] == '4mission3' and J.relations[2] == '5mission_contre-10' and J.paix[5] == 2)
    J.jour = 1029; M.jour(); assert(not M.neutre(5)); J.ennemi = 7; M.jour(); assert(not M.libre())
end)
T.test_partie_abimee = essai(function(M, J)
    J.partie.t = '{"saison":"x","liste":[{"id":1},{"id":2,"sorte":"mercenaire","client":4,"ville":1,"cible":2,"force":3,"prime":4},7],"paix":{"a":1}}'
    M.oublier(); assert(#M.liste() == 0 and not M.libre()); M.jour()
end)
T.test_selon_le_chef_de_milice = essai(function(M, J)
    J.rang = 1; assert(not offre(M, J), 'risque moyen, débutant'); J.rang = 2; J.saison = J.saison + 1; M.jour(); local m = M.liste()[1]; assert(m)
    J.rang = 0; local ok, r = M.accepter(m.id); assert(not ok and r.fr == 'rang 2'); assert(M.changer_libre(true) == false); J.rang = 3; assert(M.changer_libre(true) and M.accepter(m.id))
end)
return T
