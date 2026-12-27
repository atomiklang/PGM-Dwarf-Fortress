--@module = true
-- TradFr — couche de dessin unique. Un seul overlay distribue le dessin et les
-- clics aux modules actifs, en une passe. Aucun module ne crée son propre overlay.

local registre = reqscript('tradfr/socle/registre')

-- Un module demande une vue simple ('dwarfmode') ou un écran précis ('dwarfmode/Default').
local function concerne(def, vue, focus)
    if not def.vues then return true end
    for _, v in ipairs(def.vues) do
        if v == vue or (focus and (v == focus or focus:sub(1, #v + 1) == v .. '/')) then return true end
    end
    return false
end

function dessiner_tout(dc, vue, focus)
    for _, def in ipairs(registre.actifs()) do
        if def.dessiner and concerne(def, vue, focus) then registre.appeler(def.id, 'dessiner', dc, vue) end
    end
end

-- Propose l'entrée aux modules ; s'arrête au premier qui la prend (renvoie true).
function clic_tout(touches, vue, focus)
    for _, def in ipairs(registre.actifs()) do
        if def.clic and concerne(def, vue, focus) then
            local ok, pris = registre.appeler(def.id, 'clic', touches, vue)
            if ok and pris == true then return true end
        end
    end
    return false
end

-- Vue courante simplifiée : 'title', 'world' (création, carte du monde), 'preparation' (Préparez-vous) ou 'dwarfmode'.
-- Renvoie aussi l'écran précis (deuxième valeur).
function vue_courante()
    local ok, focus = pcall(function() return dfhack.gui.getCurFocus(true)[1] or '' end)
    focus = ok and focus or ''
    -- Une fenêtre PGM ouverte sur la carte du monde ou la préparation : on reste sur cet écran.
    if focus:find('^dfhack') then
        local ok2, dessous = pcall(function() return dfhack.gui.getFocusStrings(dfhack.gui.getDFViewscreen(true))[1] or '' end)
        if ok2 and dessous:find('^world') then return 'world', dessous end
        if ok2 and dessous:find('^setupdwarfgame') then return 'preparation', dessous end
    end
    if focus:find('^title') then return 'title', focus end
    if focus:find('^setupdwarfgame') then return 'preparation', focus end
    if focus:find('^new_region') or focus:find('^world') or focus:find('^choose_start_site') then return 'world', focus end
    return 'dwarfmode', focus
end

local ok_ov, overlay = pcall(require, 'plugins.overlay')
if ok_ov then
    CoucheTradFr = defclass(CoucheTradFr, overlay.OverlayWidget)
    CoucheTradFr.ATTRS{
        desc = 'TradFr : couche commune de dessin des modules PGM.',
        default_pos = { x = 1, y = 1 },
        default_enabled = true,
        full_interface = true,
        viewscreens = { 'title', 'new_region', 'choose_start_site', 'setupdwarfgame', 'dwarfmode', 'world' },
        frame = { w = 1, h = 1 },
    }
    local tentative = false
    function CoucheTradFr:onRenderFrame(dc, rect)
        -- Le socle démarre au premier affichage (dès l'écran titre), une seule fois.
        if not tentative then
            tentative = true
            local ok, err = pcall(function() reqscript('tradfr/socle').demarrer() end)
            if not ok then dfhack.printerr('[TradFr] démarrage du socle : ' .. tostring(err)) end
        end
        pcall(function() reqscript('tradfr/socle/horloge').surveiller() end)
        local ok, err = pcall(dessiner_tout, dc, vue_courante())
        if not ok then dfhack.printerr('[TradFr] couche : ' .. tostring(err)) end
    end
    function CoucheTradFr:onInput(keys)
        local ok, r = pcall(clic_tout, keys, vue_courante())
        return ok and r or false
    end
    OVERLAY_WIDGETS = { couche = CoucheTradFr }
end
