--@module = true
-- TradFr — Couleur du nom selon le sexe (mâle bleu, femelle rose) pour les animaux et créatures
-- du monde, y compris celles des mods (idée de « Gender Name Colors », ppaawwll). Les peuples
-- (nains, humains, elfes…) gardent la couleur de leur métier. Les raws ne changent qu'en mémoire.
-- Arrêt : couleurs d'origine remises.

local registre = reqscript('tradfr/socle/registre')

local MALE   = { 3, 0, 1 }   -- bleu ciel (cyan clair), plus lumineux que le bleu foncé de l'original
local FEMELLE = { 5, 0, 1 }  -- rose (magenta clair)

originaux = originaux or nil     -- couleurs d'origine, pour pouvoir revenir en arrière

-- Peuples (nains, humains, elfes, gobelins, kobolds…) exclus : leur nom garde la couleur de leur métier.
local function peuple(cr)
    for _, ca in ipairs(cr.caste) do
        if ca.flags.CAN_LEARN or ca.flags.CAN_SPEAK then return true end
    end
    return false
end

local function castes_genre(cr)
    if peuple(cr) then return nil end
    local m, f
    for _, ca in ipairs(cr.caste) do
        if ca.caste_id == 'MALE' then m = ca elseif ca.caste_id == 'FEMALE' then f = ca end
    end
    if m and f then return m, f end
end

local function poser(ca, c) ca.caste_color[0], ca.caste_color[1], ca.caste_color[2] = c[1], c[2], c[3] end
local function lire(ca) return { ca.caste_color[0], ca.caste_color[1], ca.caste_color[2] } end

function appliquer()
    if originaux or not dfhack.isWorldLoaded() then return 0 end
    originaux = {}
    local n = 0
    for _, cr in ipairs(df.global.world.raws.creatures.all) do
        -- peuples : si l'ancien « Gender Name Colors » est dans le monde, on rend leur couleur normale
        if peuple(cr) then
            local base = { cr.color[0], cr.color[1], cr.color[2] }
            for _, ca in ipairs(cr.caste) do
                local c = lire(ca)
                if (ca.caste_id == 'MALE' and c[1] == 1 and c[2] == 0 and c[3] == 0)
                        or (ca.caste_id == 'FEMALE' and c[1] == 5 and c[2] == 0 and c[3] == 1) then
                    originaux[#originaux + 1] = { ca, c }
                    poser(ca, base)
                end
            end
        end
        local m, f = castes_genre(cr)
        if m then
            originaux[#originaux + 1] = { m, lire(m) }
            originaux[#originaux + 1] = { f, lire(f) }
            poser(m, MALE); poser(f, FEMELLE)
            n = n + 1
        end
    end
    return n
end

function retirer()
    if not originaux or not dfhack.isWorldLoaded() then originaux = nil; return end
    for _, o in ipairs(originaux) do poser(o[1], o[2]) end
    originaux = nil
end

registre.enregistrer({
    id = 'couleurs-sexe', volet = 'interface',
    nom = { fr = 'Couleur des noms selon le sexe', en = 'Name colour by sex' },
    demarrer = appliquer,
    arreter = retirer,
    evenement = function(code)
        if code == SC_WORLD_LOADED then appliquer()
        elseif code == SC_WORLD_UNLOADED then originaux = nil end
    end,
})
