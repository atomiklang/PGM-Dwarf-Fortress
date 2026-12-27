--@module = true
-- TradFr — Routes, dangers et murailles : ce qui menace un trajet, ce que coûtent les travaux. Aucun accès au jeu ici.

local VL = reqscript('tradfr/modules/contenu/villes-logique')
RISQUES = { camp = 9, taniere = 6, ennemi = 12 }   -- chances sur cent d'une attaque, par danger au bord du chemin
local MAX, PRES = 60, 2                            -- risque au plus ; cases du monde entre un danger et le chemin
MUR = { pierres = 15, jours = 14 }

-- Cases du monde traversées, de a à b compris.
function chemin(a, b)
    local n, r = math.max(math.abs(b.x - a.x), math.abs(b.y - a.y)), {}
    for i = 0, n do
        local t = n == 0 and 0 or i / n
        r[i + 1] = { x = math.floor(a.x + (b.x - a.x) * t + 0.5), y = math.floor(a.y + (b.y - a.y) * t + 0.5) }
    end
    return r
end
-- lieux = { { id, sorte, x, y, nom } } -> ceux qui bordent le chemin, dans l'ordre où l'on passe, avec leur case.
function dangers(route, lieux, sauf)
    local r = {}
    for _, l in ipairs(lieux) do
        local mieux, ou
        for i, c in ipairs(l.id ~= sauf and route or {}) do
            local d = math.max(math.abs(c.x - l.x), math.abs(c.y - l.y))
            if d <= PRES and (not mieux or d < mieux) then mieux, ou = d, i end
        end
        if ou then r[#r + 1] = { id = l.id, sorte = l.sorte, nom = l.nom, case = ou, part = #route > 1 and (ou - 1) / (#route - 1) or 0 } end
    end
    table.sort(r, function(a, b) if a.case ~= b.case then return a.case < b.case end return a.id < b.id end)
    return r
end
-- Une route divise le risque par deux, une muraille l'annule là où elle se dresse.
function risque(liste, route, murs)
    local n = 0
    for _, d in ipairs(liste) do if not (murs and murs[d.id]) then n = n + RISQUES[d.sorte] end end
    return math.min(MAX, math.ceil(route and n / 2 or n))
end
function trajet(distance, route) local j = VL.trajet(distance); return route and math.max(1, math.ceil(j / 2)) or j end
function travaux(distance) return { pierres = math.max(10, distance * 3), jours = 7 + distance * 2 } end
function selon(t, d) return { pierres = math.ceil(t.pierres * d.pierres), jours = math.ceil(t.jours * d.jours) } end   -- d : droits du responsable
function entretien(distance, murs) return math.max(3, math.ceil(distance / 2)) + 3 * murs end   -- pierres par an

-- Le sort d'un convoi, tiré au départ : objets perdus en route.
function pertes(objets, chances, hasard)
    if chances <= 0 or hasard() * 100 >= chances then return 0 end
    return hasard() < 0.2 and objets or math.ceil(objets / 2)
end
