-- Panneau des quêtes : toutes les pages se dessinent sans sortir du cadre, les textes tiennent, les boutons répondent.
local T = {}
local V, Q
local function preparer()
    dfhack.pen = { parse = function(t) return t end }
    V, Q = reqscript('tradfr/socle/vitrine'), reqscript('tradfr/modules/interface/quetes-vues')
    V._peindre, V._remplir = function() end, function() end
end
local function peindre(f, sx, sy) local p = V.peintre(0, 0, f.w, f.h, sx, sy, {}); Q.panneau(f, p); return p end
function T.test_pages_et_boutons()
    preparer()
    for _, page in ipairs({ 'reduit', 'mode', 'sommaire', 'quete', 'lexique' }) do
        local f = dofile('tests/exemple_quetes.lua')(page)
        local p = peindre(f, 1, 1)
        assert(#p.zones > 0, page)
        for _, z in ipairs(p.zones) do
            assert(z.x >= 0 and z.y >= 0 and z.x + z.w <= f.w and z.y + z.h <= f.h, page .. ' zone hors du panneau')
            z.agir()
        end
    end
end
function T.test_hauteur_suit_la_place()
    preparer()
    local f = dofile('tests/exemple_quetes.lua')('quete')
    local _, h = Q.mesurer(f, 60); assert(h == 13 + #f.lignes)
    _, h = Q.mesurer(f, 25); assert(h == 25)
    f.h = 25; local p = peindre(f); assert(p.molettes[1].n > p.molettes[1].visibles)
end
function T.test_quetes_des_nouveautes_tiennent_en_largeur()
    preparer()
    for _, q in ipairs(reqscript('tradfr/modules/interface/quetes-nouveautes').QUETES) do
        for _, en in ipairs({ false, true }) do
            local s, e = en and '_en' or '_fr', {}
            assert(#q['titre' .. s] <= Q.LARGE - 16, q.id .. ' titre trop long')
            for k, t in ipairs(q['e' .. s]) do e[k] = { texte = t } end
            for _, l in ipairs(Q.lignes_quete({ en = en }, { lettre = true, intro = q['p' .. s], etapes = e, astuce = q['a' .. s], recompense = 'x' })) do
                assert(#l.texte + l.x + 3 <= Q.LARGE - (l.cadre and 5 or 4), q.id .. ' : ' .. l.texte)
            end
        end
    end
end
function T.test_encadre_ferme_et_coches()
    preparer()
    local l = Q.lignes_quete({ en = false }, { lettre = true, intro = 'Bonjour.', etapes = { { texte = 'a', faite = true }, { texte = 'b' } } })
    assert(l[1].rang == 0 and l[2].rang == 3 and l[4].rang == 6 and not l[5].cadre)
    local c = {}; for _, x in ipairs(l) do if x.coche then c[#c + 1] = x.coche end end
    assert(c[1] == 1 and c[2] == 0 and #c == 2)
end
function T.test_mode_des_quetes_se_lit_en_clair()
    preparer()
    for _, m in ipairs({ 'aide', 'gloire' }) do
        local f = dofile('tests/exemple_quetes.lua')('sommaire'); f.mode = m
        local ecrits, txt = {}, V.Peintre.txt
        V.Peintre.txt = function(s, x, y, t, ...) ecrits[#ecrits + 1] = t; return txt(s, x, y, t, ...) end
        local p = peindre(f); V.Peintre.txt = txt
        local tout = table.concat(ecrits, '|')
        assert(tout:find('Mode des qu', 1, true) and tout:find('Gloire', 1, true), tout)
        assert(tout:find(m == 'aide' and 'certaines qu' or 'vous-m', 1, true), tout)
        assert(not tout:find('offert', 1, true))
        for _, attendu in ipairs({ 'aide', 'gloire' }) do   -- chaque bouton donne son mode, jamais l'autre
            local x = attendu == 'aide' and Q.LARGE - 23 or Q.LARGE - 12
            assert(V.cliquer(p, x + 1, 5) and f.dernier[1] == 'choisir' and f.dernier[2] == attendu)
        end
    end
end
return T
