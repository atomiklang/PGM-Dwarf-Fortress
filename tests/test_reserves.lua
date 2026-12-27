-- Réserves des villes : petit compteur PGM par marchandise, sans aucun autre mod.
local T = {}
local function Lo() return reqscript('tradfr/modules/contenu/reserves-logique') end

function T.test_plafond_suit_la_population()
    local M = Lo()
    local petite, grande = M.plafond('meat', 100, 7), M.plafond('meat', 400, 7)
    assert(petite > 0 and math.abs(grande - 4 * petite) <= 4 and M.plafond('meat', 0, 7) == 0)
    assert(M.plafond('meat', 1e6, 7) == M.plafond('meat', 1000, 7), 'une capitale ne déborde pas')
    assert(M.plafond('meat', 15, 7) == M.plafond('meat', 60, 7), 'un hameau remplit tout de même un convoi')
    assert(M.plafond('inconnu', 100, 7) == 0)
end
function T.test_villes_differentes()
    local M, vus, n = Lo(), {}, 0
    for id = 1, 20 do local p = M.plafond('bars', 1000, id); if not vus[p] then vus[p] = true; n = n + 1 end end
    assert(n > 5 and M.plafond('bars', 1000, 3) == M.plafond('bars', 1000, 3), 'chaque ville a ses points forts, toujours les mêmes')
end
function T.test_remonte_chaque_saison()
    local M = Lo()
    assert(M.remonter(0, 200, 1) == 10 and M.remonter(195, 200, 4) == 200 and M.remonter(0, 200, 1000) == 200)
    assert(M.remonter(0, 3, 1) == 1, 'jamais bloquée à zéro')
    assert(M.remonter(250, 200, 1) == 200, 'la population a baissé')
end
function T.test_nombres_entiers()
    local M = Lo()
    for cle in pairs(M.BIENS) do local p = M.plafond(cle, 137, 11); assert(p == math.floor(p) and M.remonter(1, p, 3) % 1 == 0, cle) end
end
function T.test_toutes_dans_une_famille()
    local V = reqscript('tradfr/modules/contenu/villes-logique')
    for cle, b in pairs(Lo().BIENS) do assert(V.famille(cle) and b.pile >= 1, cle) end
end

local function prepare(F, partie)
    local M = reqscript('tradfr/modules/contenu/reserves')
    local J = { saison = 10, partie = partie or {}, gardes = 0, villes = { [5] = { habitants = 200, biens = { bars = true, meat = true } } } }
    M.acces = { saison = function() return J.saison end, ville = function(id) return J.villes[id] end }
    M.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end,
        garder = function(v) J.gardes = J.gardes + 1; J.partie.t = F.json.encode(v) end }
    M.oublier()
    return M, J
end
function T.test_pleine_au_debut_puis_gardee(F)
    local M, J = prepare(F)
    local r = M.de(5)
    assert(r.bars == Lo().plafond('bars', 200, 5) and r.meat > 0 and r.wood == nil, 'seulement ce que son peuple connaît')
    assert(M.prendre(5, 'bars', 4)); local reste = M.de(5).bars
    M.oublier()
    assert(M.de(5).bars == reste and reste == Lo().plafond('bars', 200, 5) - 4, 'gardée avec la partie')
    local g = J.gardes; for _ = 1, 50 do M.de(5) end
    assert(J.gardes == g, 'regarder la fenêtre n’écrit rien')
end
function T.test_prendre_trop(F)
    local M = prepare(F)
    local n = M.de(5).bars
    assert(not M.prendre(5, 'bars', n + 1) and M.de(5).bars == n and not M.prendre(5, 'wood', 1) and not M.prendre(99, 'bars', 1))
end
function T.test_rendre_et_saison(F)
    local M, J = prepare(F)
    local n = M.de(5).bars
    M.prendre(5, 'bars', n); M.rendre(5, 'bars', 2); M.rendre(5, 'inconnu', 3)
    assert(M.de(5).bars == 2 and M.de(5).inconnu == nil)
    J.saison = 12
    assert(M.de(5).bars == Lo().remonter(2, n, 2))
end
function T.test_ville_inconnue_ou_memoire_abimee(F)
    local M = prepare(F, { t = '{["villes"]={["5"]={["saison"]="x"},["z"]=3}}' })
    assert(M.de(99) == nil and M.de(5).bars > 0)
end
function T.test_sous_type_jamais_vide()
    local M = reqscript('tradfr/modules/contenu/reserves')
    local vecteur = setmetatable({}, { __index = function(_, k) return ({ [0] = 40, [1] = 41 })[k] end, __len = function() return 2 end })
    local du_jeu = newproxy(true); getmetatable(du_jeu).__index = getmetatable(vecteur).__index; getmetatable(du_jeu).__len = function() return 2 end
    for k = 1, 2 do
        local function h(n) return math.min(k, n) end
        assert(M.piocher({ { 'ARMOR', { 7, 9 }, { { 0, 3 } } } }, h, { ARMOR = 25 })[2] == ({ 7, 9 })[k], 'notre liste')
        assert(M.piocher({ { 'WEAPON', du_jeu, { { 0, 3 } } } }, h, { WEAPON = 24 })[2] == 39 + k, 'liste du jeu')
    end
    assert(M.piocher({ { 'BAR', nil, { { 0, 3 } } } }, function() return 1 end, { BAR = 0 })[2] == -1)
end
return T
