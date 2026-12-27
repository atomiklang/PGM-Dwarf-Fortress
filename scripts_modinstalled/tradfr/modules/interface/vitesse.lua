--@module = true
-- TradFr — Vitesse du jeu (repris du prototype pgm-fluidity) : multiplie le plafond de simulation
-- (enabler.fps) par ×0.25, ×0.5, ×1 ou ×2, ralenti en premier. La pause reste celle du jeu.
-- Survoler le coin du bouton lecture fait apparaître une rangée de 4 choix ; un clic règle la vitesse.
-- Si le plafond a été changé ailleurs, on ne l'écrase pas et on le laisse tel quel à l'arrêt.

local registre = reqscript('tradfr/socle/registre')

FACTEURS = { 0.25, 0.5, 1, 2 }
local LIBELLES = { 'x0.25', 'x0.5', 'x1', 'x2' }
local permis = { [0.25] = true, [0.5] = true, [1] = true, [2] = true }

_api = _api or {
    lire = function() return df.global.enabler.fps end,
    ecrire = function(v)
        df.global.enabler.fps = v
        df.global.enabler.fps_per_gfps = v / math.max(1, df.global.enabler.gfps)
    end,
    lire_ratio = function() return df.global.enabler.fps_per_gfps end,
    ecrire_ratio = function(r) df.global.enabler.fps_per_gfps = r end,
}

local etat = nil   -- { base, dernier, facteur }

function facteur() return etat and etat.facteur or 1 end

function regler(f)
    if not etat or not permis[f] then return false end
    if _api.lire() ~= etat.dernier then return false end
    local v = math.max(1, math.floor(etat.base * f + 0.5))
    _api.ecrire(v); etat.dernier = v; etat.facteur = f
    return true
end

-- Zone d'interface : survol des boutons pause et lecture, rangée de choix sous le bandeau du haut.
ZONE_X, ZONE_L, ZONE_Y, RANGEE_Y = -33, 4, 0, 5
LARGEUR, PAS = 6, 7

-- Numéro du bouton sous le décalage dx depuis le début de la rangée ; nil entre deux boutons ou hors rangée.
function bouton_sous(dx)
    if dx < 0 or dx >= #FACTEURS * PAS then return nil end
    if dx % PAS >= LARGEUR then return nil end
    return math.floor(dx / PAS) + 1
end
local ouvert, rangee = false, nil

local function souris_dans(x0, y0, x1, y1)
    local mx, my = dfhack.screen.getMousePos()
    return mx and mx >= x0 and mx <= x1 and my >= y0 and my <= y1
end

registre.enregistrer({
    id = 'vitesse', volet = 'interface',
    nom = { fr = 'Vitesse du jeu (ralenti)', en = 'Game speed (slow motion)' },
    vues = { 'dwarfmode/Default' },
    demarrer = function()
        local b = _api.lire()
        assert(type(b) == 'number' and b >= 1, 'plafond de simulation invalide')
        etat = { base = b, ratio = _api.lire_ratio and _api.lire_ratio(), dernier = b, facteur = 1 }
    end,
    arreter = function()
        if etat and _api.lire() == etat.dernier then
            _api.ecrire(etat.base)
            if etat.ratio and _api.ecrire_ratio then _api.ecrire_ratio(etat.ratio) end   -- valeur d'origine exacte
        end
        etat, ouvert, rangee = nil, false, nil
    end,
    dessiner = function()
        if not etat or not dfhack.screen then return end
        local W = dfhack.screen.getWindowSize()
        local cx = W + ZONE_X
        local x0 = cx + ZONE_L - #FACTEURS * PAS + 1   -- alignée à droite sur le bouton lecture
        rangee = { x0 = x0, y = RANGEE_Y, x1 = x0 + #FACTEURS * PAS - 2 }
        ouvert = souris_dans(cx, ZONE_Y, cx + ZONE_L - 1, ZONE_Y + 2)
            or (ouvert and souris_dans(rangee.x0 - 1, ZONE_Y, rangee.x1 + 1, rangee.y + 1))
        if not ouvert then return end
        for i, lib in ipairs(LIBELLES) do
            local x = x0 + (i - 1) * PAS
            local actif = FACTEURS[i] == etat.facteur
            dfhack.screen.paintString({ fg = actif and COLOR_BLACK or COLOR_WHITE, bg = actif and COLOR_YELLOW or COLOR_BROWN },
                x, rangee.y, (' %-' .. (LARGEUR - 1) .. 's'):format(lib))
        end
    end,
    clic = function(touches)
        if not ouvert or not rangee or not touches._MOUSE_L then return false end
        local mx, my = dfhack.screen.getMousePos()
        if my ~= rangee.y or mx < rangee.x0 or mx > rangee.x1 then return false end
        local i = bouton_sous(mx - rangee.x0)
        if not i then return false end   -- entre deux boutons : le clic reste au jeu
        regler(FACTEURS[i])
        return true   -- clic sur un bouton : le jeu ne le reçoit pas
    end,
})
