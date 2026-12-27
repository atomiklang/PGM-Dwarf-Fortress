--@module = true
-- TradFr — Nouvelles du monde : ce qui se passe hors du fort (convois, guerres, villes, émissaires, commandes).
-- Rangées dans la page « Monde » des alertes et gardées dans la partie. Une nouvelle grave garde aussi son annonce habituelle.

local CLE = 'tradfr/nouvelles'
MAX = 40   -- par thème
THEMES = { 'guerre', 'villes', 'convois', 'diplomatie', 'commerce' }
NOMS = { guerre = { 'Guerre et paix', 'War and peace' }, villes = { 'Vos villes', 'Your towns' }, convois = { 'Convois', 'Convoys' },
    diplomatie = { 'Émissaires', 'Emissaries' }, commerce = { 'Commandes et contrats', 'Orders and contracts' } }

memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}

local L   -- { { theme, texte (UTF-8), couleur, annee, jour, lue } }, la plus ancienne d'abord
function oublier() L = nil end
local function liste_entiere()
    if L then return L end
    local ok, m = pcall(memoire.lire)
    L = {}
    local rangs, brut = {}, ok and type(m) == 'table' and type(m.liste) == 'table' and m.liste or {}
    for i in pairs(brut) do if tonumber(i) then rangs[#rangs + 1] = i end end
    table.sort(rangs, function(a, b) return tonumber(a) < tonumber(b) end)
    for _, i in ipairs(rangs) do
        local n = brut[i]
        if type(n) == 'table' and NOMS[n.theme] and type(n.texte) == 'string' then
            L[#L + 1] = { theme = n.theme, texte = n.texte, couleur = math.floor(tonumber(n.couleur) or 7),
                annee = math.floor(tonumber(n.annee) or 0), jour = math.floor(tonumber(n.jour) or 0), lue = n.lue == true }
        end
    end
    return L
end
local function garder() memoire.garder({ liste = L }) end

function publier(theme, texte, couleur, grave)
    assert(NOMS[theme], 'thème inconnu : ' .. tostring(theme))
    local l = liste_entiere()
    local annee, jour = acces.date()
    l[#l + 1] = { theme = theme, texte = texte, couleur = couleur or 7, annee = annee, jour = jour, lue = false }
    local n = compte(theme)
    for i = 1, #l do if n > MAX and l[i].theme == theme then table.remove(l, i); break end end
    garder()
    if grave or not acces.page() then acces.annonce(texte, couleur or 7) end
end

-- La plus récente d'abord.
function liste(theme)
    local r, l = {}, liste_entiere()
    for i = #l, 1, -1 do if l[i].theme == theme then r[#r + 1] = l[i] end end
    return r
end
function compte(theme)
    local n = 0
    for _, x in ipairs(liste_entiere()) do if not theme or x.theme == theme then n = n + 1 end end
    return n
end
function non_lues()
    local n = 0
    for _, x in ipairs(liste_entiere()) do if not x.lue then n = n + 1 end end
    return n
end
function lire_tout()
    if non_lues() == 0 then return end
    for _, x in ipairs(liste_entiere()) do x.lue = true end
    garder()
end
-- rang : dans liste(theme) ; sans rang, tout le thème ; sans thème, tout.
function effacer(theme, rang)
    local garde, vu, l = {}, compte(theme), liste_entiere()
    for _, x in ipairs(l) do
        if theme and x.theme ~= theme then garde[#garde + 1] = x
        elseif theme then
            if rang and vu ~= rang then garde[#garde + 1] = x end
            vu = vu - 1
        end
    end
    L = garde
    garder()
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {}
function acces.date() return df.global.cur_year, math.floor(df.global.cur_year_tick / 1200) end
function acces.page() return reqscript('tradfr/socle/registre').etat('alertes') == 'actif' end
function acces.annonce(texte, couleur) dfhack.gui.showAnnouncement(dfhack.utf2df(texte), couleur, true) end
