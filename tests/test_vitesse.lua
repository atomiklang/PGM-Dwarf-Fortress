-- Module « vitesse » : multiplicateur du plafond de simulation (repris de pgm-fluidity), ralenti en premier.
local T = {}
local function prepare(base)
    local cap = { v = base or 100, ratio = 1.7 }
    local V = reqscript('tradfr/modules/interface/vitesse')
    V._api = { lire = function() return cap.v end, ecrire = function(v) cap.v = v; cap.ratio = v / 60 end,
               lire_ratio = function() return cap.ratio end, ecrire_ratio = function(r) cap.ratio = r end }
    return V, cap, reqscript('tradfr/socle/registre')
end
function T.test_vitesse_facteurs_ralenti_en_premier()
    local V = prepare()
    assert(V.FACTEURS[1] == 0.25 and V.FACTEURS[2] == 0.5 and V.FACTEURS[3] == 1 and V.FACTEURS[4] == 2)
end
function T.test_vitesse_regler_quart()
    local V, cap, R = prepare(100)
    R.activer('vitesse')
    assert(V.regler(0.25)); assert(cap.v == 25, cap.v)
    assert(V.facteur() == 0.25)
end
function T.test_vitesse_relative_au_plafond_initial()
    local V, cap, R = prepare(60)
    R.activer('vitesse'); V.regler(2); assert(cap.v == 120, cap.v)
end
function T.test_vitesse_arreter_restaure()
    local V, cap, R = prepare(100)
    R.activer('vitesse'); V.regler(0.5); R.desactiver('vitesse')
    assert(cap.v == 100, cap.v)
end
function T.test_vitesse_changement_externe_preserve()
    local V, cap, R = prepare(100)
    R.activer('vitesse'); V.regler(2); cap.v = 77
    local ok = V.regler(0.5); assert(not ok, 'réglage malgré changement externe')
    R.desactiver('vitesse'); assert(cap.v == 77, cap.v)
end
function T.test_vitesse_relance_x3_propre()
    local V, cap, R = prepare(100)
    for _ = 1, 3 do R.activer('vitesse'); V.regler(0.25); R.desactiver('vitesse') end
    assert(cap.v == 100, cap.v)
end
function T.test_vitesse_facteur_inconnu_refuse()
    local V, cap, R = prepare(100)
    R.activer('vitesse'); assert(not V.regler(3)); assert(cap.v == 100)
end
function T.test_vitesse_arreter_restaure_ratio_exact()
    local V, cap, R = prepare(100)
    R.activer('vitesse'); V.regler(0.5); R.desactiver('vitesse')
    assert(cap.v == 100 and cap.ratio == 1.7, tostring(cap.ratio))
end
function T.test_vitesse_clic_entre_boutons_non_absorbe()
    local V = prepare(100)
    assert(V.bouton_sous(0) == 1 and V.bouton_sous(V.LARGEUR - 1) == 1)
    assert(V.bouton_sous(V.LARGEUR) == nil, 'espace entre boutons')
    assert(V.bouton_sous(V.PAS) == 2 and V.bouton_sous(-1) == nil and V.bouton_sous(4 * V.PAS) == nil)
end
return T
