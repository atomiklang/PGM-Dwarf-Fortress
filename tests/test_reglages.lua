local T = {}
local CHEMIN = '/df/dfhack-config/tradfr/reglages.json'
local function preparer(F)
    local G = reqscript('tradfr/socle/reglages')
    G._fs, G._json = F.fs, F.json
    G._getenv = function() return nil end
    return G, reqscript('tradfr/socle/registre')
end

function T.test_json_corrompu_revient_aux_defauts_et_reecrit(F)
    local G = preparer(F)
    F.fichiers[CHEMIN] = '{{{ pas du json'
    G.charger()
    assert(G.module_actif('quelconque') == true)
    assert(F.fichiers[CHEMIN] ~= '{{{ pas du json', 'fichier non réécrit')
    assert(pcall(F.json.decode, F.fichiers[CHEMIN]), 'fichier réécrit illisible')
end

function T.test_fichier_absent_defauts(F)
    local G = preparer(F)
    G.charger()
    assert(G.module_actif('x') == true)
    assert(G.lire('inconnu', 42) == 42)
end

function T.test_cle_inconnue_ignoree(F)
    local G = preparer(F)
    F.fichiers[CHEMIN] = F.json.encode({ modules = { a = false }, bizarre = 'x', langue = 'klingon' })
    G.charger()
    assert(G.module_actif('a') == false)
    assert(G.langue() == 'en', 'langue invalide acceptée : ' .. tostring(G.langue()))
end

function T.test_langue_par_defaut_installateur_fr(F)
    local G = preparer(F)
    F.fichiers['/df/tradfr/langue-defaut'] = 'fr\n'
    G.charger()
    assert(G.langue() == 'fr')
end

function T.test_langue_par_defaut_sans_installateur_en(F)
    local G = preparer(F)
    G.charger()
    assert(G.langue() == 'en')
end

function T.test_changement_redemarrage_renvoie_vrai_sans_appliquer(F)
    local G, R = preparer(F)
    local arrets = 0
    R.enregistrer({ id = 'img', volet = 'visuels', redemarrage = true,
                    demarrer = function() end, arreter = function() arrets = arrets + 1 end })
    R.activer('img')
    G.charger()
    assert(G.module_choisir('img', false) == true)
    assert(R.etat('img') == 'actif' and arrets == 0, 'appliqué à chaud')
    assert(G.module_actif('img') == false)
    local relu = F.json.decode(F.fichiers[CHEMIN])
    assert(relu.modules.img == false, 'non enregistré')
end

function T.test_changement_a_chaud_applique(F)
    local G, R = preparer(F)
    R.enregistrer({ id = 'menu', volet = 'interface', demarrer = function() end, arreter = function() end })
    R.activer('menu')
    G.charger()
    G.socle_demarre = function() return true end
    assert(G.module_choisir('menu', false) == false)
    assert(R.etat('menu') == 'inactif')
end

function T.test_changer_langue_sans_redemarrage(F)
    local G = preparer(F)
    G.charger()
    assert(G.ecrire('langue', 'fr') == false)
    assert(F.json.decode(F.fichiers[CHEMIN]).langue == 'fr')
end
function T.test_langue_sans_crochet_suit_le_choix_enregistre(F)
    local G = preparer(F)
    G._getenv = function() return nil end
    G.charger()
    assert(G.langue() == 'en')
    G.ecrire('langue', 'fr')
    assert(G.langue() == 'fr')
end
function T.test_choisir_sans_socle_demarre_n_active_pas(F)
    local G, R = preparer(F)
    R.enregistrer({ id = 'z', volet = 'interface', demarrer = function() end })
    G.charger()
    G.socle_demarre = function() return false end
    G.module_choisir('z', true)
    assert(R.etat('z') == 'inactif')
end
function T.test_ecriture_atomique_passe_par_tmp(F)
    local G = preparer(F)
    local vus = {}
    G._fs = { lire = F.fs.lire, ecrire = function(p, s) vus[#vus+1] = p; return F.fs.ecrire(p, s) end }
    G.charger(); G.ecrire('x', 1)
    assert(vus[#vus] == '/df/dfhack-config/tradfr/reglages.json')
end
function T.test_modules_inconnus_supprimes_du_fichier(F)
    local G = preparer(F)
    F.fichiers[CHEMIN] = F.json.encode({ modules = { connu = false, disparu = true } })
    G.charger()
    G.nettoyer_inconnus({ connu = true })
    local relu = F.json.decode(F.fichiers[CHEMIN])
    assert(relu.modules.disparu == nil, 'ligne du module disparu conservée')
    assert(relu.modules.connu == false)
end
function T.test_rien_a_nettoyer_pas_de_reecriture(F)
    local G = preparer(F)
    local texte = F.json.encode({ modules = { connu = false } })
    F.fichiers[CHEMIN] = texte
    G.charger()
    local ecrit = false
    G._fs = { lire = F.fs.lire, ecrire = function() ecrit = true end }
    G.nettoyer_inconnus({ connu = true })
    assert(not ecrit)
end
return T
