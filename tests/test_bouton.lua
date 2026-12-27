-- Bouton PGM illustré.
local T = {}
local function M() return reqscript('tradfr/socle/bouton') end
function T.test_reste_dans_l_ecran()
    for _, dimx in ipairs({ 114, 160, 192, 240 }) do for _, vue in ipairs({ 'title', 'dwarfmode' }) do
        local x, y = M().place(dimx, vue); assert(x >= 0 and x + M().LARGEUR <= dimx and y >= 2)
    end end
end
function T.test_en_jeu_sous_la_minicarte()
    local _, y = M().place(192, 'dwarfmode'); assert(y >= 19, 'la mini-carte cache tout ce qui est au-dessus')
end
function T.test_clic_sur_tout_le_bouton_seulement()
    local x, y = M().place(192, 'title')
    assert(M().dans(x, y, 192, 'title') and M().dans(x + 10, y + 2, 192, 'title'))
    assert(not M().dans(x - 1, y, 192, 'title') and not M().dans(x, y + 3, 192, 'title') and not M().dans(nil, nil, 192, 'title'))
end
function T.test_image_aux_bonnes_dimensions()
    local f = assert(io.open('art/pgm-bouton.png', 'rb')); local e = f:read(24); f:close()
    local function n(i) return e:byte(i) * 16777216 + e:byte(i + 1) * 65536 + e:byte(i + 2) * 256 + e:byte(i + 3) end
    assert(n(17) == 2 * 8 * M().LARGEUR and n(21) == 12 * M().HAUTEUR)
end
return T
