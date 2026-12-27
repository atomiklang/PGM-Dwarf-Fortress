--@module = true
-- TradFr — module Traduction : le drapeau FR/EN de l'écran titre et la bascule de langue.
-- Le crochet natif (libdfhooks_tradfr.so / dfhooks_pgm.dll) fait la traduction et bascule à chaud :
-- on lui écrit tradfr/langue_demande ("fr" ou "en"), il la lit toutes les 30 images et met
-- TRADFR_EN à jour. On écrit toujours une langue explicite, jamais « bascule » : deux clics
-- rapides ne se perdent pas, l'affichage montre la langue demandée jusqu'à ce qu'elle soit appliquée.

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')

_fs = _fs or {
    ecrire = function(p, s)
        local f = io.open(p, 'wb'); if not f then return false end
        f:write(s); f:close(); return true
    end,
}
local function G(k) return (_getenv or os.getenv)(k) end

_crochet_installe = _crochet_installe or function()
    local d = dfhack.getDFPath()
    for _, nom in ipairs({ '/libdfhooks_tradfr.so', '/dfhooks_pgm.dll' }) do
        local f = io.open(d .. nom, 'rb'); if f then f:close(); return true end
    end
    return false
end

local demandee = nil   -- langue demandée pas encore appliquée par le crochet

-- 'fr' | 'en' selon le crochet ; nil si le crochet n'est pas là ou ne tourne pas.
function langue_reelle()
    if not _crochet_installe() then return nil end
    local en = G('TRADFR_EN')
    if en == '1' then return 'en' elseif en == '0' then return 'fr' end
    return nil
end

function langue_affichee()
    local reelle = langue_reelle()
    if demandee and demandee == reelle then demandee = nil end
    return demandee or reelle
end

-- Demande la langue cible (par défaut : l'autre). Renvoie false si la traduction est indisponible.
function basculer(cible)
    local actuelle = langue_affichee()
    if not actuelle then return false end
    cible = cible or (actuelle == 'fr' and 'en' or 'fr')
    if cible ~= 'fr' and cible ~= 'en' then return false end
    _fs.ecrire(dfhack.getDFPath() .. '/tradfr/langue_demande', cible)
    demandee = cible
    reglages.ecrire('langue', cible)
    return true
end

-- Drapeau 6×3 + étiquette, à gauche du bouton [PGM], sur l'écran titre.
local B, W, R = COLOR_BLUE, COLOR_WHITE, COLOR_RED
local DRAPEAUX = {
    fr = { { B, B, W, W, R, R }, { B, B, W, W, R, R }, { B, B, W, W, R, R } },
    en = { { B, B, R, R, B, B }, { R, R, R, R, R, R }, { B, B, R, R, B, B } },
}
local L, H = 6, 4
local bouton = reqscript('tradfr/socle/bouton')
local function origine() local x, y = bouton.place(df.global.gps.dimx, 'title'); return x - L - 1, y end   -- sous le compteur FPS
local function dedans()
    local x, y = dfhack.screen.getMousePos()
    local ox, oy = origine()
    return x and x >= ox and x < ox + L and y >= oy and y < oy + H
end

local function dessiner()
    local ox, oy = origine()
    local l = langue_affichee()
    if not l then
        local msg = reglages.langue() == 'fr' and 'traduction indisponible' or 'translation unavailable'
        -- aligné à droite, juste avant le bouton [PGM]
        dfhack.screen.paintString({ fg = COLOR_DARKGREY, bg = COLOR_BLACK }, ox + L - #msg, oy, msg)
        return
    end
    for y, ligne in ipairs(DRAPEAUX[l]) do
        for x, c in ipairs(ligne) do
            dfhack.screen.paintTile({ ch = 32, fg = c, bg = c }, ox + x - 1, oy + y - 1)
        end
    end
    dfhack.screen.paintString({ fg = dedans() and COLOR_YELLOW or COLOR_WHITE, bg = COLOR_BLACK }, ox, oy + 3,
        l == 'fr' and '  FR  ' or '  EN  ')
end

registre.enregistrer({
    id = 'traduction', volet = 'traduction', remplace = { 'tradfr-dfhack.drapeau' },
    nom = { fr = 'Drapeau de langue (FR/EN)', en = 'Language flag (FR/EN)' },
    vues = { 'title' },
    demarrer = function() demandee = nil end,
    arreter = function() end,
    dessiner = dessiner,
    clic = function(t)
        if t._MOUSE_L and dedans() then basculer(); return true end
        return false
    end,
})
