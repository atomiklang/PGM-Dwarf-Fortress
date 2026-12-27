--@module = true
-- TradFr — Réserves des villes : combien chacune garde de chaque marchandise. Aucun accès au jeu ici.
-- Pas d'économie simulée : un plafond selon la population, entamé par nos convois, qui remonte à chaque saison.

-- cent = réserve pour cent habitants ; pile = unités dans un objet.
BIENS = {
    bars = { cent = 60, pile = 1 }, weapons = { cent = 20, pile = 1 }, armour = { cent = 20, pile = 1 }, ammunition = { cent = 300, pile = 25 },
    meat = { cent = 200, pile = 5 }, crops = { cent = 200, pile = 5 }, cheese = { cent = 100, pile = 5 },
    wood = { cent = 100, pile = 1 }, stone = { cent = 150, pile = 1 }, leather = { cent = 60, pile = 1 }, cloth = { cent = 60, pile = 1 }, cut_gems = { cent = 20, pile = 1 },
    crafts = { cent = 60, pile = 1 },
}
local HABITANTS_MIN, HABITANTS_MAX, REMONTEE = 60, 1000, 0.05   -- un hameau garde tout de même de quoi remplir un convoi

-- Chaque ville a ses points forts, de la moitié à une fois et demie : tirés de son numéro, donc toujours les mêmes.
local function facteur(cle, id)
    local n = id * 7919
    for i = 1, #cle do n = n + cle:byte(i) * 31 * i end
    return (50 + n % 101) / 100
end
function plafond(cle, habitants, id)
    local b = BIENS[cle]
    if not b or habitants <= 0 then return 0 end
    return math.floor(b.cent * math.max(HABITANTS_MIN, math.min(habitants, HABITANTS_MAX)) / 100 * facteur(cle, id))
end
function remonter(n, max, saisons)
    return math.min(max, n + math.max(0, saisons) * math.ceil(max * REMONTEE))
end
