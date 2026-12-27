-- Module « meteo » : pgm-visuel, qui ne fait plus que les effets que Luca (pgm-lumieres) n'a pas.
local T = {}
local function prepare(opts)
    opts = opts or {}
    local cmds = {}
    dfhack.run_command_silent = function(...)
        local a = table.concat({...}, ' ')
        if a == 'pgm-visuel' then return '', opts.plugin == false and 1 or 0 end
        cmds[#cmds+1] = a
        return '', 0
    end
    local M = reqscript('tradfr/modules/visuels/meteo')
    return M, cmds, reqscript('tradfr/socle/registre')
end
local function contient(cmds, c) for _, x in ipairs(cmds) do if x == c then return true end end end
function T.test_meteo_allume_sans_reglage()
    local M, cmds, R = prepare()
    R.activer('meteo')
    assert(contient(cmds, 'enable pgm-visuel'))
    for _, c in ipairs(cmds) do assert(not c:match('^pgm%-visuel %S+ o'), 'aucun effet à régler : ' .. c) end
    assert(R.etat('meteo') == 'actif', R.etat('meteo'))
end
function T.test_meteo_plugin_absent()
    local M, cmds, R = prepare({ plugin = false })
    R.activer('meteo')
    assert(R.etat('meteo') == 'en_erreur', R.etat('meteo'))
end
function T.test_meteo_arreter_desactive()
    local M, cmds, R = prepare()
    R.activer('meteo'); R.desactiver('meteo')
    assert(cmds[#cmds] == 'disable pgm-visuel', tostring(cmds[#cmds]))
end
return T
