-- Commandes et contrats : prix, objets donnés, demandes des voisins.
local T = {}
local function L() return reqscript('tradfr/modules/contenu/commerce-logique') end
local function suite(...) local v, i = { ... }, 0; return function() i = i + 1; return v[i] or v[#v] end end

function T.test_prix_de_la_moitie_au_double()
    local M = L()   -- viande : 200 pour cent habitants
    assert(M.facteur('meat', 0, 100, 0) == 2 and M.facteur('meat', 200, 100, 0) == 1 and M.facteur('meat', 300, 100, 0) == 0.5 and M.facteur('meat', 900, 100, 0) == 0.5)
    assert(M.prix(10, 'meat', 200, 100, 0, 3) == 30 and M.prix(10, 'meat', 200, 100, 100, 3) == 24 and M.prix(10, 'meat', 200, 100, -100, 3) == 36)
    assert(M.prix(0, 'meat', 200, 100, 0, 3) == 3, 'rien n’est gratuit')
end
function T.test_disponible()
    local M = L(); assert(M.disponible('meat', 100) == 10 and M.disponible('bars', 1000) == 30 and M.disponible('bars', 1) == 0)
end
local function total(objets, ids) local n = 0; for _, i in ipairs(ids) do for _, o in ipairs(objets) do if o.id == i then n = n + o.poids end end end return n end
function T.test_choisir_au_plus_juste()
    local M = L()
    local o = { { id = 1, poids = 50 }, { id = 2, poids = 30 }, { id = 3, poids = 30 }, { id = 4, poids = 10 } }
    local ids, s = M.choisir(o, 60); assert(s == 60 and total(o, ids) == 60)
    ids, s = M.choisir(o, 45); assert(s == 50 and total(o, ids) == 50, s)
    assert(M.choisir(o, 121) == nil and M.choisir({}, 5) == nil and M.choisir(o, 0) == nil)
    ids, s = M.choisir({ { id = 1, poids = 7 }, { id = 2, poids = 100 } }, 50); assert(#ids == 1 and s == 100, 'le petit objet inutile est rendu')
end
function T.test_choisir_jamais_en_dessous()
    local M = L(); math.randomseed(3)
    for _ = 1, 400 do
        local o, t = {}, 0
        for i = 1, math.random(1, 12) do o[i] = { id = i, poids = math.random(0, 40), premier = math.random() < 0.3 }; t = t + o[i].poids end
        local but = math.random(1, 150); local ids, s = M.choisir(o, but)
        assert((ids ~= nil) == (t >= but)); if ids then assert(s >= but and total(o, ids) == s) end
    end
end
function T.test_pieces_d_abord()
    local M = L(); local ids = M.choisir({ { id = 1, poids = 20 }, { id = 2, poids = 20, premier = true } }, 20); assert(#ids == 1 and ids[1] == 2)
end
local function voisin() return { civ = 4, ville = 8, note = 10, biens = { bars = { stock = 60, valeur = 50 }, meat = { stock = 200, valeur = 10 }, wood = { stock = 0, valeur = 5 } } } end
function T.test_demande()
    local M = L()
    assert(M.demande({ voisin() }, 2, 50, suite(0)) == nil and M.demande({}, 0, 50, suite(0)) == nil and M.demande({ voisin() }, 0, 50, suite(0.9)) == nil)
    math.randomseed(5)
    for _ = 1, 300 do
        local d = M.demande({ voisin() }, 0, math.random(1, 200), math.random)
        if d then
            assert(d.cle ~= d.paie.cle and d.paie.cle ~= 'wood', 'ne paie pas avec ce qu’il n’a pas')
            assert(d.unites >= 3 and d.unites % 1 == 0 and d.paie.objets >= 1 and d.paie.objets % 1 == 0 and d.paie.objets <= M.MAX_OBJETS)
        end
    end
end
function T.test_contrat_rentable()
    local M = L(); local d = M.demande({ voisin() }, 0, 0, suite(0, 0, 0.99, 0, 0))   -- demande du bois, paie en barres
    assert(d.cle == 'wood' and d.paie.cle == 'bars' and d.paie.objets * 50 >= d.unites * 5)
end
return T
