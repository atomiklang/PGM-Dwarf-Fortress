local T = {}
function T.test_ordre_par_priorite()
    local E = reqscript('tradfr/socle/effets')
    local ordre = {}
    E.ajouter({ id = 'b', priorite = 20, dessiner = function() ordre[#ordre+1] = 'b' end })
    E.ajouter({ id = 'a', priorite = 10, dessiner = function() ordre[#ordre+1] = 'a' end })
    E.dessiner_effets({}, 'dwarfmode')
    assert(table.concat(ordre) == 'ab', table.concat(ordre))
end
function T.test_retirer()
    local E = reqscript('tradfr/socle/effets')
    local n = 0
    E.ajouter({ id = 'x', priorite = 1, dessiner = function() n = n + 1 end })
    E.retirer('x')
    E.dessiner_effets({}, 'dwarfmode')
    assert(n == 0)
end
function T.test_effet_en_erreur_retire_seul(F)
    local E = reqscript('tradfr/socle/effets')
    local n = 0
    E.ajouter({ id = 'mal', priorite = 1, dessiner = function() error('x') end })
    E.ajouter({ id = 'bien', priorite = 2, dessiner = function() n = n + 1 end })
    E.dessiner_effets({}, 'dwarfmode'); E.dessiner_effets({}, 'dwarfmode')
    assert(n == 2 and #F.erreurs == 1)
end
function T.test_mise_a_jour_au_tick()
    local E = reqscript('tradfr/socle/effets')
    local vu
    E.ajouter({ id = 'f', priorite = 1, mettre_a_jour = function(n) vu = n end })
    E.mettre_a_jour_effets(7)
    assert(vu == 7)
end
function T.test_moteur_enregistre_comme_module()
    reqscript('tradfr/socle/effets')
    local R = reqscript('tradfr/socle/registre')
    assert(R.modules['socle.effets'] ~= nil)
end
function T.test_meme_priorite_ordre_d_ajout()
    local E = reqscript('tradfr/socle/effets')
    local ordre = {}
    for _, id in ipairs({ 'c', 'a', 'd', 'b', 'e', 'f', 'g', 'h' }) do
        E.ajouter({ id = id, priorite = 5, dessiner = function() ordre[#ordre+1] = id end })
    end
    E.dessiner_effets({}, 'dwarfmode')
    assert(table.concat(ordre) == 'cadbefgh', table.concat(ordre))
end
return T
