-- Royaume : le calcul des relations, sans le jeu. L'aperçu et l'effet réel sortent de la même fonction.
local T = {}
local function L() return reqscript('tradfr/modules/contenu/royaume-logique') end
-- 1 elfes (ennemis des 2, alliés des 3), 2 drows, 3 nains, 4 halfelins (sans lien)
local function monde()
    return { civs = {
        [1] = { etat = 'paix', ennemis = { [2] = true }, allies = { [3] = true } },
        [2] = { etat = 'paix', ennemis = { [1] = true }, allies = {} },
        [3] = { etat = 'paix', ennemis = {}, allies = { [1] = true } },
        [4] = { etat = 'paix', ennemis = {}, allies = {} },
    } }
end
local function par_id(l) local t = {}; for _, e in ipairs(l) do t[e.id] = e end; return t end

function T.test_depart()
    local M = L()
    assert(M.depart({ etat = 'guerre' }) == -100 and M.depart({ etat = 'alliee' }) == 60 and M.depart({ etat = 'paix' }) == 0)
    assert(M.depart({ etat = 'paix', guerres_passees = 2 }) == -20 and M.depart({ etat = 'paix', guerres_passees = 9 }) == -30)
    assert(M.depart({ etat = 'paix', commerce = true }) == 10)
end
function T.test_alliance()
    local M = L()
    local e = M.effets(monde(), { [1] = 35, [2] = -40, [3] = 0, [4] = 7 }, 'alliance', 1)
    assert(#e == 3 and e[1].id == 1, 'la cible en premier')
    local p = par_id(e)
    assert(p[1].avant == 35 and p[1].apres == 65 and p[3].apres == 10 and p[2].apres == -65)
    assert(p[2].risque and not p[1].risque and not p[3].risque and p[4] == nil)
    assert(p[2].raison == 'ennemi' and p[3].raison == 'allie' and p[1].raison == 'cible')
end
function T.test_guerre()
    local M = L()
    local p = par_id(M.effets(monde(), { [1] = 20, [2] = 0, [3] = 10 }, 'guerre', 1))
    assert(p[1].apres == -100 and p[3].apres == -30 and p[2].apres == 15)
    assert(not p[1].risque, 'déjà en guerre : plus de menace à annoncer')
end
function T.test_bornes_et_appliquer_egale_apercu()
    local M = L()
    local notes = { [1] = 90, [2] = -90, [3] = 95 }
    local e = M.effets(monde(), notes, 'alliance', 1)
    local p = par_id(e)
    assert(p[1].apres == 100 and p[2].apres == -100 and p[3].apres == 100)
    assert(notes[1] == 90, 'un aperçu ne change rien')
    M.appliquer(notes, e)
    assert(notes[1] == 100 and notes[2] == -100 and notes[3] == 100)
end
function T.test_paix_et_commerce()
    local M = L()
    local m = monde(); m.civs[2].etat = 'guerre'
    local p = par_id(M.effets(m, { [2] = -100 }, 'paix', 2))
    assert(p[2].apres == -30 and p[1] == nil)
    assert(par_id(M.effets(monde(), {}, 'contact', 4))[4].apres == 10)
    assert(par_id(M.effets(monde(), {}, 'commerce', 4))[4].apres == 5)
end
function T.test_caravanes_plafonnees_par_an()
    local M = L()
    local notes, compte = { [1] = 0 }, {}
    for _ = 1, 8 do M.caravane(notes, compte, 1, 250) end
    assert(notes[1] == 10, notes[1])
    M.caravane(notes, compte, 1, 251)
    assert(notes[1] == 12)
end
function T.test_le_temps_ramene_vers_zero()
    local M = L()
    local m = monde(); m.civs[4].etat = 'guerre'
    local notes = { [1] = 12, [2] = -3, [3] = 0, [4] = -100 }
    M.annee(m, notes)
    assert(notes[1] == 7 and notes[2] == 0 and notes[3] == 0 and notes[4] == -100)
end
local function sur() return 0 end
function T.test_menace_puis_guerre()
    local M = L()
    local m, notes, s = monde(), { [2] = -61, [1] = 0 }, {}
    local e = M.saison(m, notes, s, 10, sur)
    assert(#e == 1 and e[1].quoi == 'menace' and e[1].id == 2)
    assert(#M.saison(m, notes, s, 10, sur) == 0, 'pas deux fois dans la même saison')
    e = M.saison(m, notes, s, 11, sur)
    assert(#e == 1 and e[1].quoi == 'guerre' and e[1].id == 2)
end
function T.test_menace_evitee()
    local M = L()
    local m, notes, s = monde(), { [2] = -70 }, {}
    M.saison(m, notes, s, 10, sur)
    notes[2] = -50
    local e = M.saison(m, notes, s, 11, sur)
    assert(#e == 1 and e[1].quoi == 'apaise' and #M.saison(m, notes, s, 12, sur) == 0)
end
function T.test_une_seule_guerre_par_an_et_une_seule_menace()
    local M = L()
    local m, notes, s = monde(), { [2] = -90, [3] = -80 }, {}
    local e = M.saison(m, notes, s, 10, sur)
    assert(#e == 1 and e[1].id == 2, 'le plus fâché d’abord')
    M.saison(m, notes, s, 11, sur); m.civs[2].etat = 'guerre'
    assert(#M.saison(m, notes, s, 12, sur) == 0 and #M.saison(m, notes, s, 14, sur) == 0)
    e = M.saison(m, notes, s, 15, sur)
    assert(#e == 1 and e[1].quoi == 'menace' and e[1].id == 3)
end
function T.test_seuil_exact_et_hasard()
    local M = L()
    assert(#M.saison(monde(), { [2] = -60 }, {}, 10, sur) == 0, '-60 pile : pas encore')
    assert(#M.saison(monde(), { [2] = -90 }, {}, 10, function() return 0.9 end) == 0)
end
function T.test_menace_abandonnee_si_deja_en_guerre()
    local M = L()
    local m, notes, s = monde(), { [2] = -90 }, {}
    M.saison(m, notes, s, 10, sur); m.civs[2].etat = 'guerre'
    assert(#M.saison(m, notes, s, 11, sur) == 0 and s.menace == nil)
end
function T.test_les_annees_de_jeu_sautees()
    local M = L()
    local m, notes, s = monde(), { [2] = -90 }, {}
    M.saison(m, notes, s, 10, sur)
    assert(M.saison(m, notes, s, 40, sur)[1].quoi == 'menace', 'fort abandonné longtemps : on prévient de nouveau')
end
return T
