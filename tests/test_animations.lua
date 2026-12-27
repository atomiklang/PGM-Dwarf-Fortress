-- Module « animations » : pilote le plugin pgm-animations (démarche et gestes, dérivé de smooth-movement DFHack).
local T = {}
local function prepare(opts)
    opts = opts or {}
    local cmds = {}
    dfhack.run_command_silent = function(...)
        local a = table.concat({...}, ' ')
        if a == 'pgm-animations' then return '', opts.plugin == false and 1 or 0 end
        cmds[#cmds+1] = a
        if a == 'enable pgm-animations' then
            if opts.concurrent then return 'Disable official smooth-movement before enabling pgm-animations.', 1 end
            if opts.echec then return 'not built for this version', 1 end
        end
        return '', 0
    end
    local A = reqscript('tradfr/modules/visuels/animations')
    return A, cmds, reqscript('tradfr/socle/registre')
end
function T.test_animations_demarrer_active_plugin()
    local A, cmds, R = prepare()
    R.activer('animations')
    assert(cmds[1] == 'enable pgm-animations', tostring(cmds[1]))
    assert(cmds[2] == 'pgm-animations work on', tostring(cmds[2]))
    assert(cmds[3] == 'pgm-animations pick on', tostring(cmds[3]))
    assert(A.diagnostic().allume == true)
end
function T.test_animations_arreter_desactive()
    local A, cmds, R = prepare()
    R.activer('animations'); R.desactiver('animations')
    assert(cmds[#cmds] == 'disable pgm-animations', tostring(cmds[#cmds]))
    assert(A.diagnostic().allume == false)
end
function T.test_animations_plugin_absent()
    local A, cmds, R = prepare({ plugin = false })
    R.activer('animations')
    assert(R.etat('animations') == 'en_erreur', R.etat('animations'))
    assert(#cmds == 0)
end
function T.test_animations_concurrent_present()
    local A, cmds, R = prepare({ concurrent = true })
    R.activer('animations')
    assert(R.etat('animations') ~= 'en_erreur', 'un concurrent actif n\'est pas une erreur')
    assert(A.diagnostic().concurrent == true and A.diagnostic().allume == false)
end
function T.test_animations_version_differente()
    local A, cmds, R = prepare({ echec = true })
    R.activer('animations')
    assert(R.etat('animations') == 'en_erreur', R.etat('animations'))
end
function T.test_animations_arreter_coupe_demo_et_outils()
    local A, cmds, R = prepare()
    for _ = 1, 3 do R.activer('animations'); R.desactiver('animations') end
    local n = #cmds
    assert(cmds[n-2] == 'pgm-animations demo off', tostring(cmds[n-2]))
    assert(cmds[n-1] == 'pgm-animations pick off', tostring(cmds[n-1]))
    assert(cmds[n] == 'disable pgm-animations', tostring(cmds[n]))
end
return T
