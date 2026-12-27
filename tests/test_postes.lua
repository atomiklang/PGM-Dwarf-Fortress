-- Responsables du royaume : niveau, humeur, rang, droits, apprentissage.
local T = {}
local function L() return reqscript('tradfr/modules/contenu/postes-logique') end
local function nain(t) local r = { id = 1, nom = 'Urist', niveaux = {}, focus = 100, stress = 3 }; for k, v in pairs(t or {}) do r[k] = v end return r end
T.test_niveau = function()
    local l = L()
    assert(l.niveau('commerce', { APPRAISAL = 4, NEGOTIATION = 7 }) == 7 and l.niveau('commerce', {}) == 0)
    assert(l.niveau('missions', { arme = 9 }) == 4 and l.niveau('missions', { arme = 9, LEADERSHIP = 6 }) == 6)
end
T.test_efficacite = function()
    local l = L()
    assert(l.efficacite(nain()) == 100)
    assert(l.efficacite(nain{ focus = 140 }) == 120 and l.efficacite(nain{ focus = 70 }) == 75 and l.efficacite(nain{ focus = 10 }) == 60)
    assert(l.efficacite(nain{ stress = 1 }) == 75 and l.efficacite(nain{ sans_bureau = true }) == 75)
    assert(l.efficacite(nain{ stress = 0 }) == 0, 'à bout : il refuse')
    assert(l.efficacite(nain{ focus = 10, stress = 1, sans_bureau = true }) == 25, 'jamais moins du quart')
end
T.test_rang = function()
    local l = L()
    assert(l.rang(nil) == 0)
    local r, e = l.rang(nain{ service = 'commerce', niveaux = { APPRAISAL = 6 } }); assert(r == 3 and e == 6)
    assert(l.rang(nain{ service = 'commerce', niveaux = { APPRAISAL = 6 }, focus = 70 }) == 2, 'distrait, il vaut moins')
    assert(l.rang(nain{ service = 'commerce', niveaux = { APPRAISAL = 15 }, stress = 0 }) == 0)
    assert(l.rang(nain{ service = 'commerce' }) == 1 and l.rang(nain{ service = 'commerce', niveaux = { APPRAISAL = 10 } }) == 4)
end
T.test_droits_croissants = function()
    local l = L()
    for s, d in pairs(l.DROITS) do for r = 1, 4 do for k, v in pairs(d[r]) do
        if type(v) == 'number' then local moins = k == 'prix' or k == 'pierres' or k == 'jours'; assert(moins and v <= (d[r - 1][k] or 9) or not moins and v >= (d[r - 1][k] or 0), s .. r .. k) end
    end end end
end
local function monde(f) return function()
    local P, J = reqscript('tradfr/modules/contenu/postes'), { gains = {} }
    local vieux = P.acces
    P.acces = { responsables = function(s) return J[s] or {} end, former = function(id, m, n) J.gains[#J.gains + 1] = id .. m .. n end }
    local ok, e = pcall(f, P, J); P.acces = vieux; assert(ok, e)
end end
T.test_meilleur_responsable = monde(function(P, J)
    assert(P.de('commerce') == nil and P.droits('commerce').commandes == 0)
    J.commerce = { nain{ id = 1, niveaux = { APPRAISAL = 2 } }, nain{ id = 2, niveaux = { APPRAISAL = 8 } } }
    local d = P.de('commerce'); assert(d.id == 2 and d.rang == 3 and d.niveau == 8)
    assert(P.droits('commerce').contrats == 2)
end)
T.test_refus_explique = monde(function(P, J)
    assert(P.pourquoi('commerce', 1).fr:find('Nobles'))
    J.commerce = { nain{ stress = 0 } }; assert(P.pourquoi('commerce', 1).fr:find('à bout'))
    J.commerce = { nain{ niveaux = { APPRAISAL = 1 } } }; assert(P.pourquoi('commerce', 1) == nil and P.pourquoi('commerce', 2).fr:find('3'))
end)
T.test_apprend_en_faisant = monde(function(P, J)
    P.apprendre('commerce'); assert(#J.gains == 0)
    J.commerce = { nain{ id = 7, niveaux = { APPRAISAL = 1, NEGOTIATION = 3 } } }; P.apprendre('commerce'); assert(J.gains[1]:find('^7NEGOTIATION'), J.gains[1])
end)
T.test_textes_courts = function()   -- « niveau 10 : » et la suite tiennent à côté du titre
    for s, l in pairs(L().OUVRE) do for _, t in ipairs(l) do for _, x in pairs(t) do local n = select(2, x:gsub('[^\128-\191]', '')); assert(n <= 22, s .. ' ' .. x .. ' ' .. n) end end end
end
return T
