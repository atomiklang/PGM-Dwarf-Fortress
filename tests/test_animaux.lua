-- Animaux domestiques : le mod de ryno et mcnuggy est accepté avec Fantastic Fantasy Fortress, sans toucher à ses fichiers.
local T = {}
local A, F, V = 'accurate_domestic_animal_graphics', 'FANTASTIC_FANTASY_FORTRESS', 'vanilla_creatures_graphics'
local function entete(id, ...)
    local d = {}
    for i, x in ipairs({ ... }) do d[i] = { value = x } end
    return { id = id, dependencies = d }
end
local function prepare(actifs, dispo)
    local M = reqscript('tradfr/modules/contenu/animaux')
    local vs = { object_load_order_mod_header = actifs, base_available_mod_header = dispo or {}, available_mod_header = {} }
    M.ecran = function() return vs end
    return M, vs
end
function T.test_avec_fff_passe_avant_lui()
    local a, dispo = entete(A, V), entete(A, V)
    local M = prepare({ a, entete(F) }, { dispo })
    M.tick()
    assert(a.dependencies[1].value == F and dispo.dependencies[1].value == F)
end
function T.test_sans_fff_rien_ne_change()
    local a = entete(A, V)
    local M = prepare({ entete(V), a })
    M.tick()
    assert(a.dependencies[1].value == V)
end
function T.test_fff_retire_exigence_remise()
    local a = entete(A, V)
    local M, vs = prepare({ a, entete(F) })
    M.tick()
    vs.object_load_order_mod_header = { a }
    M.tick()
    assert(a.dependencies[1].value == V)
end
function T.test_les_autres_mods_et_exigences_restent()
    local a, autre = entete(A, 'autre_chose', V), entete('un_autre_mod', V)
    local M = prepare({ a, autre, entete(F) })
    M.tick()
    assert(a.dependencies[1].value == 'autre_chose' and a.dependencies[2].value == F and autre.dependencies[1].value == V)
end
function T.test_mod_absent_ou_hors_ecran_rien()
    local M = prepare({ entete(F) })
    M.tick()
    M.ecran = function() end
    M.tick()
end
function T.test_arene_aussi()
    local M = reqscript('tradfr/modules/contenu/animaux')
    local df0, g0 = rawget(_G, 'df'), dfhack.gui
    _G.df = { viewscreen_new_arenast = 'arene', viewscreen_new_regionst = 'monde' }
    dfhack.gui = { getViewscreenByType = function(t) return t == 'arene' and 'ecran arene' or nil end }
    local ok, r = pcall(M.ecran)
    _G.df, dfhack.gui = df0, g0
    assert(ok and r == 'ecran arene', tostring(r))
end
return T
