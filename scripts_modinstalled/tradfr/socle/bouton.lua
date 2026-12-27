--@module = true
-- TradFr — Bouton PGM illustré (art/pgm-bouton.png) : ouvre les options.
-- Écran titre : coin haut droit. En jeu : sous la mini-carte, qui recouvre ce coin.

local registre = reqscript('tradfr/socle/registre')
local textures = reqscript('tradfr/socle/textures')

LARGEUR, HAUTEUR = 11, 3
local SOUS_MINICARTE = 19

function place(dimx, vue)
    if vue == 'dwarfmode' then return dimx - LARGEUR - 3, SOUS_MINICARTE end   -- la barre d'altitude reste libre
    return dimx - LARGEUR - 1, 2
end

function dans(mx, my, dimx, vue)
    if not mx then return false end
    local x, y = place(dimx, vue)
    return mx >= x and mx < x + LARGEUR and my >= y and my < y + HAUTEUR
end

-- En jeu, la case du bouton sert aussi au panneau des escouades et à la carte du monde : le bouton s'efface.
function libre(vue)
    if vue ~= 'dwarfmode' then return true end
    local I = df.global.game.main_interface
    return not (I.squads.open or I.squad_equipment.open or I.view_sheets.open and df.global.gps.dimx < 140)
end

local crayons = {}
local function crayon(poignee)
    local t = dfhack.textures.getTexposByHandle(poignee)
    if not crayons[t] then crayons[t] = dfhack.pen.parse{ tile = t, ch = 32 } end
    return crayons[t]
end

local function survol(vue) local x, y = dfhack.screen.getMousePos(); return dans(x, y, df.global.gps.dimx, vue) end

function dessiner(vue)
    if not libre(vue) then return end
    local x, y = place(df.global.gps.dimx, vue)
    local f, vif = textures.feuille('pgm-bouton', 8, 12), survol(vue)
    if not f then
        dfhack.screen.paintString({ fg = vif and COLOR_WHITE or COLOR_YELLOW, bg = COLOR_BLACK }, x + 3, y + 1, '[PGM]')
        return
    end
    for l = 0, HAUTEUR - 1 do for c = 0, LARGEUR - 1 do
        dfhack.screen.paintTile(crayon(f[l * 2 * LARGEUR + (vif and LARGEUR or 0) + c + 1]), x + c, y + l)
    end end
end

registre.enregistrer({
    id = 'socle.bouton', nom = { fr = 'Bouton PGM', en = 'PGM button' }, volet = 'interface', systeme = true,
    vues = { 'title', 'dwarfmode' },
    demarrer = function() end, arreter = function() end,
    dessiner = function(_, vue) dessiner(vue) end,
    clic = function(touches, vue)
        if touches._MOUSE_L and libre(vue) and survol(vue) then dfhack.run_script('gui/tradfr-options'); return true end
        return false
    end,
})
