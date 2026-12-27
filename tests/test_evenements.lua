local T = {}
function T.test_module_actif_recoit_l_evenement()
    local R = reqscript('tradfr/socle/registre')
    local E = reqscript('tradfr/socle/evenements')
    local recus = {}
    R.enregistrer({ id = 'ev1', evenement = function(c) recus[#recus + 1] = c end })
    R.enregistrer({ id = 'ev2', evenement = function(c) error('pas pour moi') end })
    R.activer('ev1')
    E.diffuser('MAP_LOADED')
    assert(#recus == 1 and recus[1] == 'MAP_LOADED')
    assert(R.etat('ev2') == 'inactif')
end
function T.test_erreur_coupe_seulement_le_module()
    local R = reqscript('tradfr/socle/registre')
    local E = reqscript('tradfr/socle/evenements')
    R.signaler = function() end
    local n = 0
    R.enregistrer({ id = 'ev3', evenement = function() error('x') end })
    R.enregistrer({ id = 'ev4', evenement = function() n = n + 1 end })
    R.activer('ev3'); R.activer('ev4')
    E.diffuser('X'); E.diffuser('X')
    assert(R.etat('ev3') == 'en_erreur' and n == 2)
end
return T
