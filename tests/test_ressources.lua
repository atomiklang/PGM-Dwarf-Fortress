-- Bandeau des ressources : il ne doit pas relire l'écran à chaque image (à-coups mesurés au banc le 21/12).
local T = {}

local function pad(t, n) return t .. string.rep(' ', n - #t) end

-- Écran simulé : la ligne du haut porte « Stock » et les libellés du jeu, la 3e ligne les nombres.
local function installer_ecran(F, etat)
    COLOR_BLACK, COLOR_WHITE, COLOR_GREY, COLOR_YELLOW, COLOR_LIGHTCYAN, COLOR_BROWN = 0, 15, 7, 14, 11, 6
    COLOR_LIGHTRED, COLOR_LIGHTBLUE, COLOR_LIGHTGREEN = 12, 9, 10
    local libelles, haut, bas = { 'Food', 'Drink', 'Seeds', 'Meat', 'Fish', 'Plants', 'Other' }, pad(' Pop', 20) .. 'Stock', nil
    haut = pad(haut, 40)
    for _, l in ipairs(libelles) do haut = haut .. pad(l, 8) end
    haut = pad(haut, 120) .. 'Year 100'
    etat.lignes = { [0] = haut, [1] = '', [2] = '' }
    etat.nombres = function(liste)
        local b = pad('  7  1  2  0  1  3  0  0', 40)   -- population sous « Pop »
        for _, n in ipairs(liste) do b = b .. pad(n, 8) end
        etat.lignes[2] = b
    end
    etat.nombres({ '~80', '~100', '~200', '~50', '~30', '10', 'None' })
    etat.lectures, etat.peints, etat.horloge = 0, {}, 0
    dfhack.getTickCount = function() return etat.horloge end
    dfhack.isMapLoaded = function() return true end
    dfhack.world = { isFortressMode = function() return true end }
    dfhack.pen = { parse = function(t) return t end }
    dfhack.screen = {
        getWindowSize = function() return 200, 60 end,
        readTile = function(x, y)
            etat.lectures = etat.lectures + 1
            local l = etat.lignes[y] or ''
            return { ch = l:byte(x + 1) or 32 }
        end,
        fillRect = function() end,
        paintTile = function() end,
        paintString = function(_, _, _, s) etat.peints[#etat.peints + 1] = s end,
    }
    etat.chemins = 0
    package.loaded['script-manager'] = { getModSourcePath = function() etat.chemins = etat.chemins + 1; return '/mods/tradfr' end }
    dfhack.filesystem = { isfile = function() return false end }   -- image des portraits absente
    df = df or {}
    df.global = { plotinfo = { tasks = { food = {} } } }
    local R = reqscript('tradfr/socle/registre')
    reqscript('tradfr/modules/interface/ressources')
    R.activer('ressources')
    return R
end

local function image(R, etat, ms)
    etat.horloge = etat.horloge + ms
    assert(R.appeler('ressources', 'dessiner'))
end

function T.test_ressources_relit_l_ecran_au_plus_deux_fois_par_seconde()
    local etat = {}
    local R = installer_ecran(nil, etat)
    image(R, etat, 0)
    local une_lecture = etat.lectures
    assert(une_lecture > 0, 'le bandeau doit lire le bandeau du jeu')
    for _ = 1, 60 do image(R, etat, 16) end   -- ~1 s à 60 images/s
    assert(etat.lectures <= 3 * une_lecture,
        ('relu %d cases en 1 s (une lecture = %d)'):format(etat.lectures, une_lecture))
end

function T.test_ressources_ne_cherche_pas_les_portraits_a_chaque_image()
    local etat = {}
    local R = installer_ecran(nil, etat)
    for _ = 1, 60 do image(R, etat, 16) end
    assert(etat.chemins <= 1, ('image des portraits cherchée %d fois en 1 s'):format(etat.chemins))
end

function T.test_ressources_peint_a_chaque_image()
    local etat = {}
    local R = installer_ecran(nil, etat)
    image(R, etat, 0)
    local par_image = #etat.peints
    assert(par_image >= 7, 'les 7 libellés sont peints')
    for _ = 1, 10 do image(R, etat, 16) end
    assert(#etat.peints >= 11 * 7, 'le bandeau doit être repeint à chaque image')
end

function T.test_ressources_suit_les_nombres_du_jeu()
    local etat = {}
    local R = installer_ecran(nil, etat)
    image(R, etat, 0)
    etat.nombres({ '~90', '~100', '~200', '~50', '~30', '10', 'None' })
    image(R, etat, 600)
    local vu = false
    for _, s in ipairs(etat.peints) do if s == '~90' then vu = true end end
    assert(vu, 'le nouveau nombre doit apparaître après une demi-seconde')
end

function T.test_ressources_coupe_l_ancien_bandeau_en_double()
    local commandes = {}
    dfhack.run_command_silent = function(...) commandes[#commandes + 1] = table.concat({ ... }, ' ') end
    local etat = {}
    installer_ecran(nil, etat)
    local coupe = false
    for _, c in ipairs(commandes) do if c == 'overlay disable pgm-ressources.bandeau' then coupe = true end end
    assert(coupe, 'l\'ancien bandeau pgm-ressources doit être coupé au démarrage')
end

return T
