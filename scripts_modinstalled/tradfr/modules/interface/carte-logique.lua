--@module = true
-- TradFr — Carte du monde : où écrire les noms, lesquels, et sans se marcher dessus. Aucun accès au jeu ici.

-- Points où écrire le nom de chaque région : au plus large, loin de ses bords. Une région très étendue en a plusieurs.
-- region(x, y) = numéro de la région d'une case. Rend { [numéro] = { taille, points = { { x, y } } } }.
function ancres(largeur, hauteur, region)
    local d, r = {}, {}
    local function i(x, y) return y * largeur + x end
    for y = 0, hauteur - 1 do
        for x = 0, largeur - 1 do
            local n = region(x, y)
            r[i(x, y)] = n
            local v = 1
            if x > 0 and y > 0 and r[i(x - 1, y)] == n and r[i(x, y - 1)] == n and r[i(x - 1, y - 1)] == n then
                v = 1 + math.min(d[i(x - 1, y)], d[i(x, y - 1)], d[i(x - 1, y - 1)])
            end
            d[i(x, y)] = v
        end
    end
    -- d = côté du plus grand carré d'une même région finissant ici : son milieu est un bon endroit
    local par = {}
    for y = 0, hauteur - 1 do
        for x = 0, largeur - 1 do
            local n = r[i(x, y)]
            if n then
                local p = par[n] or { taille = 0, cases = {} }
                par[n] = p
                p.taille = p.taille + 1
                p.cases[p.taille] = { x = x, y = y, v = d[i(x, y)] }
            end
        end
    end
    for _, p in pairs(par) do
        table.sort(p.cases, function(a, b) if a.v ~= b.v then return a.v > b.v end if a.y ~= b.y then return a.y < b.y end return a.x < b.x end)
        p.points = {}
        local max = math.min(40, 1 + math.floor(p.taille / 60))   -- plusieurs places possibles : l'une peut être hors de l'écran ou prise
        for _, c in ipairs(p.cases) do
            if #p.points >= max then break end
            local demi = math.floor((c.v - 1) / 2)
            local x, y, libre = c.x - demi, c.y - demi, true
            for _, q in ipairs(p.points) do if math.abs(q.x - x) < 10 and math.abs(q.y - y) < 5 then libre = false end end
            if libre then p.points[#p.points + 1] = { x = x, y = y } end
        end
        p.cases = nil
    end
    return par
end

-- Choisit et place les noms. candidats = { { texte, x, y (tuile du milieu), poids, ... } } ; pris(x, y) = tuile déjà occupée.
-- Rend au plus max noms, les plus grands d'abord, chacun une seule fois, avec leur colonne de départ x1.
function placer(candidats, colonnes, lignes, pris, max)
    table.sort(candidats, function(a, b)
        if a.poids ~= b.poids then return a.poids > b.poids end
        if a.texte ~= b.texte then return a.texte < b.texte end
        if (a.rang or 0) ~= (b.rang or 0) then return (a.rang or 0) < (b.rang or 0) end
        if a.y ~= b.y then return a.y < b.y end
        return a.x < b.x
    end)
    local r, vus, occupe = {}, {}, {}
    for _, c in ipairs(candidats) do
        if #r >= max then break end
        local n = #c.texte
        local x1 = c.x - math.floor(n / 2)
        local ok = not vus[c.texte] and x1 >= 0 and x1 + n <= colonnes and c.y >= 0 and c.y < lignes
        if ok then
            for x = x1 - 1, x1 + n do
                if occupe[c.y * colonnes + x] or (x >= 0 and x < colonnes and pris(x, c.y)) then ok = false; break end
            end
        end
        if ok then
            vus[c.texte] = true
            c.x1 = x1
            r[#r + 1] = c
            for y = c.y - 1, c.y + 1 do for x = x1 - 1, x1 + n do occupe[y * colonnes + x] = true end end
        end
    end
    return r
end

function tranche(habitants)
    if habitants <= 0 then return nil end
    return habitants < 50 and 1 or habitants < 100 and 2 or habitants < 250 and 3 or 4
end

-- Taille d'une troupe comme la dirait un éclaireur.
function environ(n)
    if n <= 4 then return { fr = 'quelques-uns', en = 'a few' } end
    if n <= 15 then return { fr = 'une dizaine', en = 'about ten' } end
    if n <= 35 then return { fr = 'une vingtaine', en = 'about twenty' } end
    if n <= 75 then return { fr = 'une cinquantaine', en = 'about fifty' } end
    if n <= 150 then return { fr = 'une centaine', en = 'about a hundred' } end
    return { fr = 'des centaines', en = 'hundreds' }
end

-- Points régulièrement espacés le long d'un tracé, jamais deux dans la même case de large x haut points (le jeu n'y garde qu'une image).
function semer(points, large, haut)
    local r, reste, vues = {}, 0, {}
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        local d = math.max(math.abs(b[1] - a[1]) / large, math.abs(b[2] - a[2]) / haut)
        while reste <= d and d > 0 do
            local x, y = a[1] + (b[1] - a[1]) * reste / d, a[2] + (b[2] - a[2]) * reste / d
            local case = math.floor(x / large) .. ',' .. math.floor(y / haut)
            if not vues[case] then vues[case] = true; r[#r + 1] = { x, y } end
            reste = reste + 1
        end
        reste = reste - d
    end
    return r
end
