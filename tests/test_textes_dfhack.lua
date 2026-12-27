local T = {}
local DICO = (os.getenv('TMPDIR') or '/tmp') .. '/tradfr-test-dico2.csv'
local function prep(env)
    local f = io.open(DICO, 'wb'); f:write('"Quit","Quitter"\n"Help","Aide"\n"Quitter","DOUBLE"\n'); f:close()
    local fakes = {
        gui = { Painter = { string = function(self, t) return t end }, paint_frame = function(dc, r, s, t) return t end },
        ['gui.widgets.labels.wrapped_label'] = { getWrappedText = function(self) return self.text_to_wrap end },
        ['gui.dialogs'] = { showMessage = function(t, x) return t, x end },
        helpdb = { get_entry_short_help = function() return 'short EN' end, get_entry_long_help = function() return 'long EN' end },
    }
    for k, v in pairs(fakes) do package.loaded[k] = v end
    dfhack.onStateChange = {}
    dfhack.run_script_with_env = function() return 'ran' end
    local M = reqscript('tradfr/traduction/moteur')
    M._chemin_dico = DICO
    M._getenv = function(k) return env[k] end
    local R = reqscript('tradfr/socle/registre')
    reqscript('tradfr/modules/textes-dfhack')
    return R, fakes
end
local function nettoyer(f) for k in pairs(f) do package.loaded[k] = nil end end

function T.test_demarrer_traduit_et_arreter_restaure()
    local R, f = prep({})
    local origine = f.gui.Painter.string
    local origine_aide = f.helpdb.get_entry_short_help
    R.activer('textes-dfhack')
    assert(R.etat('textes-dfhack') == 'actif')
    assert(f.gui.Painter.string({}, 'Quit') == 'Quitter')
    assert(f.gui.paint_frame(nil, nil, nil, 'Help') == 'Aide')
    local t = f['gui.dialogs'].showMessage('Quit', 'Help')
    assert(t == 'Quitter')
    R.desactiver('textes-dfhack')
    assert(f.gui.Painter.string == origine, 'Painter.string non restauré')
    assert(f.helpdb.get_entry_short_help == origine_aide, 'helpdb non restauré')
    assert(f.gui.Painter.string({}, 'Quit') == 'Quit')
    nettoyer(f)
end
function T.test_anglais_laisse_passer()
    local R, f = prep({ TRADFR_EN = '1' })
    R.activer('textes-dfhack')
    assert(f.gui.Painter.string({}, 'Quit') == 'Quit')
    R.desactiver('textes-dfhack')
    nettoyer(f)
end
function T.test_un_crochet_deja_remplace_par_un_autre_mod_n_est_pas_ecrase()
    local R, f = prep({})
    R.activer('textes-dfhack')
    local autre = function() return 'autre mod' end
    f.gui.paint_frame = autre
    R.desactiver('textes-dfhack')
    assert(f.gui.paint_frame == autre)
    nettoyer(f)
end
function T.test_reactiver_ne_double_pas_la_traduction()
    local R, f = prep({})
    local base = f.gui.Painter.string
    R.activer('textes-dfhack'); R.desactiver('textes-dfhack'); R.activer('textes-dfhack')
    assert(f.gui.Painter.string({}, 'Quit') == 'Quitter', 'traduit deux fois : ' .. f.gui.Painter.string({}, 'Quit'))
    R.desactiver('textes-dfhack')
    assert(f.gui.Painter.string == base)
    nettoyer(f)
end
function T.test_largeur_absente_ne_plante_pas()
    local R, f = prep({})
    R.activer('textes-dfhack')
    local ok, err = pcall(f['gui.widgets.labels.wrapped_label'].getWrappedText, { text_to_wrap = 'Quit' }, nil)
    R.desactiver('textes-dfhack')
    assert(ok, tostring(err))
    nettoyer(f)
end
function T.test_notifications_traduites_puis_rendues()
    local R, f = prep({})
    local classe = { overlay_onupdate = function() end }
    local Liste = { setChoices = function(self, c) self.recu = c end }
    Liste.__index = Liste
    local liste = setmetatable({}, Liste)
    package.loaded['gui/notify'] = nil
    local vrai_reqscript = reqscript
    reqscript = function(n) if n == 'gui/notify' then return { NotifyOverlay = classe } end return vrai_reqscript(n) end
    R.activer('textes-dfhack')
    classe.overlay_onupdate({ subviews = { list = liste } })
    liste:setChoices({ { text = 'Help' } })
    assert(liste.recu[1].text == 'Aide')
    R.desactiver('textes-dfhack')
    reqscript = vrai_reqscript
    liste:setChoices({ { text = 'Help' } })
    assert(liste.recu[1].text == 'Help', 'notification encore traduite après arrêt')
    nettoyer(f)
end
function T.test_aa_traduit_seulement_en_service()
    local R, f = prep({})
    local AA = reqscript('tradfr/traduction/aa')
    R.activer('textes-dfhack')
    assert(AA.traduire_aa('Module seedcaps is enabled.') ~= 'Module seedcaps is enabled.')
    R.desactiver('textes-dfhack')
    assert(AA.traduire_aa('Module seedcaps is enabled.') == 'Module seedcaps is enabled.')
    nettoyer(f)
end
function T.test_fichiers_cp850_sans_utf8()
    for _, p in ipairs({ 'scripts_modinstalled/tradfr/traduction/aa.lua', 'scripts_modinstalled/tradfr/traduction/moteur.lua',
            'scripts_modinstalled/tradfr/traduction/aide_dfhack.txt', 'scripts_modinstalled/tradfr/traduction/mods.lua' }) do
        local h = io.open(p, 'rb'); local t = h:read('*a'); h:close()
        assert(not t:find('[\195\197\226][\128-\191]'), p .. ' contient de l\'UTF-8')
    end
end
function T.test_erreur_dans_la_traduction_rend_le_texte_source()
    local R, f = prep({})
    R.activer('textes-dfhack')
    local M = reqscript('tradfr/traduction/moteur')
    local vrai = M.traduire
    M.traduire = function() error('boum') end
    M.traduire_message = M.traduire
    local ok, r = pcall(f.gui.Painter.string, {}, 'Quit')
    local ok2, t = pcall(f['gui.dialogs'].showMessage, 'Quit', 'Help')
    M.traduire = vrai
    R.desactiver('textes-dfhack')
    assert(ok and r == 'Quit', 'Painter.string a planté : ' .. tostring(r))
    assert(ok2 and t == 'Quit', 'dialogue a planté')
    nettoyer(f)
end
function T.test_aide_lue_a_cote_des_scripts()
    dfhack.findScript = function(n) return '/mods/tradfr/scripts_modinstalled/' .. n .. '.lua' end
    local X = reqscript('tradfr/modules/textes-dfhack')
    assert(X.chemin_aide() == '/mods/tradfr/scripts_modinstalled/tradfr/traduction/aide_dfhack.txt' and X.chemin_aide():match('tradfr/traduction/aide_dfhack%.txt$'), X.chemin_aide())
end
function T.test_textes_de_mods_prioritaires()
    local R, f = prep({})
    R.activer('textes-dfhack')
    assert(f.gui.Painter.string({}, 'Reequip') == 'R\130\130quiper', f.gui.Painter.string({}, 'Reequip'))
    R.desactiver('textes-dfhack')
    nettoyer(f)
end
return T
