-- Gestes d'étude : tout tient autour de la case, chacun à son rythme, format lu par le plugin.
local T = {}
local function M() return reqscript('tradfr/modules/contenu/universite-gestes') end
function T.test_tout_tient_autour_de_la_case()
    local m = M(); local vus = {}
    for n = 1, 5 do for k = 0, m.PAS * 4 - 1 do
        local t = k * m.CADENCE
        vus[m.geste(n, t)] = true
        for l in m.texte({ { x = 10, y = 20, n = n } }, t):gmatch('[^\n]+') do
            local x, y, dx, dy, w, h, c = l:match('^(%d+) (%d+) (%-?%d+) (%-?%d+) (%d+) (%d+) (%x%x%x%x%x%x)$')
            assert(x == '10' and y == '20' and c, l)
            dx, dy, w, h = tonumber(dx), tonumber(dy), tonumber(w), tonumber(h)
            assert(dx >= 0 and dy >= -8 and dx + w <= 34 and dy + h <= 32 and w > 0 and h > 0, l)
        end
    end end
    assert(vus.lire and vus.ecrire and vus.penser)
end
function T.test_chacun_son_rythme()
    local m = M(); local vus, n = {}, 0
    for i = 1, 5 do local s, k = m.geste(i, 5000); if not vus[s .. k] then vus[s .. k] = true; n = n + 1 end end
    assert(n == 5 and m.texte({}, 0) == '')
end
return T
