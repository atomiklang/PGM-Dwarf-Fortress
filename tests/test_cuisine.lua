-- « ban-cooking » de DFHack plante quand une récolte n'a pas de matière : on lui rend une matière vide, à lui seul.
local T = {}
function T.test_matiere_vide_pour_ban_cooking_seulement()
    local O = reqscript('tradfr/modules/interface/outils')
    local avant = dfhack.matinfo
    dfhack.matinfo = { decode = function(a) return a == 1 and { material = 'vraie' } or nil end }
    O.reparer_cuisine(); O.reparer_cuisine()
    local code = 'return function(x) local m = dfhack.matinfo.decode(x) return m end'
    local lui, autre = assert(loadstring(code, '@/jeu/hack/scripts/ban-cooking.lua'))(), assert(loadstring(code, '@/jeu/hack/scripts/autre.lua'))()
    local vide, vraie, rien = lui(2), lui(1), autre(2)
    dfhack.matinfo = avant
    assert(vide and vide.material and not vide.material.flags.EDIBLE_COOKED and vraie.material == 'vraie' and rien == nil)
end
return T
