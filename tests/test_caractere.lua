-- Phrases de la fiche Caractère : le vrai moteur (compilé à part, hors du jeu) doit rendre exactement ces phrases.
-- traduction/tests/caractere.txt : « anglais | français », en UTF-8.
local T = {}
function T.test_phrases_de_caractere()
    local function absent(c) local r = os.execute('command -v ' .. c .. ' >/dev/null 2>&1'); return r ~= 0 and r ~= true end   -- LuaJIT rend 0 ou true selon sa compilation
    if absent('gcc') or absent('iconv') then print('gcc ou iconv absent : essai sauté'); return end
    local en, fr, entree = {}, {}, (os.getenv('TMPDIR') or '/tmp') .. '/pgm-essai-' .. os.time() .. '.txt'
    for l in io.lines('traduction/tests/caractere.txt') do
        local a, b = l:match('^(.-)| (.*)$'); assert(a, l); en[#en + 1] = a; fr[#fr + 1] = b
    end
    local f = io.open(entree, 'w'); for _, a in ipairs(en) do f:write('[p] ', a, '\n') end; f:close()
    local p = io.popen('bash traduction/outils/rejouer.sh ' .. entree .. ' | iconv -f cp850 -t utf8'); local n = 0
    for l in p:lines() do n = n + 1; local v = l:match('\t(.*)$'); assert((v or l):gsub('%s+$', '') == fr[n]:gsub('%s+$', ''), 'obtenu : ' .. l) end
    p:close(); os.remove(entree); assert(n == #en, n)
end
return T
