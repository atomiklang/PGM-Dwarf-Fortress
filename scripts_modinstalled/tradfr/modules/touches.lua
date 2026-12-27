--@module = true
-- TradFr — Touches : affiche la vraie touche de chaque bouton de la barre du bas et des menus de
-- creusement, finition et construction (lue dans vos raccourcis ; elle suit si vous les changez).
-- Remplace les lettres dessinées par « Ergonomic Hotkeys ». Positions : d'après gui.dflayout (Chris Johnsen).
-- Décalages réglables dans tradfr/touches.txt (commande : tradfr-touches decaler <barre> <n>).

local registre = reqscript('tradfr/socle/registre')

local REGLAGES = dfhack.getDFPath() .. '/tradfr/touches.txt'

-- barre de gauche : 8 boutons de 4 colonnes
local GAUCHE = { 'D_UNITLIST', 'D_JOBLIST', 'D_LOCATIONS', 'D_LABOR', 'D_ORDERS', 'D_NOBLES', 'D_ARTLIST', 'D_JUSTICE' }
-- barre du centre : bord 1, 5 boutons, séparateur, 3 boutons, séparateur, 3 boutons, séparateur, 1 bouton, bord (53 colonnes)
local CENTRE = {
    { 1,  'D_DESIGNATE_DIG' }, { 5, 'D_DESIGNATE_CHOP' }, { 9, 'D_DESIGNATE_GATHER' }, { 13, 'D_DESIGNATE_SMOOTH' }, { 17, 'D_DESIGNATE_ERASE' },
    { 22, 'D_BUILDING' }, { 26, 'D_STOCKPILES' }, { 30, 'D_CIVZONE' },
    { 35, 'D_BURROWS' }, { 39, 'D_HAULING' }, { 43, 'D_DESIGNATE_TRAFFIC' },
    { 48, 'D_DESIGNATE_ITEMS' },
}
local LARG_GAUCHE, LARG_CENTRE, LARG_DROITE, ECART_MIN = 32, 53, 8, 7
-- barre de droite : 2 boutons
local DROITE = { 'D_SQUADS', 'D_WORLD' }

reglages = { gauche = -1, centre = 1, droite = 0, haut = 0, survol = 0 }   -- survol=1 : lettres seulement quand la souris est sur la barre   -- réglés d'après la capture du 15/11
local function decalage_valide(valeur)
    local n = tonumber(valeur)
    return n and n == math.floor(n) and math.floor(n) or nil
end
function lire_reglages()
    local f = io.open(REGLAGES, "r")
    if not f then return end
    for l in f:lines() do
        local k, v = l:match('^(%a+)%s*=%s*(%-?%d+)')
        if k and reglages[k] ~= nil and decalage_valide(v) then reglages[k] = decalage_valide(v) end
    end
    f:close()
end
function ecrire_reglages()
    local f = io.open(REGLAGES, 'w')
    if not f then return end
    f:write('# tradfr-touches : décalage des lettres (colonnes par barre, lignes pour toutes)\n')
    for _, k in ipairs({ 'gauche', 'centre', 'droite', 'haut', 'survol' }) do f:write(('%s=%d\n'):format(k, reglages[k])) end
    f:close()
end

-- « Ctrl+Q » -> « ^q », « Alt+X » -> « !x », Tab -> « Tab »
local cache = {}
local function nom_touche(code)
    local k = df.interface_key[code]
    if not k then return nil end
    local ok, s = pcall(dfhack.screen.getKeyDisplay, k)
    if not ok or not s or s == '' then return nil end
    local t = s
    t = t:gsub('^[Cc]trl[%+%-](.)$', function(c) return '^' .. c:lower() end)
    t = t:gsub('^[Aa]lt[%+%-](.)$', function(c) return '!' .. c:lower() end)
    t = t:gsub('^[Ss]hift[%+%-](.)$', function(c) return c:upper() end)
    if #t > 3 then t = t:sub(1, 3) end
    return t
end

local CREUSER = {
    'DESIGNATE_DIG', 'DESIGNATE_STAIR_UPDOWN', 'DESIGNATE_RAMP',
    'DESIGNATE_CHANNEL', 'DESIGNATE_DIG_REMOVE_STAIRS_RAMPS',
}
local FINITIONS = {
    'DESIGNATE_SMOOTH', 'DESIGNATE_ENGRAVE', 'DESIGNATE_TRACK', 'DESIGNATE_FORTIFY',
}
local PEN = dfhack.pen.parse{ fg = COLOR_WHITE, bg = COLOR_BLACK }
-- Menus de construction : doré sur fond sombre (teintes Earthen UI), hors de l'icône.
local PEN_MENU = dfhack.pen.parse{ fg = COLOR_YELLOW, bg = COLOR_BLACK }

local function afficher_touche(touche, x, y, W, H, pen)
    if touche and x >= 0 and y >= 0 and x + #touche <= W and y < H then
        dfhack.screen.paintString(pen or PEN, x, y, touche)
    end
end

local function touche(code)
    local libelle = cache[code]
    if libelle == nil then
        libelle = nom_touche(code) or false
        cache[code] = libelle
    end
    return libelle
end

