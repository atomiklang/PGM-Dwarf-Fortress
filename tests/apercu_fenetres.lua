-- Écrit ce que dessinent les vues (planche, case, couche, x, y), pour tests/apercu_fenetres.py. Depuis tradfr : luajit tests/apercu_fenetres.lua <vue> [langue]
package.path = './tests/?.lua;' .. package.path
require('faux_dfhack')
local vue, langue = arg[1], arg[2] or 'fr'
dfhack.pen = { parse = function(t) return t end }
dfhack.textures.loadTileset = function(c) local l = {}; for i = 1, 7000 do l[i] = c:match('([^/]+)%.png') .. ' ' .. (i - 1) end; return l end
dfhack.textures.getTexposByHandle = function(h) return h end
dfhack.filesystem = { exists = function() return true end }
-- UTF-8 -> cp437, comme DFHack
local CP = 'ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜ'
local t, k = {}, 128
for c in CP:gmatch('[\194-\244][\128-\191]*') do t[c] = string.char(k); k = k + 1 end
t['«'], t['»'] = string.char(174), string.char(175)
dfhack.utf2df = function(s) return (s:gsub('[\194-\244][\128-\191]*', function(c) return t[c] or '?' end)) end
dfhack.df2utf = function(s) return s end
reqscript('tradfr/socle/reglages').langue = function() return langue end
local V = reqscript('tradfr/socle/vitrine')
V._peindre = function(c, x, y) print(c.tile or 'pgm-police-' .. (({ [9] = 'bleu', [10] = 'vert', [11] = 'bleu', [12] = 'rouge', [13] = 'orange', [14] = 'or' })[c.fg] or 'creme') .. ' ' .. c.ch, c.write_to_lower and 0 or 1, x, y) end
V._remplir = function(c, x1, y1, x2, y2) for y = y1, y2 do for x = x1, x2 do V._peindre(c, x, y) end end end
local module, nom = vue:match('(.+):(.+)')
local vues, f = reqscript('tradfr/modules/interface/' .. module .. '-vues'), dofile('tests/exemple_' .. module .. '.lua')()
if os.getenv('GALERIE') then dofile('art/galerie_textes.lua')(vue, f, langue) end
local w, h = f.w or 112, f.h or 46
print('#', w, h, 0, 0)
local p = V.peintre(0, 0, w, h, nil, nil, {})
p:habiller(type(f.titre) == 'table' and f.titre or { fr = '-', en = '-' })
local onglet = f.responsable and ({ voisins = 1, villes = 2, commerce = 3, routes = 4, missions = 5, attaquer = 6 })[nom]
if onglet then
    local R = reqscript('tradfr/modules/interface/royaume-vues')
    f.a_repondre, f.nb_offres, f.missions = f.a_repondre or 1, f.nb_offres or 1, f.missions or {}
    R.onglets(f, p, onglet); R.responsable(f, p)
end
vues[nom](f, p)
