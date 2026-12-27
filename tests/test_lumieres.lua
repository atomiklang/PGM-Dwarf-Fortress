-- Module « lumieres » : pilote le plugin dflight (Dynamic Lighting de Luca).
local T = {}
local function prepare(opts)
    opts = opts or {}
    local cmds = {}
    dfhack.run_command_silent = function(...)
        local a = table.concat({...}, ' ')
        if a == 'pgm-lumieres' then return opts.statut or '', opts.plugin == false and 1 or 0 end
        if a == 'dflight' then return '', opts.luca and 0 or 1 end
        cmds[#cmds+1] = a
        if opts.echec and a == 'enable pgm-lumieres' then return 'Plugin dflight was not built for this version of DFHack.', 1 end
        return '', 0
    end
    dfhack.getHackPath = function() return '/df/hack/' end
    dfhack.getModSourcePath = function() return '/mods/pgm' end
    local F = faux
    local L = reqscript('tradfr/modules/visuels/lumieres')
    L._fs = { lire = function() end, ecrire = function(p, s) cmds.fichier = { p, s }; return true end }
    return L, cmds, reqscript('tradfr/socle/registre')
end
function T.test_lumieres_demarrer_active_plugin()
    local L, cmds, R = prepare()
    R.activer('lumieres')
    assert(cmds[1] == 'enable pgm-lumieres', tostring(cmds[1]))
    R.desactiver('lumieres')
    assert(cmds[#cmds] == 'disable pgm-lumieres', tostring(cmds[#cmds]))
end
function T.test_lumieres_plugin_absent()
    local L, cmds, R = prepare({ plugin = false })
    R.activer('lumieres')
    assert(R.etat('lumieres') == 'en_erreur', R.etat('lumieres'))
    assert(#cmds == 0, 'commande lancée sans plugin')
end
function T.test_lumieres_mod_luca_present()
    local L, cmds, R = prepare({ luca = true })
    R.activer('lumieres')
    assert(#cmds == 0, 'enable lancé alors que le mod de Luca est actif')
    assert(L.diagnostic().mod_luca == true)
end
function T.test_lumieres_version_differente()
    local L, cmds, R = prepare({ echec = true })
    R.activer('lumieres')
    assert(R.etat('lumieres') == 'en_erreur', R.etat('lumieres'))
end
function T.test_lumieres_ecrit_source()
    local L, cmds, R = prepare()
    R.activer('lumieres')
    assert(cmds.fichier and cmds.fichier[1] == '/df/hack/data/pgm-lumieres/source.txt' and cmds.fichier[2] == '/mods/pgm', 'source.txt')
    R.desactiver('lumieres')
end
local STATUT = 'dflight is on, ambient 25%\ncamera on, grade 40%\n'
function T.test_lumieres_applique_camera_off()
    local L, cmds, R = prepare({ statut = STATUT })
    R.activer('lumieres')
    assert(L.changer('camera'))
    assert(cmds[#cmds] == 'pgm-lumieres camera off', cmds[#cmds])
    R.desactiver('lumieres')
end
function T.test_lumieres_applique_camera_on()
    local L, cmds, R = prepare({ statut = 'camera off, grade 40%\n' })
    R.activer('lumieres')
    assert(L.changer('camera'))
    assert(cmds[#cmds] == 'pgm-lumieres camera on', cmds[#cmds])
    R.desactiver('lumieres')
end
function T.test_lumieres_applique_grade()
    for avant, apres in pairs({ [20] = 40, [35] = 40, [40] = 60, [100] = 0 }) do
        local L, cmds, R = prepare({ statut = 'camera on, grade ' .. avant .. '%\n' })
        R.activer('lumieres')
        assert(L.changer('grade'))
        assert(cmds[#cmds] == 'pgm-lumieres grade ' .. apres, cmds[#cmds])
        R.desactiver('lumieres')
    end
end
function T.test_lumieres_libelles_fr_en()
    local L, _, R = prepare({ statut = STATUT })
    R.activer('lumieres')
    local l = L.lignes_options()
    assert(#l == 2, #l)
    for _, x in ipairs(l) do
        assert(x.lumieres and x.texte.fr ~= '' and x.texte.en ~= '' and x.texte.fr ~= x.texte.en, x.lumieres)
    end
    assert(l[2].texte.fr:find('40 %', 1, true), l[2].texte.fr)
    R.desactiver('lumieres')
end
function T.test_lumieres_options_indisponibles_cachees()
    local L, _, R = prepare({ statut = 'camera off, grade unavailable\n' })
    R.activer('lumieres')
    local l = L.lignes_options()
    assert(#l == 1 and l[1].lumieres == 'camera')
    assert(not L.changer('wind'))
    R.desactiver('lumieres')
end
function T.test_lumieres_pas_options_si_eteint()
    local L, _, R = prepare({ luca = true, statut = STATUT })
    R.activer('lumieres')
    assert(#L.lignes_options() == 0)
end
function T.test_lumieres_ombres()
    local L, cmds, R = prepare({ statut = 'camera on, grade 40%\nnight 38%, cavern glow on, sun shadows on\n' })
    R.activer('lumieres')
    local l = L.lignes_options()
    assert(#l == 3 and l[2].lumieres == 'shadows' and l[2].texte.fr:find('[X]', 1, true), #l)
    assert(L.changer('shadows'))
    assert(cmds[#cmds] == 'pgm-lumieres shadows off', cmds[#cmds])
    R.desactiver('lumieres')
end
return T
