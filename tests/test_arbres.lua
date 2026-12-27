-- Replanter des arbres : zone, planteurs, pousse, réglage par pack.
local T = {}
local function L() return reqscript('tradfr/modules/contenu/arbres-logique') end
T.test_zone_espacee = function()
    local r = L().zone({ x = 7, y = 7, z = 5 }, { x = 1, y = 1, z = 5 }, function() return true end, {})
    assert(#r == 9 and r[1].x == 1 and r[1].y == 1 and r[9].x == 7 and r[9].y == 7, #r)
    r = L().zone({ x = 1, y = 1, z = 5 }, { x = 4, y = 1, z = 5 }, function(x) return x ~= 1 end, { { x = 9, y = 1, z = 5 }, { x = 2, y = 1, z = 4 } }); assert(#r == 1 and r[1].x == 2, 'saute la case prise')
    assert(#L().zone({ x = 1, y = 1, z = 5 }, { x = 3, y = 3, z = 5 }, function() return true end, { { x = 4, y = 4, z = 5 } }) == 1, 'loin des arbres voisins')
    assert(#L().zone({ x = 1, y = 1, z = 5 }, { x = 200, y = 200, z = 5 }, function() return true end, {}) == L().MAX)
    assert(#L().zone({ x = 1, y = 1, z = 5 }, { x = 9, y = 9, z = 5 }, function() return true end, {}, 2) == 2)
end
T.test_duree = function() local l = L(); assert(l.duree(0) == 400 and l.duree(5) == 300 and l.duree(20) == 100) end
T.test_planteur = function()
    local l, a, b = L(), { id = 1, niveau = 0, distance = 5 }, { id = 2, niveau = 8, distance = 20 }
    assert(l.planteur({ a, b }).id == 2 and l.planteur({ a, { id = 3, niveau = 8, distance = 200 } }).id == 1 and l.planteur({}) == nil)
end
T.test_croissance = function()
    local l = L(); local reste = function(engrais) return (l.TROIS_ANS - l.age(engrais)) / l.TROIS_ANS * 3 end
    assert(math.abs(reste(false) - 1.5) < 0.01, 'deux fois plus vite'); assert(math.abs(reste(true) - 1) < 0.01, 'un an avec engrais'); assert(l.age(true) % 1 == 0)
end
local function monde(f) return function(F)
    local A = reqscript('tradfr/modules/contenu/arbres')
    local J = { t = 0, nains = { [1] = { x = 0, y = 0, z = 5, niveau = 5 } }, plantes = {}, dits = {}, partie = {}, tache = {}, gains = {} }
    local vieux = { A.acces, A.memoire }
    A.acces = { pret = function() return not J.ferme end, instant = function() return J.t end, alerte = function() return J.alerte end, fantomes = function() end,
        libre = function(x, y, z) return not J.plantes[x .. ',' .. y] and not J.mur end, arbres = function() return {} end,
        candidats = function() local r = {}; for id, n in pairs(J.nains) do if not J.tache[id] and not n.besoin then r[#r + 1] = { id = id, niveau = n.niveau, distance = 1 } end end return r end,
        nain = function(id) local n = J.nains[id]; return n and { x = n.x, y = n.y, z = n.z, tache = J.tache[id], niveau = n.niveau, besoin = n.besoin } end,
        appeler = function(id) J.tache[id] = true end, guider = function() end, tenir = function() end, liberer = function(id) J.tache[id] = nil end,
        planter = function(x, y, _, e) if J.rate then return false end J.plantes[x .. ',' .. y] = e and 'engrais' or 'simple'; return true end,
        potasse = function() return J.sac end, potasses = function() return J.sac and 1 or 0 end, prendre = function(s) if J.sac and J.sac.id == s then J.sac = nil; J.pris = (J.pris or 0) + 1; return true end return false end, apprendre = function(id) J.gains[#J.gains + 1] = id end,
        annoncer = function(q, n, e) J.dits[#J.dits + 1] = q .. (n or '') .. ((e or 0) > 0 and '+' .. e or '') end }
    A.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end, garder = function(x) J.partie.t = F.json.encode(x) end }
    function J.passer(n) for _ = 1, n do J.t = J.t + 50; A.avancer() end end
    A.oublier()
    local ok, e = pcall(f, A, J)
    A.acces, A.memoire = vieux[1], vieux[2]
    A.oublier()
    assert(ok, e)
end end
T.test_un_nain_plante = monde(function(A, J)
    assert(A.tracer({ x = 1, y = 1, z = 5 }, { x = 2, y = 2, z = 5 }) == 1); A.oublier(); assert(#A.prevus() == 1, 'gardé avec le fort')
    J.passer(3); assert(J.tache[1]); J.passer(20); assert(#A.prevus() == 1, 'en route')
    J.nains[1].x, J.nains[1].y = 1, 1; J.passer(5); assert(not next(J.plantes)); J.passer(3)
    assert(J.plantes['1,1'] and #A.prevus() == 0 and not J.tache[1] and J.gains[1] == 1 and J.dits[1] == 'fini1')
end)
T.test_engrais = monde(function(A, J)
    J.sac = { id = 77, x = 9, y = 9, z = 4 }; assert(not A.engrais()); A.regler_engrais(true)
    A.tracer({ x = 1, y = 1, z = 5 }, { x = 4, y = 1, z = 5 }); A.oublier(); assert(A.engrais() and #A.prevus() == 2, 'réglage gardé avec le fort')
    J.passer(2); J.nains[1].x, J.nains[1].y = 1, 1; J.passer(12); assert(not next(J.plantes), 'la potasse d\'abord')
    local n = J.nains[1]; n.x, n.y, n.z = 9, 9, 4; J.passer(1); assert(J.pris == 1); n.x, n.y, n.z = 1, 1, 5; J.passer(8); assert(J.plantes['1,1'] == 'engrais')
    n.x = 4; J.passer(8); assert(J.plantes['4,1'] == 'engrais' and J.pris == 1 and J.dits[1] == 'fini2+2', 'un sac sert plusieurs fois')
end)
T.test_engrais_manquant = monde(function(A, J)
    A.regler_engrais(true); A.tracer({ x = 1, y = 1, z = 5 }, { x = 1, y = 1, z = 5 }); J.nains[1].x, J.nains[1].y = 1, 1; J.passer(12); assert(J.plantes['1,1'] == 'simple', 'on plante quand même')
end)
T.test_potasse_volee = monde(function(A, J)
    J.sac = { id = 77, x = 9, y = 9, z = 4 }; A.regler_engrais(true); A.tracer({ x = 1, y = 1, z = 5 }, { x = 1, y = 1, z = 5 }); J.passer(2); J.sac = nil
    local n = J.nains[1]; n.x, n.y, n.z = 9, 9, 4; J.passer(1); n.x, n.y, n.z = 1, 1, 5; J.passer(8); assert(J.plantes['1,1'] == 'simple')
end)
T.test_besoin_et_alerte = monde(function(A, J)
    A.tracer({ x = 1, y = 1, z = 5 }, { x = 1, y = 1, z = 5 }); J.alerte = true; J.passer(3); assert(not J.tache[1]); J.alerte = false; J.passer(2); assert(J.tache[1])
    J.nains[1].besoin = true; J.passer(1); assert(not J.tache[1] and #A.prevus() == 1, 'il mange, le plant attend')
end)
T.test_sol_perdu = monde(function(A, J) A.tracer({ x = 1, y = 1, z = 5 }, { x = 1, y = 1, z = 5 }); J.passer(2); J.mur = true; J.passer(1); assert(#A.prevus() == 0 and not J.tache[1] and #J.gains == 0) end)
T.test_rien_ne_pousse = monde(function(A, J)
    A.tracer({ x = 1, y = 1, z = 5 }, { x = 1, y = 1, z = 5 }); J.rate = true; J.nains[1].x, J.nains[1].y = 1, 1; J.passer(12); assert(#A.prevus() == 0 and J.dits[1] == 'rate')
end)
T.test_mort_du_planteur = monde(function(A, J) A.tracer({ x = 1, y = 1, z = 5 }, { x = 1, y = 1, z = 5 }); J.passer(2); J.nains = {}; J.passer(2); assert(#A.prevus() == 1) end)
T.test_effacer = monde(function(A, J)
    A.tracer({ x = 1, y = 1, z = 5 }, { x = 7, y = 1, z = 5 }); J.passer(2); assert(#A.prevus() == 3); assert(A.effacer({ x = 1, y = 0, z = 5 }, { x = 4, y = 3, z = 5 }) == 2 and #A.prevus() == 1)
end)
T.test_eteint_dans_overhaul = function(F)
    local G, R = reqscript('tradfr/socle/reglages'), reqscript('tradfr/socle/registre'); G._fs, G._json = F.fs, F.json; G.charger()
    local vieux, dehors = R.modules.essai_pack, false
    R.modules.essai_pack = { def = { id = 'essai_pack', eteint = function() return dehors end }, etat = 'inactif' }
    assert(G.module_actif('essai_pack')); dehors = true; assert(not G.module_actif('essai_pack')); G.module_choisir('essai_pack', true); local ok = G.module_actif('essai_pack')
    R.modules.essai_pack = vieux; assert(ok, 'le choix du joueur passe avant')
end
return T
