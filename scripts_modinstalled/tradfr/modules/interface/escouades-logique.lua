--@module = true
-- PGM — escouades : calculs purs (cadre, touches, cases d'arrivée, geste de souris), testés sans le jeu.

function cadre(a, b)
    return { x1 = math.min(a.x, b.x), x2 = math.max(a.x, b.x), y1 = math.min(a.y, b.y), y2 = math.max(a.y, b.y), z = b.z }
end

function dans_cadre(c, p)
    return p.z == c.z and p.x >= c.x1 and p.x <= c.x2 and p.y >= c.y1 and p.y <= c.y2
end

-- Rangée des chiffres d'un clavier AZERTY sans majuscule : & é " ' ( - è _ ç (codes cp437 du jeu).
local AZERTY = { [38] = 1, [130] = 2, [34] = 3, [39] = 4, [40] = 5, [45] = 6, [138] = 7, [95] = 8, [135] = 9 }
function numero_touche(code)
    if not code then return nil end
    if code >= 49 and code <= 57 then return code - 48 end
    return AZERTY[code]
end

-- n cases distinctes autour de pos, de la plus proche à la plus lointaine. S'il en manque, on réutilise
-- celles trouvées : tout le monde reçoit une destination. Aucune case libre : liste vide.
local RAYON_MAX = 6
function cases_autour(pos, n, libre)
    local r = {}
    for ray = 0, RAYON_MAX do
        for dy = -ray, ray do
            for dx = -ray, ray do
                if math.max(math.abs(dx), math.abs(dy)) == ray and #r < n then
                    local c = { x = pos.x + dx, y = pos.y + dy, z = pos.z }
                    if libre(c) then r[#r + 1] = c end
                end
            end
        end
        if #r >= n then break end
    end
    local trouvees = #r
    for i = trouvees + 1, trouvees > 0 and n or 0 do r[i] = r[(i - 1) % trouvees + 1] end
    return r
end

-- Bouton gauche : 'clic' s'il n'a presque pas bougé, 'cadre' au-delà du seuil (en pixels).
SEUIL = 10
function Geste()
    local d, etire = nil, false
    local g = {}
    function g.appui(px, py, pos) d = { px = px, py = py, a = pos, b = pos }; etire = false end
    function g.bouge(px, py, pos)
        if not d then return end
        if math.abs(px - d.px) >= SEUIL or math.abs(py - d.py) >= SEUIL then etire = true end
        if pos then d.b = pos end
    end
    function g.actif() return d ~= nil end
    function g.en_cadre() return d ~= nil and etire end
    function g.coins() if d then return d.a, d.b end end
    function g.annuler() d, etire = nil, false end
    function g.relache()
        if not d then return nil end
        local quoi, a, b = etire and 'cadre' or 'clic', d.a, d.b
        d, etire = nil, false
        return quoi, a, b
    end
    return g
end

-- Lettre de chaque action : la première qui ne sert pas déjà à déplacer la caméra du joueur.
local CHOIX = { attaquer = { 'a', 'g' }, suivant = { 'e', 'n' }, tenir = { 't', 'h' }, repli = { 'r', 'b' }, fin = { 'f', 'x' },
    patrouille = { 'p', 'o' } }
function lettres(prises)
    local r = {}
    for action, l in pairs(CHOIX) do r[action] = prises[l[1]] and l[2] or l[1] end
    return r
end

function distance(a, b)
    return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) + 2 * math.abs(a.z - b.z)
end

-- L'ennemi le plus proche pas encore montré ; quand tous l'ont été, on recommence au plus proche.
function suivant(ennemis, depuis, vus)
    local function chercher()
        local meilleur
        for _, e in ipairs(ennemis) do
            if not vus[e.id] and (not meilleur or distance(e.pos, depuis) < distance(meilleur.pos, depuis)) then meilleur = e end
        end
        return meilleur
    end
    local e = chercher()
    if not e then
        for id in pairs(vus) do vus[id] = nil end
        e = chercher()
    end
    if e then vus[e.id] = true end
    return e
end
