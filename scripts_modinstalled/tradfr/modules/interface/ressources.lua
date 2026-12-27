--@module = true
-- TradFr — Bandeau des ressources PGM (style Earthen UI) par-dessus celui du jeu.
-- Le jeu dessine son bandeau (Nourriture, Boisson, Graines…) ; on relit ses chiffres à l'écran,
-- puis on redessine la zone, mieux espacée. Les nombres restent ceux du jeu.
-- Portraits de population : image graphics/images/pgm_stress_centres.png du mod (sinon, pas de portraits).

local registre = reqscript('tradfr/socle/registre')

-- Libellés reconnus dans la ligne du haut (anglais, ou déjà traduits par tradfr)
local PREMIERS = { Food = true, Repas = true, Nourriture = true }
local DERNIERS = { Other = true, Autres = true }
-- Ordre du jeu : nourriture, boisson, graines, viande, poisson, plantes, autres
local NOMS_FR = { 'Nourriture', 'Boisson', 'Graines', 'Viande', 'Poisson', 'Plantes', 'Autres' }
local NOMS_EN = { 'Food', 'Drink', 'Seeds', 'Meat', 'Fish', 'Plants', 'Other' }
local COULEURS = { COLOR_YELLOW, COLOR_LIGHTCYAN, COLOR_BROWN, COLOR_LIGHTRED, COLOR_LIGHTBLUE, COLOR_LIGHTGREEN, COLOR_GREY }

local FOND = dfhack.pen.parse{ ch = 32, fg = COLOR_BLACK, bg = COLOR_BLACK }

-- Lire l'écran case par case coûte cher (une table par case) : relu au plus toutes les
-- LECTURE_MS, sinon on repeint d'après la dernière lecture. Mesuré au banc le 21/12 :
-- relire à chaque image coûtait ~16 ms par image et des à-coups toutes les ~3 s.
local LECTURE_MS = 500
local cache_lignes, cache_W, cache_t = {}, nil, nil

