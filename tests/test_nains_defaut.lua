-- Nains par défaut à l'embarquement : la civilisation naine est présélectionnée une fois par écran ; le joueur garde le choix.
local T = {}
local function prepare(races)
    local M = reqscript('tradfr/modules/contenu/nains-par-defaut')
    local vs = { start_civ = {}, selected_civ = 0 }
    for i, r in ipairs(races) do vs.start_civ[i - 1] = { race = r } end
    local ids = { [1] = 'MOON_ELF', [2] = 'DWARF', [3] = 'SUN_ELF' }
    M.nom_race = function(r) return ids[r] end
    M.taille = function(v) local n = 0; while v[n] ~= nil do n = n + 1 end; return n end
    local courant = vs
    M.ecran = function() return courant end
    return M, vs, function(v) courant = v end
end
function T.test_nains_choisis()
    local M, vs = prepare({ 1, 2, 3 })
    M.tick()
    assert(vs.selected_civ == 1, 'civilisation naine : ' .. tostring(vs.selected_civ))
end
function T.test_choix_du_joueur_respecte()
    local M, vs = prepare({ 1, 2, 3 })
    M.tick(); vs.selected_civ = 2; M.tick()
    assert(vs.selected_civ == 2, 'le joueur a choisi les elfes solaires')
end
function T.test_nouvel_ecran_reprend_les_nains()
    local M, vs, changer = prepare({ 1, 2, 3 })
    M.tick(); vs.selected_civ = 2
    changer(nil); M.tick()
    local vs2 = { start_civ = { [0] = { race = 3 }, [1] = { race = 2 } }, selected_civ = 0 }
    changer(vs2); M.tick()
    assert(vs2.selected_civ == 1)
end
function T.test_sans_nains_rien()
    local M, vs = prepare({ 1, 3 })
    M.tick()
    assert(vs.selected_civ == 0)
end
function T.test_hors_ecran_rien()
    local M, _, changer = prepare({ 1, 2 })
    changer(nil)
    M.tick()
end
return T
