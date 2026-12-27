local T = {}
local function prep(F, env)
    local G = reqscript('tradfr/socle/reglages')
    G._fs, G._json = F.fs, F.json
    G._getenv = function(k) return env[k] end
    local M = reqscript('tradfr/modules/traduction')
    M._fs, M._getenv = F.fs, function(k) return env[k] end
    M._crochet_installe = function() return env.crochet ~= false end
    G.charger()
    return M, G
end
function T.test_langue_suit_TRADFR_EN(F)
    local env = { TRADFR_EN = '1' }
    local M, G = prep(F, env)
    assert(M.langue_reelle() == 'en' and G.langue() == 'en')
    env.TRADFR_EN = '0'
    assert(M.langue_reelle() == 'fr' and G.langue() == 'fr', 'ne suit pas le crochet à chaud')
end
function T.test_bascule_ecrit_la_demande_explicite(F)
    local env = { TRADFR_EN = '1' }
    local M = prep(F, env)
    M.basculer()
    assert(F.fichiers['/df/tradfr/langue_demande'] == 'fr', tostring(F.fichiers['/df/tradfr/langue_demande']))
end
function T.test_double_clic_rapide_revient_a_la_langue_de_depart(F)
    local env = { TRADFR_EN = '1' }
    local M = prep(F, env)
    M.basculer()      -- demande fr, le crochet n'a pas encore lu
    assert(M.langue_affichee() == 'fr')
    M.basculer()      -- l'affichage annoncé repasse en anglais
    assert(F.fichiers['/df/tradfr/langue_demande'] == 'en')
    assert(M.langue_affichee() == 'en')
end
function T.test_affichage_suit_le_crochet_une_fois_applique(F)
    local env = { TRADFR_EN = '1' }
    local M = prep(F, env)
    M.basculer(); env.TRADFR_EN = '0'
    assert(M.langue_affichee() == 'fr')
    M.basculer()
    assert(F.fichiers['/df/tradfr/langue_demande'] == 'en')
end
function T.test_sans_crochet_indisponible(F)
    local env = { crochet = false }
    local M = prep(F, env)
    assert(M.langue_reelle() == nil)
    assert(M.basculer() == false)
    assert(F.fichiers['/df/tradfr/langue_demande'] == nil)
end
function T.test_sans_crochet_reglages_gardent_le_choix_installateur(F)
    local env = {}
    local G = reqscript('tradfr/socle/reglages')
    G._fs, G._json, G._getenv = F.fs, F.json, function(k) return env[k] end
    F.fichiers['/df/tradfr/langue-defaut'] = 'fr\n'
    G.charger()
    assert(G.langue() == 'fr')
end
return T
