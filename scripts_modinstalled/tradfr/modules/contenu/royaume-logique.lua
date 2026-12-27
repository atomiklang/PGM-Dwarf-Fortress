--@module = true
-- TradFr — Royaume : le calcul des relations avec les autres peuples, de -100 à +100. Aucun accès au jeu ici.
-- monde.civs[id] = { etat = 'paix'|'guerre'|'alliee', ennemis = {[id]=true}, allies = {[id]=true}, guerres_passees, commerce }
-- notes[id] = nombre. L'aperçu montré au joueur et l'effet réel viennent tous deux de effets().

SEUIL = -60            -- en dessous, un voisin en paix peut menacer
local DELAI_GUERRE = 4 -- saisons entre deux guerres déclarées par des voisins fâchés
local CHANCE = 0.5     -- par saison, qu'un voisin fâché passe à la menace

-- Effet d'un acte : sur la cible, sur ses alliés, sur ses ennemis.
local ACTES = {
    alliance = { cible = 30, allie = 10, ennemi = -25 },
    guerre = { cible = -200, allie = -40, ennemi = 15 },
    contact = { cible = 10 },
    commerce = { cible = 5 },
    paix = { plancher = -30 },
}

local function borner(n) return math.max(-100, math.min(100, n)) end

function depart(civ)
    if civ.etat == 'guerre' then return -100 end
    if civ.etat == 'alliee' then return 60 end
    return (civ.commerce and 10 or 0) - math.min(30, 10 * (civ.guerres_passees or 0))
end

function effets(monde, notes, acte, cible)
    local a, c, liste = ACTES[acte], monde.civs[cible], {}
    if not a or not c then return liste end
    local function ajouter(id, raison, apres)
        local avant = notes[id] or 0
        apres = borner(apres or avant + a[raison])
        if apres == avant and raison ~= 'cible' then return end
        local etat = monde.civs[id].etat
        if id == cible and acte == 'guerre' then etat = 'guerre' end
        liste[#liste + 1] = { id = id, raison = raison, avant = avant, apres = apres,
            risque = etat == 'paix' and apres < SEUIL and apres < avant }
    end
    ajouter(cible, 'cible', a.plancher and math.max(notes[cible] or 0, a.plancher))
    local autres = {}
    for id, civ in pairs(monde.civs) do
        if id ~= cible then
            if a.ennemi and (c.ennemis[id] or civ.ennemis[cible]) then autres[#autres + 1] = { id, 'ennemi' }
            elseif a.allie and (c.allies[id] or civ.allies[cible]) then autres[#autres + 1] = { id, 'allie' } end
        end
    end
    table.sort(autres, function(x, y) return x[1] < y[1] end)
    for _, x in ipairs(autres) do ajouter(x[1], x[2]) end
    return liste
end

function appliquer(notes, liste) for _, e in ipairs(liste) do notes[e.id] = e.apres end end

-- Une caravane repartie : +2, dans la limite de 10 par an et par peuple.
function caravane(notes, compte, id, an)
    if compte.an ~= an then compte.an, compte.gain = an, {} end
    local gain = math.min(2, 10 - (compte.gain[id] or 0))
    if gain <= 0 then return end
    compte.gain[id] = (compte.gain[id] or 0) + gain
    notes[id] = borner((notes[id] or 0) + gain)
end

function annee(monde, notes)
    for id, n in pairs(notes) do
        local civ = monde.civs[id]
        if civ and civ.etat ~= 'guerre' then notes[id] = n > 0 and math.max(0, n - 5) or math.min(0, n + 5) end
    end
end

-- Une saison passe. suivi (gardé avec le monde) = { vue, menace = { id, depuis }, derniere }. Rend ce qui arrive.
function saison(monde, notes, suivi, s, hasard)
    if suivi.vue == s then return {} end
    suivi.vue = s
    local function fache(id) local c = monde.civs[id]; return c and c.etat == 'paix' and (notes[id] or 0) < SEUIL end
    local m = suivi.menace
    if m then
        suivi.menace = nil
        local c = monde.civs[m.id]
        if not c or c.etat ~= 'paix' then return {} end
        if not fache(m.id) then return { { quoi = 'apaise', id = m.id } } end
        if s == m.depuis + 1 then
            suivi.derniere = s
            return { { quoi = 'guerre', id = m.id } }
        end
        suivi.menace = { id = m.id, depuis = s }
        return { { quoi = 'menace', id = m.id } }
    end
    if suivi.derniere and s - suivi.derniere < DELAI_GUERRE then return {} end
    local pire
    for id in pairs(monde.civs) do
        if fache(id) and (not pire or notes[id] < notes[pire] or (notes[id] == notes[pire] and id < pire)) then pire = id end
    end
    if not pire or hasard() >= CHANCE then return {} end
    suivi.menace = { id = pire, depuis = s }
    return { { quoi = 'menace', id = pire } }
end
