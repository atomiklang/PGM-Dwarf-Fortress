--@module = true
-- TradFr — Monde varié : règles pures (sans le jeu).
-- Comme sur Terre : un équateur chaud et dur, deux petits pôles froids et durs, et dans chaque hémisphère
-- une bande douce entourée de terres moyennes. Les valeurs changent peu à peu, sans frontière nette.

-- 0 à l'équateur, 1 aux pôles.
function distance(y, h) return math.abs(2 * y / (h - 1) - 1) end

function bande(d)
    if d < 0.25 then return 'chaud' elseif d > 0.85 then return 'froid'
    elseif d >= 0.40 and d <= 0.65 then return 'facile' end
    return 'moyen'
end

-- Courbe en segments : { distance, valeur basse, valeur haute }.
local function entre(courbe, d)
    for i = 2, #courbe do
        local a, b = courbe[i - 1], courbe[i]
        if d <= b[1] then
            local t = (d - a[1]) / (b[1] - a[1])
            return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
        end
    end
    return courbe[#courbe][2], courbe[#courbe][3]
end
local function arrondi(v) return math.floor(v + 0.5) end

local SAUVAGERIE = { { 0, 45, 100 }, { 0.20, 40, 95 }, { 0.40, 0, 50 }, { 0.65, 0, 50 }, { 0.85, 40, 95 }, { 1, 45, 100 } }
local CHALEUR = { { 0, -999, 999 }, { 0.30, -999, 999 }, { 0.3001, 20, 90 }, { 0.40, 42, 64 }, { 0.62, 42, 64 },
    { 0.80, 12, 64 }, { 0.8001, -999, 999 }, { 1, -999, 999 } }
local PLUIE = { { 0, 0, 100 }, { 0.25, 0, 100 }, { 0.40, 12, 100 }, { 0.65, 12, 100 }, { 0.85, 0, 100 }, { 1, 0, 100 } }
local DRAINAGE = { { 0, 0, 100 }, { 0.25, 0, 100 }, { 0.40, 24, 100 }, { 0.65, 24, 100 }, { 0.85, 0, 100 }, { 1, 0, 100 } }   -- moins de marais
local MONTAGNE = 150   -- au-delà de cette altitude, le jeu fait une montagne

local function etaler(courbe, d, v)
    local bas, haut = entre(courbe, d)
    return arrondi(bas + (haut - bas) * math.max(0, math.min(100, v)) / 100)
end
function sauvagerie(d, v) return etaler(SAUVAGERIE, d, v) end
function pluie(d, v) return etaler(PLUIE, d, v) end
function drainage(d, v) return etaler(DRAINAGE, d, v) end
function temperature(d, v, altitude)
    if altitude >= MONTAGNE then return v end
    local bas, haut = entre(CHALEUR, d)
    return arrondi(math.max(bas, math.min(haut, v)))
end

local function mer(k) return k:find('OCEAN') ~= nil or k:find('LAKE') ~= nil end

-- Numérote les terres reliées à pied (le jeu ne le fait qu'après la fin du contrôle).
local function continents_de(w, h, cases)
    local terre, n = {}, 0
    for depart = 0, w * h - 1 do
        if not terre[depart] and not mer(cases[depart].biome) then
            n = n + 1; terre[depart] = n
            local pile = { depart }
            while #pile > 0 do
                local i = table.remove(pile); local x, y = i % w, math.floor(i / w)
                for _, v in ipairs({ x > 0 and i - 1 or -1, x < w - 1 and i + 1 or -1, y > 0 and i - w or -1, y < h - 1 and i + w or -1 }) do
                    if v >= 0 and not terre[v] and not mer(cases[v].biome) then terre[v] = n; pile[#pile + 1] = v end
                end
            end
        end
    end
    return terre
end

-- Ce que le terrain contient. lire(x, y) -> { biome, sauvage, riviere }.
function bilan(w, h, lire)
    local cases = {}
    for y = 0, h - 1 do for x = 0, w - 1 do cases[y * w + x] = lire(x, y) end end
    local terre = continents_de(w, h, cases)
    local b = { facile = 0, nord = 0, sud = 0, foret = 0, prairie = 0, riviere = 0, moyen = 0, chaud = 0, froid = 0, montagne = 0, continent = 0 }
    local continents = {}
    for x = 1, w - 2 do for y = 1, h - 2 do
        local c = cases[y * w + x]; local k = c.biome
        if not mer(k) then
            local id = terre[y * w + x]
            local t = continents[id] or { cases = 0, montagne = 0, facile = 0 }
            continents[id] = t; t.cases = t.cases + 1
            local froid, chaud = k == 'GLACIER' or k == 'TUNDRA' or k == 'FOREST_TAIGA', k:find('TROPICAL') or k:find('DESERT')
            if k == 'MOUNTAIN' then b.montagne = b.montagne + 1; t.montagne = t.montagne + 1
            elseif froid then if c.sauvage >= 50 then b.froid = b.froid + 1 end
            elseif chaud then if c.sauvage >= 50 then b.chaud = b.chaud + 1 end
            elseif c.sauvage >= 33 and c.sauvage < 66 then b.moyen = b.moyen + 1
            elseif c.sauvage < 33 then
                local foret, prairie = k:find('FOREST'), k:find('GRASSLAND') or k:find('SAVANNA')
                if c.riviere then b.riviere = b.riviere + 1 end
                if foret and c.riviere then b.foret = b.foret + 1 elseif prairie and c.riviere then b.prairie = b.prairie + 1 end
                if (foret or prairie) and c.riviere then
                    b.facile = b.facile + 1; t.facile = t.facile + 1
                    local cote = 2 * y < h and 'nord' or 'sud'; b[cote] = b[cote] + 1
                end
            end
        end
    end end
    -- Un vrai continent : départs faciles et montagnes reliés par la terre, pour les routes.
    for _, t in pairs(continents) do if t.montagne > 0 and t.facile > 0 then b.continent = math.max(b.continent, t.cases) end end
    return b
end

local BASE = { facile = 250, nord = 60, sud = 60, foret = 60, prairie = 60, riviere = 300, moyen = 400, chaud = 400, froid = 80,
    montagne = 250, continent = 2000 }   -- pour un monde moyen (129 x 129)
function seuils(w, h)
    local r = {}
    for k, v in pairs(BASE) do r[k] = math.max(5, math.floor(v * w * h / (129 * 129))) end
    return r
end
function assez_grand(w, h) return math.min(w, h) >= 65 end

function manques(b, w, h)
    local r = {}
    for k, v in pairs(seuils(w, h)) do if (b[k] or 0) < v then r[#r + 1] = k end end
    table.sort(r)
    return r
end
