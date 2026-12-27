--@module = true
-- TradFr — les trois onglets de l'écran de préparation du jeu, qui restent en anglais. Le jeu ne les écrit pas en texte :
-- chaque lettre est une image « ancrée » de sa police (numéro = départ de la police + code de la lettre), à cheval sur deux lignes.
-- On retrouve « Items » et « Animals », on en déduit la police, et on repose les lettres françaises au même endroit.
-- Le premier onglet porte le nom du peuple : « Dwarves », « Moon elves ».
local RG = reqscript('tradfr/socle/reglages')
local NOMS = { Dwarves = 'Nains', Items = 'Objets', Animals = 'Animaux' }
local LARGEUR = 14   -- place du texte dans un onglet

local function nom_onglet(mot)
    if NOMS[mot] then return NOMS[mot] end
    local ok, fr = pcall(function() return reqscript('tradfr/traduction/moteur').traduire(mot:lower()) end)
    if not ok or type(fr) ~= 'string' or fr == mot:lower() then return nil end
    if #fr > LARGEUR then fr = fr:match('^%S+') end   -- « orques des montagnes » : « Orques »
    return #fr <= LARGEUR and fr:sub(1, 1):upper() .. fr:sub(2) or nil
end
local function trouver(g, y, fin, mot)   -- où est ce mot, et où commence sa police
    for x = 0, fin - #mot + 1 do
        local n = g.screentexpos_anchored[x * g.dimy + y]
        if n ~= 0 then
            local base, k = n - mot:byte(1), 2
            while k <= #mot and g.screentexpos_anchored[(x + k - 1) * g.dimy + y] == base + mot:byte(k) do k = k + 1 end
            if base > 0 and k > #mot then return x, base end
        end
    end
end
function nommer()
    if RG.langue() ~= 'fr' then return end
    local g = df.global.gps
    local fin = math.min(60, g.dimx - 1)
    for y = 0, 4 do
        local x_objets, base = trouver(g, y, fin, 'Items')
        if x_objets then
            local ligne = {}
            for x = 0, fin do local c = g.screentexpos_anchored[x * g.dimy + y] - base; ligne[x + 1] = c > 32 and c < 127 and string.char(c) or ' ' end
            ligne = table.concat(ligne)
            local mots, de = {}, 1
            while true do
                local a = ligne:find('%S', de)
                if not a then break end
                local b = (ligne:find('  ', a, true) or #ligne + 1) - 1   -- deux espaces : fin du nom (« Moon elves » en a un)
                mots[#mots + 1] = { a - 1, b - 1, ligne:sub(a, b) }
                de = b + 1
            end
            for _, m in ipairs(mots) do
                local fr = nom_onglet(m[3])
                if fr then
                    local x0 = m[1] + math.floor((m[2] - m[1] + 1 - #fr) / 2)   -- centré au même endroit
                    for r = 0, 1 do   -- la lettre, puis la case du dessous qu'elle déborde
                        local modele = m[1] * g.dimy + y + r
                        local ax, ay, drap, coul = g.screentexpos_anchored_x[modele], g.screentexpos_anchored_y[modele], g.screentexpos_flag[modele], {}
                        for o = 1, 6 do coul[o] = g.screen[modele * 8 + o] end
                        for x = math.max(0, math.min(m[1], x0)), math.min(fin, math.max(m[2], x0 + #fr - 1)) do
                            local i, c = x * g.dimy + y + r, fr:byte(x - x0 + 1)
                            if x < x0 then c = nil end
                            if c == 32 then c = nil end
                            g.screentexpos_anchored[i], g.screentexpos_flag[i] = c and base + c or 0, c and drap or 0
                            g.screentexpos_anchored_x[i], g.screentexpos_anchored_y[i] = ax, ay
                            for o = 1, 6 do g.screen[i * 8 + o] = coul[o] end
                        end
                    end
                end
            end
            return
        end
    end
end
