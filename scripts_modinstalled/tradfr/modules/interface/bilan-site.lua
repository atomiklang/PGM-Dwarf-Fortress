--@module = true
-- TradFr — Bilan du site : encart sous le panneau de droite de l'écran de choix du site
-- (bois, fer, fondant, argile, sable, eau, aquifère, voisins). Lit le texte que le jeu affiche déjà
-- (dans la langue du joueur) et les rivières de la région.

local registre = reqscript('tradfr/socle/registre')
local vitrine = reqscript('tradfr/socle/vitrine')

local function T(fr, en) return vitrine.texte({ fr = fr, en = en }) end

local OK, NON, ATT = 'ok', 'non', 'att'
local COULEUR = { ok = 'vert', non = 'rouge', att = 'orange' }

-- texte de l'écran à droite (hors de notre propre cadre), en minuscules ASCII
local function lire_panneau(exclu)
    local gp = df.global.gps
    local x0 = math.floor(gp.dimx * 0.62)
    local lignes = {}
    for y = 0, gp.dimy - 1 do
        local t = {}
        for x = x0, gp.dimx - 1 do
            local dedans = exclu and x >= exclu.x1 and x <= exclu.x2 and y >= exclu.y1 and y <= exclu.y2
            local p = not dedans and dfhack.screen.readTile(x, y)
            local c = p and p.ch or 32
            if type(c) ~= 'number' then c = 32 end
            t[#t + 1] = (c >= 32 and c < 127) and string.char(c) or ' '
        end
        lignes[#lignes + 1] = table.concat(t):lower()
    end
    return lignes
end
local function mot(s, m) return s:find('%f[%a]' .. m .. '%f[%A]') ~= nil end

-- rivière dans la case de région du site (précision : une case de région = 16x16 cases d'embarquement)
local function riviere(v)
    local ok, r = pcall(function()
        local p = v.location.region_pos
        local e = dfhack.maps.getRegionBiome(p.x, p.y)
        if e.flags.has_river then return true end
        for _, rv in ipairs(df.global.world.world_data.rivers) do
            for k = 0, #rv.path.x - 1 do
                if rv.path.x[k] == p.x and rv.path.y[k] == p.y then return true end
            end
        end
        return false
    end)
    if ok then return r end
    return nil
end

local function guerre(v)
    local ok, r = pcall(function()
        for _, st in ipairs(v.def_candidate_state) do
            local n = tostring(df.embark_neighbor_state_type[st] or ''):upper()
            if n:find('WAR') then return true end
        end
        return false
    end)
    return ok and r
end

-- renvoie la liste { {etat, texte}, ... } (8 entrées)
function bilan(v, exclu)
    local L = lire_panneau(exclu)
    local tout = table.concat(L, '\n')
    if not (tout:find('arbres') or tout:find('trees')) then return nil end   -- panneau du jeu absent (boîte de confirmation...)
    local r = {}
    -- bois
    local bois = OK
    for _, l in ipairs(L) do
        if l:find('arbres') or l:find('trees') then
            if l:find('aucun') or l:find('none') then bois = NON
            elseif l:find('clairsem') or l:find('sparse') then bois = ATT end
        end
    end
    r[#r + 1] = { bois, T('Bois', 'Wood') }
    r[#r + 1] = { (mot(tout, 'fer') or mot(tout, 'iron')) and OK or NON, T('Fer', 'Iron') }
    r[#r + 1] = { (tout:find('fondant') or tout:find('flux')) and OK or NON, T('Fondant', 'Flux') }
    r[#r + 1] = { (mot(tout, 'argile') or mot(tout, 'clay')) and OK or NON, T('Argile', 'Clay') }
    r[#r + 1] = { (mot(tout, 'sable') or mot(tout, 'sand')) and OK or NON, T('Sable', 'Sand') }
    local eau = riviere(v)
    if eau ~= nil then r[#r + 1] = { eau and OK or ATT, eau and T('Rivière proche', 'River nearby') or T('Pas de rivière', 'No river') } end
    if tout:find('aquif') then
        local lourd = tout:find('lourd') or tout:find('heavy')
        r[#r + 1] = { lourd and NON or ATT, lourd and T('Aquifère lourd', 'Heavy aquifer') or T('Aquifère léger', 'Light aquifer') }
    else
        r[#r + 1] = { OK, T("Pas d'aquifère", 'No aquifer') }
    end
    local danger = tout:find('sinist') or tout:find('hant') or tout:find('terrifi') or tout:find('haunted')
    if danger then r[#r + 1] = { ATT, T('Alentours hostiles', 'Hostile area') }
    elseif guerre(v) then r[#r + 1] = { ATT, T('Voisins en guerre', 'Neighbours at war') }
    else r[#r + 1] = { OK, T('Voisins calmes', 'Calm neighbours') } end
    return r
end

local W, H, DROITE, BAS = 38, 7, 2, 6   -- même place que l'ancien overlay (x = -2, y = -6)
local lignes, compte = {}, 0

local function ecran()
    local v = dfhack.gui.getDFViewscreen(true)
    if df.viewscreen_choose_start_sitest:is_instance(v) and (v.choosing_embark or v.zoomed_in) and v.setting_up_map_timer == 0 then return v end
end

local function cadre()
    local x2, y2 = df.global.gps.dimx - DROITE, df.global.gps.dimy - BAS
    return { x1 = x2 - W + 1, y1 = y2 - H + 1, x2 = x2, y2 = y2 }
end

registre.enregistrer({
    id = 'bilan-site', volet = 'interface', remplace = { 'pgm-bilan-site.bilan' },
    nom = { fr = 'Bilan du site (choix du site)', en = 'Site summary (site choice)' },
    vues = { 'world' },
    demarrer = function() lignes, compte = {}, 0 end,
    arreter = function() lignes = {} end,
    dessiner = function()
        local v = ecran()
        if not v then return end
        local r = cadre()
        compte = compte + 1
        if compte % 10 == 1 or #lignes == 0 then lignes = bilan(v, r) or {} end
        if #lignes == 0 then return end
        local p = vitrine.sur_jeu(r.x1, r.y1, W, H)
        p:cadre(0, 0, W, H, 'comptoir')
        p:txt(2, 1, T('Bilan du site', 'Site summary'), 'or')
        local demi = math.floor((W - 2) / 2)
        for i, e in ipairs(lignes) do
            local x, y = 2 + (i - 1) % 2 * demi, 2 + math.floor((i - 1) / 2)
            p:txt(x, y, '\254', COULEUR[e[1]])
            p:txt(x + 2, y, e[2], 'creme', demi - 2)
        end
    end,
})
