--@module = true
-- TradFr — Replanter des arbres : où mettre les plants, qui s'en charge, en combien de temps. Aucun accès au jeu ici.

MAX, ECART = 60, 3        -- plants prévus au plus ; cases entre deux troncs, sinon une pousse meurt étouffée
EN_MEME_TEMPS = 2         -- planteurs au plus : le fort doit continuer à vivre

TROIS_ANS = 120960        -- âge où le jeu change une pousse en arbre, 403 200 instants par an, compté tous les dix instants
DOSES = 4                 -- arbres nourris par une barre de potasse

-- Âge donné à la pousse : un arbre planté met un an et demi au lieu de trois, un an avec engrais.
function age(engrais) return engrais and TROIS_ANS * 2 / 3 or TROIS_ANS / 2 end
local function loin(l, x, y, z)
    for _, p in ipairs(l) do if p.z == z and math.max(math.abs(p.x - x), math.abs(p.y - y)) < ECART then return false end end
    return true
end
-- Plants d'un rectangle, espacés, en suivant le terrain. libre(x, y, z) ; voisins = arbres et plants déjà là ; reste = places encore permises.
function zone(a, b, libre, voisins, reste)
    local r = {}
    for y = math.min(a.y, b.y), math.max(a.y, b.y) do
        for x = math.min(a.x, b.x), math.max(a.x, b.x) do
            if #r >= math.min(MAX, reste or MAX) then return r end
            if loin(r, x, y, a.z) and loin(voisins, x, y, a.z) and libre(x, y, a.z) then r[#r + 1] = { x = x, y = y, z = a.z } end
        end
    end
    return r
end
function duree(niveau) return math.max(100, 400 - 20 * niveau) end   -- instants
-- Un bon planteur vaut un détour, pas la traversée de la carte.
function planteur(candidats)
    local mieux, s
    for _, c in ipairs(candidats) do
        local v = c.distance - 5 * c.niveau
        if not s or v < s or v == s and c.id < mieux.id then mieux, s = c, v end
    end
    return mieux
end
