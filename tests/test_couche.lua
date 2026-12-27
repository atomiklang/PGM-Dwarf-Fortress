local T = {}
function T.test_dessin_en_erreur_coupe_le_module()
    local C = reqscript('tradfr/socle/couche')
    local R = reqscript('tradfr/socle/registre')
    R.signaler = function() end
    local vus = 0
    R.enregistrer({ id = 'mal', dessiner = function() error('x') end })
    R.enregistrer({ id = 'bien', dessiner = function() vus = vus + 1 end })
    R.activer('mal'); R.activer('bien')
    C.dessiner_tout({}, 'dwarfmode'); C.dessiner_tout({}, 'dwarfmode')
    assert(R.etat('mal') == 'en_erreur' and vus == 2)
end
function T.test_vues_filtrees()
    local C = reqscript('tradfr/socle/couche')
    local R = reqscript('tradfr/socle/registre')
    local vus = 0
    R.enregistrer({ id = 'titre', vues = { 'title' }, dessiner = function() vus = vus + 1 end })
    R.activer('titre')
    C.dessiner_tout({}, 'dwarfmode')
    C.dessiner_tout({}, 'title')
    assert(vus == 1)
end
function T.test_vue_fine_reconnue()
    local C = reqscript('tradfr/socle/couche')
    local R = reqscript('tradfr/socle/registre')
    local vus, clics = 0, 0
    R.enregistrer({ id = 'fin', vues = { 'dwarfmode/Default' }, dessiner = function() vus = vus + 1 end, clic = function() clics = clics + 1 end })
    R.activer('fin')
    C.dessiner_tout({}, 'dwarfmode', 'dwarfmode/Default'); C.clic_tout({}, 'dwarfmode', 'dwarfmode/Default')
    C.dessiner_tout({}, 'dwarfmode', 'dwarfmode/Designate/DIG_DIG'); C.dessiner_tout({}, 'dwarfmode', 'dwarfmode/DefaultX')
    assert(vus == 1 and clics == 1, vus .. '/' .. clics)
end
function T.test_module_en_dernier_recoit_apres_les_autres()
    local C = reqscript('tradfr/socle/couche')
    local R = reqscript('tradfr/socle/registre')
    local suite = {}
    R.enregistrer({ id = 'a_carte', dernier = true, clic = function() suite[#suite+1] = 'carte'; return true end })
    R.enregistrer({ id = 'z_bouton', clic = function() suite[#suite+1] = 'bouton'; return false end })
    R.activer('a_carte'); R.activer('z_bouton')
    C.clic_tout({ _MOUSE_L = true }, 'dwarfmode')
    assert(table.concat(suite, ',') == 'bouton,carte', table.concat(suite, ','))
end
function T.test_clic_s_arrete_au_premier_preneur()
    local C = reqscript('tradfr/socle/couche')
    local R = reqscript('tradfr/socle/registre')
    local b = 0
    R.enregistrer({ id = 'a', clic = function() return true end })
    R.enregistrer({ id = 'b', clic = function() b = b + 1; return true end })
    R.activer('a'); R.activer('b')
    assert(C.clic_tout({ _MOUSE_L = true }, 'dwarfmode') == true)
    assert(b == 0)
end
function T.test_clic_en_erreur_coupe_et_laisse_passer()
    local C = reqscript('tradfr/socle/couche')
    local R = reqscript('tradfr/socle/registre')
    R.signaler = function() end
    R.enregistrer({ id = 'a', clic = function() error('x') end })
    R.activer('a')
    assert(C.clic_tout({}, 'dwarfmode') == false)
    assert(R.etat('a') == 'en_erreur')
end
return T
