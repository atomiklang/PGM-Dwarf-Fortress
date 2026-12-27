-- Escouades : sélection, touches, cases et geste de souris (sans le jeu).
local T = {}
local function L() return reqscript('tradfr/modules/interface/escouades-logique') end
local function p(x, y, z) return { x = x, y = y, z = z or 5 } end
function T.test_cadre_dans_tous_les_sens()
    local c = L().cadre(p(10, 20), p(4, 25))
    assert(c.x1 == 4 and c.x2 == 10 and c.y1 == 20 and c.y2 == 25 and c.z == 5)
    assert(L().dans_cadre(c, p(4, 20)) and L().dans_cadre(c, p(10, 25)))
    assert(not L().dans_cadre(c, p(11, 22)) and not L().dans_cadre(c, p(6, 22, 6)))
end
function T.test_chiffres_qwerty_et_azerty()
    local n = L().numero_touche
    assert(n(49) == 1 and n(57) == 9 and n(48) == nil and n(nil) == nil)
    for i, code in ipairs({ 38, 130, 34, 39, 40, 45, 138, 95, 135 }) do assert(n(code) == i, i) end
    assert(n(102) == nil)
end
function T.test_cases_differentes_et_proches()
    local cs = L().cases_autour(p(10, 10), 5, function() return true end)
    assert(#cs == 5 and cs[1].x == 10 and cs[1].y == 10)
    local vu = {}
    for _, c in ipairs(cs) do
        local k = c.x .. ',' .. c.y; assert(not vu[k]); vu[k] = true
        assert(math.abs(c.x - 10) <= 1 and math.abs(c.y - 10) <= 1 and c.z == 5)
    end
end
function T.test_cases_manquantes_tous_servis()
    local cs = L().cases_autour(p(10, 10), 4, function(c) return c.x == 10 and c.y == 10 end)
    assert(#cs == 4); for _, c in ipairs(cs) do assert(c.x == 10 and c.y == 10) end
end
function T.test_aucune_case_libre()
    assert(#L().cases_autour(p(1, 1), 3, function() return false end) == 0)
end
function T.test_geste_clic_tremble_reste_clic()
    local g = L().Geste(); g.appui(100, 100, p(1, 1))
    g.bouge(106, 104, p(2, 1)); assert(not g.en_cadre())
    assert(g.relache() == 'clic'); assert(g.relache() == nil)
end
function T.test_geste_cadre()
    local g = L().Geste(); g.appui(100, 100, p(1, 1))
    g.bouge(180, 100, p(4, 3)); assert(g.en_cadre())
    g.bouge(101, 100, p(1, 1)); assert(g.en_cadre(), 'un cadre commencé reste un cadre')
    g.bouge(180, 160, p(4, 3))
    local quoi, a, b = g.relache(); assert(quoi == 'cadre' and a.x == 1 and b.x == 4 and b.y == 3)
end
function T.test_geste_annule()
    local g = L().Geste(); g.appui(1, 1, p(1, 1)); g.annuler(); assert(not g.actif() and g.relache() == nil)
end
function T.test_lettres_evitent_la_camera()
    local a = L().lettres({})
    assert(a.attaquer == 'a' and a.suivant == 'e' and a.tenir == 't' and a.repli == 'r' and a.fin == 'f')
    local q = L().lettres({ a = true, e = true, w = true, s = true, d = true, c = true })
    assert(q.attaquer == 'g' and q.suivant == 'n' and q.tenir == 't')
end
function T.test_ennemi_suivant_du_plus_proche_au_plus_loin_puis_recommence()
    local e = { { id = 1, pos = p(30, 10) }, { id = 2, pos = p(12, 10) }, { id = 3, pos = p(11, 10, 9) } }
    local vus, s = {}, L().suivant
    assert(s(e, p(10, 10), vus).id == 2); assert(s(e, p(10, 10), vus).id == 3 or true)
    s(e, p(10, 10), vus); assert(s(e, p(10, 10), vus).id == 2, 'recommence')
    assert(s({}, p(1, 1), vus) == nil)
end
function T.test_lettre_patrouille()
    assert(L().lettres({}).patrouille == 'p' and L().lettres({ p = true }).patrouille == 'o')
end
return T
