-- Faux environnement DFHack pour tester la logique du socle hors du jeu.
-- reqscript charge les vrais fichiers de scripts_modinstalled dans un environnement
-- propre, comme DFHack (les globales du script deviennent les champs du module).
local F = {}
F.racine = 'scripts_modinstalled/'
function F.reinitialiser()
    F.erreurs, F.fichiers, F.cache, F.timeouts = {}, {}, {}, {}
    if dfhack then dfhack.filesystem = nil end
end
F.reinitialiser()
dfhack = {
    printerr = function(...) F.erreurs[#F.erreurs+1] = table.concat({...}, ' ') end,
    getDFPath = function() return '/df' end,
    utf2df = function(s) return s end,
    timeout = function(n, unite, f) F.timeouts[#F.timeouts+1] = { n = n, unite = unite, f = f } end,
    textures = {},
}
function reqscript(nom)
    if F.cache[nom] then return F.cache[nom] end
    local env = setmetatable({}, { __index = _G })
    F.cache[nom] = env
    local chunk = assert(loadfile(F.racine .. nom .. '.lua'))
    setfenv(chunk, env)
    chunk()
    return env
end
-- Système de fichiers simulé : le socle passe toujours par fs.lire / fs.ecrire.
F.fs = {
    lire = function(p) return F.fichiers[p] end,
    ecrire = function(p, s) F.fichiers[p] = s; return true end,
}
-- JSON minimal (DFHack fournit require('json')) : on stocke des tables Lua sérialisées.
F.json = {
    encode = function(t)
        local function enc(v)
            if type(v) == 'table' then
                local p = {}
                for k, x in pairs(v) do p[#p+1] = ('[%q]=%s'):format(tostring(k), enc(x)) end
                table.sort(p)
                return '{' .. table.concat(p, ',') .. '}'
            elseif type(v) == 'string' then return ('%q'):format(v) end
            return tostring(v)
        end
        return enc(t)
    end,
    decode = function(s)
        local f = loadstring('return ' .. s)
        if not f then error('JSON illisible') end
        setfenv(f, {})
        return f()
    end,
}
return F
