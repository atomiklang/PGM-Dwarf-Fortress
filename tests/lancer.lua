-- Lance tous les tests/test_*.lua ; chaque fichier renvoie une table nom -> fonction.
package.path = './tests/?.lua;' .. package.path
-- Le jeu tourne avec Lua 5.3 : ce qui n'existe que dans LuaJIT doit échouer ici aussi.
local atan, atan2 = math.atan, math.atan2
if atan2 then math.atan = function(y, x) return x and atan2(y, x) or atan(y) end end
math.atan2, math.pow, math.log10, math.cosh, math.sinh, math.tanh, math.ldexp, math.frexp = nil, nil, nil, nil, nil, nil, nil, nil
getfenv, table.getn, table.maxn = nil, nil, nil
local F = require('faux_dfhack')
local fichiers = {}
local p = io.popen('ls tests/test_*.lua 2>/dev/null')
for f in p:lines() do fichiers[#fichiers+1] = f end
p:close()
local ok, total, echecs = 0, 0, {}
for _, f in ipairs(fichiers) do
    local tests = dofile(f)
    local noms = {}
    for n in pairs(tests) do noms[#noms+1] = n end
    table.sort(noms)
    for _, n in ipairs(noms) do
        total = total + 1
        F.reinitialiser()
        local r, err = pcall(tests[n], F)
        if r then ok = ok + 1 else echecs[#echecs+1] = f .. ' :: ' .. n .. ' : ' .. tostring(err) end
    end
end
for _, e in ipairs(echecs) do print('ECHEC ' .. e) end
print(('%s %d/%d'):format(#echecs == 0 and 'OK' or 'ECHECS', ok, total))
os.exit(#echecs == 0 and 0 or 1)
