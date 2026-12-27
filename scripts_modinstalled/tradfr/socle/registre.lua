--@module = true
-- TradFr — registre des modules.
-- Chaque module est appelé sous pcall : à la première erreur il est coupé
-- (état 'en_erreur'), arrêté proprement et signalé une seule fois. Les autres continuent.
--
-- appeler(id, fonction, ...) -> ok, résultat
-- def = { id, nom = {fr, en}, volet, demarrer(), arreter(),
--         tick(n)?, dessiner(dc, vue)?, clic(touches)?, intervalle?, vues?, redemarrage?, dernier? }

modules = modules or {}   -- id -> { def = def, etat = 'inactif'|'actif'|'en_erreur' }
local cache_actifs = nil  -- liste triée des actifs, recalculée seulement après un changement d'état
local function invalider() cache_actifs = nil end

-- Remplaçable (le point d'entrée l'oriente vers une bulle à l'écran).
function signaler(id, err)
    dfhack.printerr(('[TradFr] module « %s » coupé après une erreur : %s'):format(id, tostring(err)))
end

function enregistrer(def)
    assert(type(def) == 'table' and type(def.id) == 'string', 'module sans id')
    if modules[def.id] then return end
    modules[def.id] = { def = def, etat = 'inactif' }
    invalider()
end

function etat(id)
    local m = modules[id]
    return m and m.etat or nil
end

local function couper(m, err)
    m.etat = 'en_erreur'
    invalider()
    if m.def.arreter then pcall(m.def.arreter) end
    pcall(signaler, m.def.id, err)
end

function appeler(id, nom_fonction, ...)
    local m = modules[id]
    if not m or m.etat ~= 'actif' then return false end
    local f = m.def[nom_fonction]
    if not f then return true end
    local ok, res = pcall(f, ...)
    if not ok then couper(m, res); return false end
    return true, res
end

function activer(id)
    local m = modules[id]
    if not m or m.etat == 'actif' then return end
    m.etat = 'actif'
    invalider()
    -- anciennes surcouches (mod traducfr) que ce module remplace : sinon les deux dessinent, au double du coût
    for _, nom in ipairs(m.def.remplace or {}) do
        local vu, base = pcall(function() return require('plugins.overlay').get_state().db end)
        local absent = vu and base and not base[nom]   -- l'ancien mod n'est plus là : rien à couper
        if not absent and dfhack.run_command_silent then pcall(dfhack.run_command_silent, 'overlay', 'disable', nom) end
    end
    if m.def.demarrer then
        local ok, err = pcall(m.def.demarrer)
        if not ok then couper(m, err) end
    end
end

function desactiver(id)
    local m = modules[id]
    if not m or m.etat ~= 'actif' then return end
    m.etat = 'inactif'
    invalider()
    if m.def.arreter then
        local ok, err = pcall(m.def.arreter)
        if not ok then pcall(signaler, id, err) end
    end
end

function actifs()
    if cache_actifs then return cache_actifs end
    local l = {}
    for _, m in pairs(modules) do if m.etat == 'actif' then l[#l+1] = m.def end end
    table.sort(l, function(a, b)
        if (a.dernier or false) ~= (b.dernier or false) then return not a.dernier end   -- ceux qui prennent la carte passent après les panneaux
        return a.id < b.id
    end)
    cache_actifs = l
    return l
end

-- Relance un module coupé après une erreur (par ex. un module système au chargement suivant).
function relancer(id)
    local m = modules[id]
    if not m then return end
    if m.etat == 'en_erreur' then m.etat = 'inactif'; invalider() end
    activer(id)
end

function tous()
    local l = {}
    for _, m in pairs(modules) do l[#l+1] = m.def end
    table.sort(l, function(a, b) return a.id < b.id end)
    return l
end
