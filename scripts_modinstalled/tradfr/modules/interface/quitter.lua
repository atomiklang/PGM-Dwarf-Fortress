--@module = true
-- TradFr — Bouton « Quitter » agrandi dans la boîte « Vraiment quitter sans enregistrer ? ».
-- Le bouton du jeu a la largeur du mot anglais « Quit » ; le mot français dépasse.
-- On dessine un bouton plus large (teintes Earthen UI) ; un clic dessus est renvoyé au vrai bouton.

local registre = reqscript('tradfr/socle/registre')
local gui = require('gui')

local MOTS = { Quitter = true, Quit = true }
local FOND = { fg = COLOR_WHITE, bg = COLOR_BROWN }
zone = nil

local function ligne(y, W)
    local t = {}
    for x = 0, W - 1 do
        local p = dfhack.screen.readTile(x, y)
        local c = p and p.ch or 32
        t[#t + 1] = string.char((c >= 32 and c < 256) and c or 32)
    end
    return table.concat(t)
end

-- Cherche la ligne qui contient à la fois le bouton Quitter et le bouton Annuler/Cancel.
function trouver_bouton()
    local opt = df.global.game.main_interface.options
    if not opt or not opt.open then return nil end
    local W, H = dfhack.screen.getWindowSize()
    for y = 2, H - 3 do
        local l = ligne(y, W)
        if l:find('Annuler', 1, true) or l:find('Cancel', 1, true) then
            for s, mot in l:gmatch('()(%a+)') do
                if MOTS[mot] then return s - 1, y, mot end
            end
        end
    end
end

registre.enregistrer({
    id = 'quitter', volet = 'interface', remplace = { 'pgm-quitter.bouton' },
    nom = { fr = 'Bouton « Quitter » élargi', en = 'Wider "Quit" button' },
    vues = { 'dwarfmode' },
    demarrer = function() zone = nil end,
    arreter = function() zone = nil end,
    dessiner = function()
        zone = nil
        if not dfhack.isMapLoaded() then return end
        local x, y, mot = trouver_bouton()
        if not x then return end
        local x0, x1 = x - 2, x + #mot + 1
        for yy = y - 1, y + 1 do dfhack.screen.fillRect({ ch = 32, fg = COLOR_WHITE, bg = COLOR_BROWN }, x0, yy, x1, yy) end
        dfhack.screen.paintString(FOND, x, y, mot)
        zone = { x0 = x0, x1 = x1, y0 = y - 1, y1 = y + 1, cx = x + 1, cy = y }
    end,
    clic = function(touches)
        local z = zone
        if not z or not touches._MOUSE_L then return false end
        local mx, my = dfhack.screen.getMousePos()
        if not mx or mx < z.x0 or mx > z.x1 or my < z.y0 or my > z.y1 then return false end
        -- clic dans la zone agrandie : renvoyé au centre du vrai bouton du jeu
        local g = df.global.gps
        local px, py, ppx, ppy = g.mouse_x, g.mouse_y, g.precise_mouse_x, g.precise_mouse_y
        g.mouse_x, g.mouse_y = z.cx, z.cy
        g.precise_mouse_x, g.precise_mouse_y = z.cx * g.tile_pixel_x + 1, z.cy * g.tile_pixel_y + 1
        local ok = pcall(gui.simulateInput, dfhack.gui.getDFViewscreen(true), { _MOUSE_L = true, _MOUSE_L_DOWN = true })
        g.mouse_x, g.mouse_y, g.precise_mouse_x, g.precise_mouse_y = px, py, ppx, ppy
        return ok
    end,
})
