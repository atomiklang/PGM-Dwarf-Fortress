-- Module « qualite » : pilote le plugin pgm-qualite (couleur des objets selon la qualité).
local T = {}
local function prepare(opts)
    opts = opts or {}
    local cmds = {}
    dfhack.run_command_silent = function(...)
        local a = table.concat({...}, ' ')
        if a == 'pgm-qualite' then return '', opts.plugin == false and 1 or 0 end
        cmds[#cmds+1] = a
        return '', 0
    end
    local M = reqscript('tradfr/modules/interface/qualite')
    return M, cmds, reqscript('tradfr/socle/registre')
end
local function contient(cmds, c) for _, x in ipairs(cmds) do if x == c then return true end end end
function T.test_qualite_active_le_plugin()
    local M, cmds, R = prepare()
    R.activer('qualite')
    assert(contient(cmds, 'enable pgm-qualite'))
    for _, c in ipairs(cmds) do assert(not c:match('^pgm%-qualite %S+ o'), 'aucun effet à régler : ' .. c) end
    assert(R.etat('qualite') == 'actif', R.etat('qualite'))
end
function T.test_qualite_plugin_absent_erreur()
    local M, cmds, R = prepare({ plugin = false })
    R.activer('qualite')
    assert(R.etat('qualite') == 'en_erreur', R.etat('qualite'))
end
function T.test_qualite_arret()
    local M, cmds, R = prepare()
    R.activer('qualite'); R.desactiver('qualite')
    assert(cmds[#cmds] == 'disable pgm-qualite', tostring(cmds[#cmds]))
end
return T
