-- Instincts des animaux sauvages : qui fuit qui, qui fait face, où fuir.
local T = {}
local function L() return reqscript('tradfr/modules/contenu/instincts-logique') end
local loup, cerf, elephant, renard = { predateur = true, taille = 40000 }, { taille = 140000 }, { taille = 5000000, herbivore = true }, { predateur = true, taille = 6000 }
T.test_qui_fait_peur = function()
    local l = L()
    assert(l.fait_peur(loup, { taille = 50000 }) and not l.fait_peur(renard, cerf) and not l.fait_peur(loup, elephant) and not l.fait_peur(cerf, { taille = 1000 }))
    assert(l.fait_peur(loup, cerf), 'un loup inquiète un cerf'); assert(not l.fait_peur({ predateur = true, taille = 225000 }, loup), 'les chasseurs ne se fuient pas')
end
T.test_geant = function() local l = L(); assert(l.geant(elephant) and not l.geant(cerf) and not l.geant({ taille = 5000000 }) and not l.geant({ taille = 5000000, predateur = true, herbivore = true })) end
T.test_fuite = function()
    local l = L()
    local d = l.fuite({ x = 10, y = 10 }, { x = 8, y = 10 }, function() return true end); assert(d.x > 18 and d.y == 10)
    d = l.fuite({ x = 10, y = 10 }, { x = 8, y = 10 }, function(x) return x < 12 end); assert(d and d.x < 12 and (d.y > 14 or d.y < 6), 'contourne le mur')
    assert(l.fuite({ x = 1, y = 1 }, { x = 2, y = 2 }, function() return false end) == nil)
    assert(l.fuite({ x = 5, y = 5 }, { x = 5, y = 5 }, function() return true end), 'même case')
end
local function monde(f) return function()
    local I, J = reqscript('tradfr/modules/contenu/instincts'), { faits = {}, betes = {} }
    local vieux = I.acces
    I.acces = { pret = function() return true end, betes = function() return J.betes end, libre = function() return true end, fuir = function(id, d, p) J.faits[#J.faits + 1] = 'fuit' .. id .. '-' .. p end,
        sang_froid = function(id) J.faits[#J.faits + 1] = 'froid' .. id end, rage = function(id) J.faits[#J.faits + 1] = 'rage' .. id end }
    I.oublier()
    local ok, e = pcall(f, I, J); I.acces = vieux; I.oublier(); assert(ok, e)
end end
local function bete(id, x, k) local r = { id = id, x = x, y = 5, z = 3, blessures = 0 }; for c, v in pairs(k) do r[c] = v end return r end
T.test_troupeau_et_loup = monde(function(I, J)
    J.betes = { bete(1, 5, loup), bete(2, 9, cerf), bete(3, 40, cerf) }; I.avancer(); table.sort(J.faits)
    assert(table.concat(J.faits, ' ') == 'froid1 fuit2-1', table.concat(J.faits, ' '))
    J.faits = {}; I.avancer(); assert(#J.faits == 1 and J.faits[1] == 'fuit2-1', 'le sang-froid une seule fois')
end)
T.test_autre_etage = monde(function(I, J) J.betes = { bete(1, 5, loup), bete(2, 6, cerf) }; J.betes[2].z = 4; I.avancer(); assert(#J.faits == 1) end)
T.test_elephant_blesse = monde(function(I, J)
    J.betes = { bete(5, 5, elephant) }; I.avancer(); assert(#J.faits == 0); J.betes[1].blessures = 1; I.avancer(); I.avancer(); assert(#J.faits == 1 and J.faits[1] == 'rage5')
end)
return T