-- Return icon-corner coordinates independently of the screen painter, so every
-- menu depth and column can be checked with the native page geometry.
function positions_construction(construction)
    local pages = construction.page
    if #pages == 0 then return {} end
    local page = pages[#pages - 1]
    if df.construction_interface_page_status_type[page.page_status] == 'OFF' then return {} end
    local boutons = page.bb_button
    if #boutons == 0 or page.column_height < 1 or page.column_width < 1 then return {} end
    local hauteur = boutons[0].grid_height
    if hauteur < 1 then return {} end
    local x0 = math.ceil((page.last_main_ex - construction.total_width) / 2) - 1
    local y0 = page.last_main_ey - (construction.max_height - 1) * hauteur - 1
    for i = 0, #pages - 2 do
        local precedente = pages[i]
        local statut = df.construction_interface_page_status_type[precedente.page_status]
        if statut == 'FULL' then
            x0 = x0 + precedente.number_of_columns * precedente.column_width + 1
        elseif statut == 'ICONS_ONLY' then
            x0 = x0 + precedente.number_of_columns * 5 + 1
        elseif statut ~= 'OFF' then
            return {}
        end
    end
    local result = {}
    for index = 0, #boutons - 1 do
        local bouton = boutons[index]
        local code = bouton.hotkey > 0 and df.interface_key[bouton.hotkey]
        local libelle = code and touche(code)
        if libelle then
            -- Centre sous l'icone, independamment de la largeur du libelle.
            local colonne = math.floor(index / page.column_height)
            table.insert(result, {text=libelle,
                x=x0 + colonne * page.column_width + math.max(0, math.floor((5 - #libelle) / 2)),
                y=y0 + (index % page.column_height) * hauteur + math.max(0,hauteur-2)})
        end
    end
    return result
end

function ajuster_largeur_construction(construction, largeur_ecran)
    local pages = construction.page
    if #pages == 0 then return end
    local page = pages[#pages - 1]
    if page.category ~= df.construction_category_type.WORKSHOPS_CLOTHING
            or df.construction_interface_page_status_type[page.page_status] ~= 'FULL'
            or page.column_width <= 0 or page.number_of_columns <= 0 then return end

    local largeur = 16 -- laisse onze cases de texte apres l'icone
    if page.column_width >= largeur then return end
    local total = construction.total_width + (largeur - page.column_width) * page.number_of_columns
    if total > largeur_ecran - 2 then return end
    page.column_width = largeur
    construction.total_width = total
end

local function afficher_construction(W, H)
    for _, slot in ipairs(positions_construction(df.global.game.main_interface.construction)) do
        afficher_touche(slot.text, slot.x, slot.y, W, H, PEN_MENU)
    end
end

local function afficher_sous_menu(W, H, centre)
    for _, focus in ipairs(dfhack.gui.getCurFocus()) do
        if focus == 'dwarfmode/Building' then
            afficher_construction(W, H)
            return
        end
        local mode = focus:match('^dwarfmode/Designate/([^/]+)$')
        local touches
        if mode and mode:match('^DIG_') and mode ~= 'DIG_FROM_MARKER' and mode ~= 'DIG_TO_MARKER' then
            touches = CREUSER
        elseif mode == 'SMOOTH' or mode == 'ENGRAVE' or mode == 'FORTIFY' or mode == 'TRACK' then
            touches = FINITIONS
        end
        if touches then
            for i, code in ipairs(touches) do
                local libelle = touche(code)
                if libelle then afficher_touche(libelle, centre + 1 + i * 4 - #libelle, H - 4 + reglages.haut, W, H) end
            end
            return
        end
    end
end

local function ecrire(x, larg, y, code, W, H, decal)
    local t = touche(code)
    if not t then return end
    local px = math.max(x, math.min(x + larg - #t, x + larg - #t + decal))                 -- collé au coin bas-droit du bouton
    local py = y + reglages.haut
    if px >= 0 and py >= 0 and px + #t <= W and py < H then
        dfhack.screen.paintString(PEN_MENU, px, py, t)     -- v26 : barre du bas aussi en doré
    end
end

-- relit les réglages et les raccourcis (commande « decaler »)
function recharger() lire_reglages(); cache = {} end

registre.enregistrer({
    id = 'touches', volet = 'traduction', remplace = { 'tradfr-touches.touches' },
    nom = { fr = 'Touches affichées sur les boutons', en = 'Hotkeys shown on buttons' },
    vues = { 'dwarfmode' }, intervalle = 600,
    demarrer = recharger,
    arreter = function() cache = {} end,
    tick = function() cache = {} end,   -- relit les raccourcis de temps en temps
    dessiner = function()
        if not dfhack.isMapLoaded() or not dfhack.world.isFortressMode() then return end
        local W, H = dfhack.screen.getWindowSize()
        if dfhack.gui.matchFocusString('dwarfmode/Building') then
            ajuster_largeur_construction(df.global.game.main_interface.construction, W)
        end
        if reglages.survol == 1 then
            local _, my = dfhack.screen.getMousePos()
            if not my or my < H - 3 then return end              -- souris pas sur la barre du bas
        end
        local y = H - 1
        for i, code in ipairs(GAUCHE) do ecrire((i - 1) * 4, 4, y, code, W, H, reglages.gauche) end
        local cx = math.max(LARG_GAUCHE + ECART_MIN, math.floor((W - LARG_CENTRE) / 2))
        afficher_sous_menu(W, H, cx)
        if cx + LARG_CENTRE <= W - LARG_DROITE then
            for _, b in ipairs(CENTRE) do ecrire(cx + b[1], 4, y, b[2], W, H, reglages.centre) end
        end
        local dx = W - LARG_DROITE
        for i, code in ipairs(DROITE) do ecrire(dx + (i - 1) * 4, 4, y, code, W, H, reglages.droite) end
    end,
})
