-- Routes, dangers et murailles.
local T = {}
local function essai(f) return function(F)
    local R, N = reqscript('tradfr/modules/contenu/routes'), reqscript('tradfr/modules/contenu/nouvelles')
    local J = { jour = 1000, saison = 12, an = 3, pierres = 1000, dits = {}, partie = {}, hasard = 0.99, lieux = { { id = 50, sorte = 'camp', nom = 'Camp', x = 6, y = 1 }, { id = 51, sorte = 'taniere', nom = 'Antre', x = 2, y = 2 }, { id = 52, sorte = 'camp', nom = 'Loin', x = 5, y = 9 } } }
    local vieux = { R.acces, R.memoire, N.publier }
    R.acces = { droits = function() return reqscript('tradfr/modules/contenu/postes-logique').DROITS.travaux[J.rang or 3] end, pourquoi = function(r) return { fr = 'rang ' .. r } end, apprendre = function() J.appris = (J.appris or 0) + 1 end,
        langue = function() return 'fr' end, hasard = function() return J.hasard end, date = function() return J.jour, J.saison, J.an end,
        ville = function(id) return id == 8 and { nom = 'Oar', fort = { x = 0, y = 0 }, ici = { x = 12, y = 0 }, distance = 12 } or nil end, lieux = function() return J.lieux end,
        prendre = function(n) if J.pierres < n then return false end J.pierres = J.pierres - n; return true end }
    R.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end, garder = function(x) J.partie.t = F.json.encode(x) end }
    N.publier = function(_, s) J.dits[#J.dits + 1] = s end
    R.oublier()
    local ok, e = pcall(f, R, J)
    R.acces, R.memoire, N.publier = vieux[1], vieux[2], vieux[3]
    R.oublier()
    assert(ok, e)
end end
T.test_risque_du_chemin = essai(function(R)
    local x = R.de(8); assert(#x.dangers == 2 and x.dangers[1].id == 51 and x.dangers[2].id == 50, 'dans l’ordre du trajet, sans le camp éloigné')
    assert(x.jours == 3 and x.risque == 15 and x.apres.jours == 2 and x.apres.risque == 8 and x.pierres == 36 and x.etat == 'aucune')
    assert(R.de(9) == nil)
end)
T.test_construire = essai(function(R, J)
    assert(R.construire(8) and J.pierres == 964 and not R.construire(8)); R.oublier(); assert(R.de(8).etat == 'chantier' and R.de(8).jours == 3)
    J.jour = 1000 + 31; R.jour(); R.jour(); local x = R.de(8); assert(x.etat == 'faite' and x.jours == 2 and x.risque == 8 and #J.dits == 1)
    J.pierres = 5; assert(not R.murer(8, 50) and J.pierres == 5)
end)
T.test_muraille = essai(function(R, J)
    assert(not R.murer(8, 52), 'pas sur ce chemin'); assert(R.murer(8, 50) and not R.murer(8, 50)); assert(R.de(8).risque == 15)
    J.jour = 1014; R.oublier(); local x = R.de(8); assert(x.risque == 6 and x.dangers[2].mur == 'fait' and x.etat == 'aucune')
    assert(R.tracees()[1].murs[1].fait and #R.tracees()[1].cases == 13)
end)
T.test_entretien = essai(function(R, J)
    R.jour(); R.construire(8); J.jour = 1100; J.pierres = 6; J.an, J.saison = 4, 16; R.jour(); assert(J.pierres == 0 and R.de(8).etat == 'faite')
    J.an, J.saison = 5, 20; R.jour(); assert(R.de(8).sursis and J.dits[#J.dits]:find('6 à trouver')); J.pierres = 10; R.jour(); assert(not R.de(8).sursis and J.pierres == 4)
    J.an, J.saison = 6, 24; R.jour(); J.saison = 25; R.jour(); assert(R.de(8).etat == 'aucune' and J.dits[#J.dits]:find('chemin'))
end)
T.test_pertes = essai(function(R, J)
    local L = reqscript('tradfr/modules/contenu/routes-logique')
    local function suite(...) local l, i = { ... }, 0; return function() i = i + 1; return l[i] end end
    assert(L.pertes(9, 15, suite(0.2)) == 0 and L.pertes(9, 15, suite(0.1, 0.5)) == 5 and L.pertes(9, 15, suite(0.1, 0.1)) == 9 and L.pertes(9, 0, suite(0)) == 0)
    assert(select(2, R.depart(8, 12, 9)) == 0); J.hasard = 0; local j, p = R.depart(8, 12, 9); assert(j == 3 and p == 9)
end)
T.test_piller = function()
    local V = reqscript('tradfr/modules/contenu/villes-logique')
    local r = V.piller({ { cle = 'bars', objets = 5, pile = 1 }, { cle = 'wood', objets = 1, pile = 1 } }, 3); assert(#r == 2 and r[1].objets == 2)
    assert(#V.piller({ { cle = 'bars', objets = 2, pile = 1 } }, 9) == 0)
end
function T.test_pierres_libres()
    -- le jeu note les pierres réservées par 0 ou 1 : 0 ne doit pas les écarter
    local R, vieux = reqscript('tradfr/modules/contenu/routes'), { df.global, df.inorganic_raw }
    local function o(m, f) return { mat_type = 0, mat_index = m, flags = f or {} } end
    df.global = { plotinfo = { economic_stone = setmetatable({ [0] = 1, 0, 0 }, { __len = function() return 3 end }) },
        world = { items = { other = { BLOCKS = { o(1) }, BOULDER = { o(0), o(1), o(1, { forbid = true }), o(2), o(3) } } } } }
    df.inorganic_raw = { find = function(i) return { material = { flags = { IS_STONE = i ~= 2 } } } end }
    local ok, n = pcall(R.acces.pierres)
    df.global, df.inorganic_raw = vieux[1], vieux[2]
    assert(ok and n == 3, n)
end
T.test_selon_le_gestionnaire = essai(function(R, J)
    local function non(r, ok, m) assert(not ok and m.fr == 'rang ' .. r, m and m.fr) end
    J.rang = 0; non(1, R.construire(8)); non(1, R.murer(8, 50))
    J.rang = 1; non(2, R.construire(8)); assert(R.murer(8, 50) and J.pierres == 981 and R.de(8).dangers[2].reste == 21); non(3, R.murer(8, 51))
    J.rang = 3; assert(R.construire(8) and J.pierres == 945); non(4, R.murer(8, 51)); J.rang = 4; assert(R.murer(8, 51) and J.pierres == 932)
end)
return T
