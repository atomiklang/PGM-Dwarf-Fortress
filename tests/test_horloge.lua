local T = {}
local function prep()
    return reqscript('tradfr/socle/horloge'), reqscript('tradfr/socle/registre')
end
function T.test_intervalle_respecte()
    local H, R = prep()
    local n = 0
    R.enregistrer({ id = 'a', intervalle = 10, tick = function() n = n + 1 end })
    R.activer('a')
    for f = 1, 30 do H.battre(f) end
    assert(n == 3, 'ticks : ' .. n)
end
function T.test_intervalle_par_defaut_chaque_frame()
    local H, R = prep()
    local n = 0
    R.enregistrer({ id = 'b', tick = function() n = n + 1 end })
    R.activer('b')
    for f = 1, 5 do H.battre(f) end
    assert(n == 5)
end
function T.test_module_inactif_ne_recoit_rien()
    local H, R = prep()
    local n = 0
    R.enregistrer({ id = 'c', tick = function() n = n + 1 end })
    for f = 1, 5 do H.battre(f) end
    assert(n == 0)
end
function T.test_erreur_de_tick_coupe_seulement_ce_module()
    local H, R = prep()
    R.signaler = function() end
    local n = 0
    R.enregistrer({ id = 'd', tick = function() error('x') end })
    R.enregistrer({ id = 'e', tick = function() n = n + 1 end })
    R.activer('d'); R.activer('e')
    for f = 1, 4 do H.battre(f) end
    assert(R.etat('d') == 'en_erreur' and n == 4)
end
function T.test_demarrer_une_seule_boucle(F)
    local H = prep()
    H.demarrer(); H.demarrer()
    assert(#F.timeouts == 1, 'boucles : ' .. #F.timeouts)
    H.arreter()
end
function T.test_boucle_relancee_si_arretee(F)
    local H = prep()
    H.demarrer()
    assert(#F.timeouts == 1)
    -- la minuterie a été annulée (monde déchargé) : aucun battement depuis longtemps
    H._dernier_battement = -1000
    H.surveiller(0)
    assert(#F.timeouts == 2, 'boucle non relancée')
    H.arreter()
end
function T.test_boucle_relancee_apres_120_affichages_sans_battement()
    local F = faux or {}
    local H = reqscript('tradfr/socle/horloge')
    dfhack.__timeouts = nil
    H.arreter(); H.demarrer()
    local avant = #(_G.F_TIMEOUTS or {})
    local n = 0
    local vrai = dfhack.timeout
    dfhack.timeout = function(...) n = n + 1 end
    for _ = 1, 121 do H.surveiller(0) end
    dfhack.timeout = vrai
    H.arreter()
    assert(n == 1, 'relances : ' .. n)
end
return T
