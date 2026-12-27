-- Carte du monde : points d'écriture, choix et placement des noms.
local T = {}
local function M() return reqscript('tradfr/modules/interface/carte-logique') end
local function libre() return false end

function T.test_ancre_au_large()
    -- une mer de 9 x 9 (1) avec une côte (2) à droite
    local a = M().ancres(12, 9, function(x) return x < 9 and 1 or 2 end)
    assert(a[1].taille == 81 and #a[1].points == 1 and a[1].points[1].x == 4 and a[1].points[1].y == 4)
    assert(a[2].taille == 27 and a[2].points[1].x == 10)
end
function T.test_region_en_deux_morceaux()
    local a = M().ancres(9, 5, function(x, y) return (x < 5 or x == 8) and 7 or 1 end)
    assert(a[7].points[1].x == 2 and a[7].points[1].y == 2, 'dans le plus grand morceau, jamais entre les deux')
end
function T.test_ocean_plusieurs_noms()
    local a = M().ancres(120, 60, function() return 1 end)
    assert(#a[1].points > 1)
end
function T.test_placer()
    local l = { { texte = 'Petit', x = 20, y = 5, poids = 5 }, { texte = 'Grande mer', x = 20, y = 5, poids = 90 }, { texte = 'Autre', x = 50, y = 5, poids = 9 } }
    local r = M().placer(l, 80, 25, libre, 25)
    assert(#r == 2 and r[1].texte == 'Grande mer' and r[1].x1 == 15 and r[2].texte == 'Autre', 'le plus grand gagne la place')
end
function T.test_placer_bords_et_obstacles()
    local r = M().placer({ { texte = 'Bord', x = 0, y = 5, poids = 5 }, { texte = 'Ville', x = 40, y = 5, poids = 5 }, { texte = 'Haut', x = 40, y = -1, poids = 5 } },
        80, 25, function(x, y) return x == 41 and y == 5 end, 25)
    assert(#r == 0)
end
function T.test_placer_une_fois_et_limite()
    local l = {}
    for i = 1, 9 do l[i] = { texte = 'Mer', x = 20, y = 2 * i, poids = 5 } end
    assert(#M().placer(l, 80, 25, libre, 25) == 1)
    for i = 1, 9 do l[i] = { texte = 'M' .. i, x = 20, y = 2 * i, poids = 5 } end
    assert(#M().placer(l, 80, 25, libre, 4) == 4)
end
function T.test_tranches()
    local m = M()
    assert(m.tranche(0) == nil and m.tranche(49) == 1 and m.tranche(50) == 2 and m.tranche(249) == 3 and m.tranche(250) == 4)
    assert(m.environ(3).fr == 'quelques-uns' and m.environ(6).fr == 'une dizaine' and m.environ(400).fr == 'des centaines')
end
function T.test_trait()
    local m = M()
    local l, vues = m.semer({ { 0, 0 }, { 35, 14 }, { 52, 90 }, { 200, 91 } }, 10, 16), {}
    for i, p in ipairs(l) do
        local c = math.floor(p[1] / 10) .. ',' .. math.floor(p[2] / 16)
        assert(not vues[c], 'deux pavés dans la case ' .. c); vues[c] = true
        if i > 1 then assert(math.abs(p[1] - l[i - 1][1]) < 21 and math.abs(p[2] - l[i - 1][2]) < 33, 'pas de trou') end
    end
    assert(#l >= 20 and l[1][1] == 0)
    assert(#m.semer({}, 10, 16) == 0 and #m.semer({ { 5, 5 }, { 5, 5 } }, 10, 16) == 0)
end
return T
