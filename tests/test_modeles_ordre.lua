-- modeles.txt : le moteur prend le premier modèle qui convient. « {m} battle axe » doit donc venir avant « {m} axe »,
-- sinon « mithril battle axe » donne « hache en mithril battle ».
local T = {}
function T.test_modele_precis_avant_general()
    local rang, liste, n = {}, {}, 0
    for l in io.lines('traduction/donnees/modeles.txt') do
        n = n + 1
        local s = l:match('^{%l}( [^{}]-) => ')
        if s and not rang[s] then rang[s] = n; liste[#liste + 1] = s end
    end
    assert(#liste > 300, 'modèles introuvables')
    for _, s in ipairs(liste) do
        local reste = s:match('^ %S+( .+)$')
        while reste do
            assert(not rang[reste] or rang[reste] > rang[s], 'masqué par « {m}' .. reste .. ' » : {m}' .. s)
            reste = reste:match('^ %S+( .+)$')
        end
    end
end
return T