local function lire_ligne(y, W)
    local t = {}
    for x = 0, W - 1 do
        local p = dfhack.screen.readTile(x, y)
        local c = p and p.ch or 32
        t[#t + 1] = string.char((c >= 32 and c < 256) and c or 32)
    end
    return table.concat(t)
end

local function ligne(y, W)
    local maintenant = dfhack.getTickCount()
    if cache_W ~= W or not cache_t or maintenant - cache_t >= LECTURE_MS then
        cache_lignes, cache_W, cache_t = {}, W, maintenant
    end
    local l = cache_lignes[y]
    if not l then l = lire_ligne(y, W); cache_lignes[y] = l end
    return l
end

local portraits, portraits_cherches
local function charger_portraits()
    if portraits or portraits_cherches then return portraits end
    portraits_cherches = true   -- une seule recherche par partie : image absente = pas de portraits
    local chemin = require('script-manager').getModSourcePath('tradfr')
    if not chemin then return end
    local image = chemin .. '/graphics/images/pgm_stress_centres.png'
    if not dfhack.filesystem.isfile(image) then return end
    local tuiles = dfhack.textures.loadTileset(image, 8, 12, true)
    if tuiles and #tuiles == 112 then portraits = tuiles end
    return portraits
end

function aligner_population(W)
    local haut = ligne(0, W)
    local pop = haut:find('%f[%a]Pop%f[%A]')
    if not pop then return end
    local x0 = pop + 3
    if x0 + 20 >= W then return end
    local bas = ligne(2, W):sub(x0 + 1, x0 + 21)
    if bas:find('[^%d ]') then return end
    local nombres = {}
    for valeur in bas:gmatch('%d+') do
        if #valeur > 3 then return end
        nombres[#nombres + 1] = valeur
    end
    if #nombres ~= 7 then return end
    local tuiles = charger_portraits()
    if not tuiles then return end
    -- v27 : bloc centré entre le nom de l'avant-poste et le bouton Stock
    local l1, l2 = ligne(1, W), ligne(2, W)
    local fin_nom = 0
    for _, l in ipairs({ haut, l1, l2 }) do
        local avant = l:sub(1, pop - 2)
        local d = avant:find('%S%s*$')
        if d then fin_nom = math.max(fin_nom, d) end
    end
    local stock
    for _, l in ipairs({ haut, l1, l2 }) do
        local s = l:find('Stock', x0 + 21, true)
        if s and (not stock or s < stock) then stock = s end
    end
    local decal = 0
    if fin_nom > 0 and stock then
        local libre_g, libre_d = fin_nom + 1, stock - 4      -- marge pour le cadre du bouton
        local cible = libre_g + math.floor((libre_d - libre_g - 24) / 2)
        decal = cible - (pop - 1)
        if decal ~= 0 then
            local total = l2:sub(pop - 2, x0 - 1):match('%d+')   -- population totale, sous é Pop é
            local tx = total and (pop - 2 + l2:sub(pop - 2, x0 - 1):find('%d') - 1)
            for y = 0, 2 do dfhack.screen.fillRect(FOND, pop - 1, y, x0 + 20, y) end
            if total then dfhack.screen.paintString({ fg = COLOR_WHITE, bg = COLOR_BLACK }, pop - 1 + decal + math.max(0, math.floor((3 - #total) / 2)), 2, total) end
        end
    end
    pop, x0 = pop + decal, x0 + decal
    local function peindre(x, y, colonne, ligne_atlas)
        local tile = dfhack.textures.getTexposByHandle(tuiles[(ligne_atlas or y) * 56 + colonne + 1])
        dfhack.screen.paintTile({tile=tile, ch=32}, x, y)
    end
    for y = 0, 1 do
        for dx = 0, 2 do peindre(pop - 1 + dx, y, 42 + dx) end
    end
    for i, nombre in ipairs(nombres) do
        local x = x0 + (i - 1) * 3
        -- A two-digit count is centred on a cell boundary rather than a cell.
        local debut = #nombre == 1 and 1 or 0
        local variante = #nombre == 2 and 21 or 0
        for y = 0, 1 do
            for dx = 0, 2 do
                peindre(x + dx, y, variante + (i - 1) * 3 + dx)
            end
        end
        for dx = 0, 2 do
            local chiffre = nombre:byte(dx - debut + 1)
            local colonne = dx >= debut and dx < debut + #nombre and 45 + chiffre - 48 or 55
            peindre(x + dx, 2, colonne, 0)
        end
    end
end

-- Repère la zone du bandeau natif : du premier libellé (Food) à la fin du dernier (Other).
MEMO = MEMO or {}
function zone(W)
    local haut = ligne(0, W)
    local debut, fin
    for s, mot, e in haut:gmatch('()(%a+)()') do
        if not debut and PREMIERS[mot] then debut = s - 1 end
        if debut and DERNIERS[mot] then fin = e - 2; break end
    end
    if not debut or not fin then return nil end
    -- les nombres sont sur la 3e ligne, alignés sous les libellés
    local bas = ligne(2, W):sub(debut + 1, fin + 1)
    local nombres = {}
    for n in bas:gmatch('%S+') do nombres[#nombres + 1] = n end   -- ~100, 0, ou Aucun/None (rien en stock)
    if #nombres ~= 7 then return nil end
    -- début de la date (prochain texte à droite sur la 1re ligne) : on s'arrête 2 colonnes avant
    local limite = W
    local apres = haut:find('%S', fin + 2)
    if apres then limite = apres - 1 end
    -- bord gauche : juste après le bouton « Stock(s) » s'il est trouvé sur les 3 lignes
    local gauche = 0
    for y = 0, 2 do
        local l = (y == 0) and haut or ligne(y, W)
        for e in l:sub(1, debut):gmatch('Stocks?()') do gauche = math.max(gauche, e - 1) end
    end
    if gauche == 0 then gauche = debut - 1 end      -- bouton introuvable : on part du bandeau du jeu
    MEMO[W] = { gauche = gauche, limite = limite }
    return debut, fin, nombres, limite, gauche
end

local reglages = reqscript('tradfr/socle/reglages')
local function anglais() return reglages.langue() ~= 'fr' end


-- v27 : écran illisible (petite fenétre) : chiffres du jeu (plotinfo.tasks.food), place fixe
local function arrondi(v)
    if v <= 0 then return nil end
    return '~' .. tostring(math.max(10, math.floor((v + 5) / 10) * 10))
end
function zone_donnees(W)
    local m = MEMO[W]
    if not m and W > 175 then return nil end
    local f = df.global.plotinfo.tasks.food
    local aucun = W > 175 and (anglais() and 'None' or 'Aucun') or '-'
    local nombres = {}
    for i, k in ipairs({ 'total', 'drink', 'seeds', 'meat', 'fish', 'plant', 'other' }) do
        nombres[i] = arrondi(f[k]) or aucun
    end
    local gauche = m and m.gauche or math.floor(W * 0.45)
    local limite = m and m.limite or math.floor(W * 0.635)
    return gauche + 3, limite - 2, nombres, limite, gauche
end

registre.enregistrer({
    id = 'ressources', volet = 'interface',
    nom = { fr = 'Bandeau des ressources', en = 'Resource bar' },
    vues = { 'dwarfmode' },
    remplace = { 'pgm-ressources.bandeau' },
    demarrer = function() end,
    arreter = function() cache_t = nil; portraits_cherches = nil end,
    dessiner = function()
        if not dfhack.isMapLoaded() or not dfhack.world.isFortressMode() then return end
        local W = dfhack.screen.getWindowSize()
        pcall(aligner_population, W)   -- décor facultatif : une erreur ici ne coupe pas le bandeau
        local debut, fin, nombres, limite, gauche = zone(W)
        if not debut then debut, fin, nombres, limite, gauche = zone_donnees(W) end
        if not debut then return end
        -- v26 : on efface le bandeau du jeu, puis on centre le nôtre entre le bouton Stocks et la date
        for y = 0, 2 do dfhack.screen.fillRect(FOND, debut, y, math.max(fin, debut), y) end
        local espace = limite - 2 - (gauche + 3)
        local col = math.max(4, math.min(14, math.floor(espace / 7)))
        local largeur = col * 7
        debut = (gauche + 3) + math.max(0, math.floor((espace - largeur) / 2))
        for y = 0, 2 do dfhack.screen.fillRect(FOND, debut, y, debut + largeur - 1, y) end
        local noms = anglais() and NOMS_EN or NOMS_FR
        for i = 1, 7 do
            local x0 = debut + (i - 1) * col
            local nom = noms[i]
            if col < 8 then nom = nom:sub(1, col - 1)
            elseif #nom > col - 1 then nom = nom:sub(1, col - 2) .. '.' end
            local n = nombres[i]
            -- centré dans la case, la barre de séparation occupant la dernière colonne
            local cx = x0 + math.floor((col - 1 - #nom) / 2)
            local nx = x0 + math.floor((col - 1 - #n) / 2)
            dfhack.screen.paintString({ fg = COULEURS[i], bg = COLOR_BLACK }, cx, 0, nom)
            local vide = n == '0' or n == '-' or not n:find('%d')
            local pen_n = { fg = vide and COLOR_LIGHTRED or COLOR_WHITE, bg = COLOR_BLACK }
            dfhack.screen.paintString(pen_n, nx, 2, n)
        end
        -- fines séparations brunes entre colonnes
        for i = 1, 6 do
            local x = debut + i * col - 1
            for y = 0, 2 do dfhack.screen.paintString({ fg = COLOR_BROWN, bg = COLOR_BLACK }, x, y, '\179') end
        end
    end,
})
