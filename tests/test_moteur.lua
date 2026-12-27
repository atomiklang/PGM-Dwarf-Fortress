local T = {}
local DICO = (os.getenv('TMPDIR') or '/tmp') .. '/tradfr-test-dico.csv'
local function prep(env)
    local f = io.open(DICO, 'wb')
    f:write('"Settings","R\130glages"\n"Quit","Quitter"\n"Line one","Ligne un"\n"multi\nligne","multi\nligne FR"\n"cassé\n')
    f:close()
    local M = reqscript('tradfr/traduction/moteur')
    M._chemin_dico = DICO
    M._getenv = function(k) return env[k] end
    return M, M.charger()
end
function T.test_charge_le_dictionnaire_csv()
    local _, n = prep({})
    assert(n == 4, 'entrées : ' .. tostring(n))
end
function T.test_traduit_texte_exact_et_espaces()
    local M = prep({})
    assert(M.traduire('Quit') == 'Quitter')
    assert(M.traduire('  Quit ') == '  Quitter ')
end
function T.test_motif_avec_nombre()
    local M = prep({})
    assert(M.traduire('3 invaders') == '3 envahisseurs', M.traduire('3 invaders'))
    assert(M.traduire('1 invader') == '1 envahisseur')
end
function T.test_anglais_ne_traduit_rien()
    local M = prep({ TRADFR_EN = '1' })
    assert(M.traduire('Quit') == 'Quit')
end
function T.test_texte_sur_plusieurs_lignes()
    local M = prep({})
    assert(M.traduire('Quit\nSettings') == 'Quitter\nR\130glages')
end
function T.test_message_copie_sans_modifier_l_original()
    local M = prep({})
    local src = { 'Quit', { text = 'Settings', pen = 4 } }
    local r = M.traduire_message(src)
    assert(r[1] == 'Quitter' and r[2].text == 'R\130glages' and r[2].pen == 4)
    assert(src[1] == 'Quit' and src[2].text == 'Settings', 'original modifié')
end
function T.test_inconnu_reste_anglais()
    local M = prep({})
    assert(M.traduire('Totally unknown text') == 'Totally unknown text')
    assert(M.traduire(nil) == nil and M.traduire(42) == 42)
end
return T
