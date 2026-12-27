-- Les trois onglets de l'écran de préparation du jeu, réécrits en français sur ses deux lignes.
local T = {}
local BASE = 256
local function essai(premier)
    local P = reqscript('tradfr/modules/interface/embarquement-onglets')
    local RG = reqscript('tradfr/socle/reglages')
    local vieux, W, H = df, 70, 6
    local function zeros() return setmetatable({}, { __index = function() return 0 end }) end
    local g = { dimx = W, dimy = H, screen = zeros(), screentexpos_flag = zeros(), screentexpos_anchored = zeros(), screentexpos_anchored_x = zeros(), screentexpos_anchored_y = zeros() }
    local texte = '         ' .. premier .. (' '):rep(27 - 9 - #premier) .. 'Items           Animals      '
    for x = 0, #texte - 1 do for r = 0, 1 do local i, c = x * H + 2 + r, texte:byte(x + 1)
        if c ~= 32 then g.screentexpos_anchored[i], g.screentexpos_flag[i], g.screentexpos_anchored_y[i], g.screen[i * 8 + 1] = BASE + c, r == 0 and 32 or 4132, 7, x < 40 and 200 or 70 end
    end end
    df = setmetatable({ global = { gps = g } }, { __index = vieux })
    local langue = RG.langue
    RG.langue = function() return 'fr' end
    local ok, e = pcall(P.nommer)
    RG.langue, df = langue, vieux
    assert(ok, e)
    local r = {}
    for _, y in ipairs{ 2, 3 } do local t = {}; for x = 0, 60 do local n = g.screentexpos_anchored[x * H + y]; t[#t + 1] = n > 0 and string.char(n - BASE) or ' ' end; r[y] = table.concat(t) end
    return r, g, H
end
function T.test_onglets_en_francais()
    local r, g, H = essai('Dwarves')
    assert(r[2] == r[3] and r[2]:find('Nains', 1, true) and r[2]:find('Objets', 1, true) and r[2]:find('Animaux', 1, true), r[2])
    assert(not r[2]:find('Items', 1, true) and not r[2]:find('Dwarves', 1, true))
    local x = r[2]:find('Animaux', 1, true) - 1
    assert(g.screen[((x + 6) * H + 2) * 8 + 1] == 70 and g.screentexpos_flag[(x + 6) * H + 3] == 4132 and g.screentexpos_anchored_y[(x + 6) * H + 2] == 7, 'couleur et décalage gardés')
end
function T.test_autre_peuple()
    local m = reqscript('tradfr/traduction/moteur')
    local vrai = m.traduire
    m.traduire = function(s) return ({ ['moon elves'] = 'elfes lunaires', ['mountain orcs'] = 'orques des montagnes' })[s] or s end
    local a, b, c = essai('Moon elves'), essai('Mountain orcs'), essai('Zzyx')
    m.traduire = vrai
    assert(a[2]:find('Elfes lunaires', 1, true) and b[2]:find('Orques  ', 1, true) and c[2]:find('Zzyx', 1, true), a[2] .. '|' .. b[2] .. '|' .. c[2])
end
return T
