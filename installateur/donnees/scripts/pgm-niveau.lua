--@module = true
-- pgm-niveau : bandeau bref au changement de niveau (sens, écart cumulé, profondeur sous la surface).
local overlay = require('plugins.overlay')
local guidm = require('gui.dwarfmode')
local function T(fr, en)
    local ok, r = pcall(reqscript, 'tradfr/socle/reglages')
    return ok and r.langue() == 'en' and en or fr
end
REGLAGES = REGLAGES or {}
state = state or {}
-- indicateur de niveau : bandeau bref au changement de niveau (sens, écart cumulé, profondeur sous la surface)
local function surface_z(x, y)
    local _, _, Z = dfhack.maps.getTileSize()
    for z = Z - 1, 0, -1 do
        local tt = dfhack.maps.getTileType(x, y, z)
        local s = tt and df.tiletype.attrs[tt].shape
        if s and s ~= df.tiletype_shape.EMPTY and s ~= df.tiletype_shape.RAMP_TOP then return z end
    end
end
local function niveau_bandeau()
    if REGLAGES.niveau == false then return end
    local z, n = df.global.window_z, state.niv or {}
    state.niv = n
    local now = dfhack.getTickCount()
    if n.z == nil then n.z = z; return end
    if z ~= n.z then
        if not n.fin or now > n.fin then n.depart = n.z end   -- écart réel depuis le dernier arrêt, même après un saut
        n.z = z; n.fin = now + 1600
        local vp = guidm.Viewport.get()
        local cx, cy = math.floor((vp.x1 + vp.x2) / 2), math.floor((vp.y1 + vp.y2) / 2)
        local sz = surface_z(cx, cy)
        local ecart = z - n.depart
        local sens = ecart > 0 and 'monte' or (ecart < 0 and 'descend' or '')
        local ou
        if sz == nil or z > sz then ou = (sz and (z - sz) or 0) .. T(' au-dessus du sol', ' above ground')
        elseif z == sz then ou = T('surface', 'ground level')
        else ou = (sz - z) .. T(' sous la surface', ' below ground') end
        n.fleche = ecart >= 0 and 24 or 25
        n.texte = (T('    Niveau', '    Level') .. ' %d  (%s%d)  -  %s  '):format(z, ecart >= 0 and '+' or '', ecart, ou)
        n.sens = sens
    end
    if n.fin and now < n.fin and n.texte then
        local W, H = dfhack.screen.getWindowSize()
        local t = dfhack.utf2df(n.texte)
        local x, y = math.floor((W - #t) / 2), H - 6
        local fg = n.sens == 'descend' and COLOR_LIGHTCYAN or COLOR_YELLOW
        dfhack.screen.paintString({ fg = fg, bg = COLOR_BLACK, bold = true }, x, y, t)
        dfhack.screen.paintTile({ fg = fg, bg = COLOR_BLACK, bold = true, ch = n.fleche }, x + 2, y)
    end
end

NiveauOverlay = defclass(NiveauOverlay, overlay.OverlayWidget)
NiveauOverlay.ATTRS{ desc = 'PGM : bandeau au changement de niveau.', viewscreens = 'dwarfmode', default_enabled = true, fullscreen = true }
function NiveauOverlay:onRenderFrame(dc)
    if state.arret or not dfhack.isMapLoaded() then return end
    local ok, err = pcall(niveau_bandeau)
    if not ok then state.arret = true; dfhack.printerr('pgm-niveau : ' .. tostring(err)) end
end
OVERLAY_WIDGETS = { bandeau = NiveauOverlay }
