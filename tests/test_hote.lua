local T = {}
function T.test_cadre_suit_default_pos_comme_l_overlay()
    local H = reqscript('tradfr/socle/hote')
    local c = H.cadre({ ATTRS = { default_pos = { x = 1, y = 6 }, frame = { w = 4, h = 24 } } })
    assert(c.l == 0 and c.t == 5 and c.w == 4 and c.h == 24)
    c = H.cadre({ ATTRS = { default_pos = { x = -34, y = -5 }, frame = { w = 5, h = 1 } } })
    assert(c.r == 33 and c.b == 4 and c.l == nil)
    c = H.cadre({ ATTRS = { fullscreen = true } })
    assert(c.l == 0 and c.r == 0 and c.t == 0 and c.b == 0)
end
function T.test_heberger_transmet_les_surcouches_remplacees()
    local cmds = {}
    dfhack.run_command_silent = function(...) cmds[#cmds+1] = table.concat({...}, ' ') end
    package.loaded['gui'] = package.loaded['gui'] or {}   -- l'interface n'est pas testée ici
    local H = reqscript('tradfr/socle/hote')
    H.heberger({ id = 'h', remplace = { 'vieux.colonne' }, classe = { ATTRS = {} } })
    reqscript('tradfr/socle/registre').activer('h')
    assert(cmds[1] == 'overlay disable vieux.colonne', table.concat(cmds, ' | '))
end
return T
