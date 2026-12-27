--@module = true
-- TradFr — Villes capturées : ce qu'emporte un convoi et combien de temps il voyage. Aucun accès au jeu ici.
-- Réserves d'une ville : { bars = 120, meat = 100, ... } (reserves-logique.lua).

PART, MAXIMUM = 0.1, 30   -- part de chaque réserve, objets au plus par convoi
CHOIX = { 'equilibre', 'metaux', 'nourriture', 'materiaux', 'rien' }

local FAMILLES = {
    metaux = { 'bars', 'weapons', 'armour', 'ammunition' },
    nourriture = { 'crops', 'meat', 'cheese' },
    materiaux = { 'wood', 'stone', 'leather', 'cloth', 'cut_gems' },
    divers = { 'crafts' },
}
local FAMILLE = {}
for f, l in pairs(FAMILLES) do for _, id in ipairs(l) do FAMILLE[id] = f end end

function famille(cle) return FAMILLE[cle] end

-- Total des réserves par famille.
function resume(reserves)
    local r = { metaux = 0, nourriture = 0, materiaux = 0, divers = 0 }
    for cle, n in pairs(reserves) do local f = famille(cle); if f then r[f] = r[f] + math.floor(n) end end
    return r
end

-- Chargement d'un convoi : { { cle, objets, pile } }, une ligne après l'autre pour varier ce qui arrive.
-- pile(cle) = unités dans un objet ; nil si le fort ne peut pas recevoir cette marchandise.
function convoi(reserves, choix, pile, part)
    local lignes, reste = {}, MAXIMUM
    if choix == 'rien' then return lignes end
    for cle, n in pairs(reserves) do
        local f = famille(cle)
        if f and (choix == 'equilibre' or f == choix) then
            local p = pile(cle)
            local max = p and math.floor(n * (part or PART) / p) or 0
            if max > 0 then lignes[#lignes + 1] = { cle = cle, objets = 0, pile = p, max = max } end
        end
    end
    table.sort(lignes, function(a, b) if a.max ~= b.max then return a.max > b.max end return a.cle < b.cle end)
    local bouge = true
    while reste > 0 and bouge do
        bouge = false
        for _, l in ipairs(lignes) do
            if reste > 0 and l.objets < l.max then l.objets = l.objets + 1; reste = reste - 1; bouge = true end
        end
    end
    local r = {}
    for _, l in ipairs(lignes) do if l.objets > 0 then r[#r + 1] = { cle = l.cle, objets = l.objets, pile = l.pile } end end
    return r
end

-- Ce qu'il reste d'un chargement après une attaque : les pillards prennent d'abord ce qu'il y a en plus grand nombre.
function piller(charge, perte)
    local r = {}
    for i, l in ipairs(charge) do r[i] = { cle = l.cle, objets = l.objets, pile = l.pile } end
    while perte > 0 do
        local gros
        for _, l in ipairs(r) do if l.objets > 0 and (not gros or l.objets > gros.objets) then gros = l end end
        if not gros then break end
        gros.objets, perte = gros.objets - 1, perte - 1
    end
    for i = #r, 1, -1 do if r[i].objets == 0 then table.remove(r, i) end end
    return r
end

-- Loyauté d'une ville prise, de 0 à 100 ----------------------------------------------------------------------------
DEPART, FIDELE, GRONDE = 40, 75, 25   -- à partir de 75 : convois de 15 % ; sous 25 : risque de révolte
local PART_FIDELE, CHANCE_REVOLTE = 0.15, 0.5
function part(loyaute) return loyaute >= FIDELE and PART_FIDELE or PART end

-- Effets d'une saison. v = { demande, garnison, gouverneur (0 à 5), relation = 'guerre'|'paix'|'alliee' }.
-- L'écran montre cette même liste avant qu'elle ne s'applique.
function effets(v)
    local l = {}
    local function ajouter(motif, de) if de ~= 0 then l[#l + 1] = { motif = motif, de = de } end end
    ajouter(v.demande and 'convoi' or 'garde', v.demande and -6 or 5)
    ajouter('garnison', math.min(10, 2 * (v.garnison or 0)))
    ajouter('gouverneur', math.max(0, math.min(5, v.gouverneur or 0)))
    if v.relation == 'guerre' then ajouter('guerre', -5) elseif v.relation then ajouter('paix', 3) end
    return l
end
function apres(loyaute, liste)
    for _, e in ipairs(liste) do loyaute = loyaute + e.de end
    return math.max(0, math.min(100, loyaute))
end
-- Que fait la ville à la fin de la saison ? prevenue = elle grondait déjà la saison d'avant.
function humeur(loyaute, prevenue, hasard)
    if loyaute >= GRONDE then return 'calme' end
    return prevenue and hasard() < CHANCE_REVOLTE and 'revolte' or 'gronde'
end

-- Niveau atteint dans un métier d'après son expérience (500, puis 100 de plus à chaque niveau).
function niveau(points)
    local n, cout = 0, 500
    while points >= cout and n < 20 do points = points - cout; n = n + 1; cout = cout + 100 end
    return n
end
function talent(meilleur) return math.min(5, math.floor(meilleur / 3)) end

-- Jours de voyage : quatre cases de la carte du monde par jour, entre 1 et 14 jours.
function trajet(distance) return math.max(1, math.min(14, math.ceil(distance / 4))) end
