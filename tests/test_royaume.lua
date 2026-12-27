-- Royaume : suivi des relations dans une partie (jeu simulé par la table « acces »).
local T = {}
local function prepare(F, memoire)
    local G = reqscript('tradfr/socle/reglages'); G._fs, G._json = F.fs, F.json; G.charger()
    local M = reqscript('tradfr/modules/contenu/royaume')
    local J = { an = 250, saison = 1000, partie = { t = memoire }, annonces = {}, guerres = {}, missions = {}, attaques = {}, caravanes = {}, accords = {}, prochain = 500,
        civs = {
            [1] = { nom = 'Elfes', etat = 'paix', ennemis = { [2] = true }, allies = {} },
            [2] = { nom = 'Drows', etat = 'paix', ennemis = { [1] = true }, allies = {} } } }
    M.acces = {
        gain = function() return J.gain or 1 end,
        pret = function() return true end,
        monde = function() return { civs = J.civs } end,
        date = function() return J.an, J.saison end,
        missions = function() return J.missions end,
        attaques = function() return J.attaques end, neutre = function(c) return J.neutre == c end,
        caravanes = function() return J.caravanes end,
        declarer = function(id) J.guerres[#J.guerres+1] = id; J.civs[id].etat = 'guerre' end,
        annoncer = function(quoi, civ, sujet) J.annonces[#J.annonces+1] = quoi .. ':' .. civ.nom .. (sujet and ':' .. sujet or '') end,
        hasard = function() return 0 end,
        charge = function() end,
        accords = function(depuis) local r = {}; for _, a in ipairs(J.accords) do if a.id >= depuis then r[#r+1] = a end end; return r, J.prochain end,
    }
    M.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end,
                  garder = function(v) J.partie.t = F.json.encode(v) end }
    M.oublier()
    return M, J
end

function T.test_premier_jour_puis_relecture(F)
    local M, J = prepare(F)
    M.jour()
    assert(M.note(1) == 0 and J.partie.t)
    M.changer(1, 12)
    M.oublier()   -- comme après une sauvegarde rechargée (le JSON rend des clés en texte)
    assert(M.note(1) == 12, tostring(M.note(1)))
end
function T.test_nouvelles_du_monde(F)
    local M, J = prepare(F)
    M.jour()
    J.missions = { { id = 7, sujet = 'alliance', cible = 1 } }; M.jour()
    J.missions = {}; J.accords = { { id = J.prochain, sujet = 'alliance', avec = 1, oui = true } }; J.prochain = J.prochain + 1; J.civs[1].etat = 'alliee'; M.jour()
    J.missions = { { id = 8, sujet = 'commerce', cible = 2 } }; M.jour(); J.missions = {}; M.jour()
    J.civs[2].etat = 'guerre'; M.jour(); J.civs[2].etat = 'paix'; M.jour()
    local l = '|' .. table.concat(J.annonces, '|') .. '|'
    for _, a in ipairs({ 'accepte:Elfes:alliance', 'refuse:Drows:commerce', 'guerre_commencee:Drows', 'paix:Drows' }) do
        local n = select(2, l:gsub('|' .. a .. '%f[|]', '')); assert(n == 1, a .. ' x' .. n .. ' ' .. l)
    end
end
function T.test_guerre_que_nous_declarons(F)
    local M, J = prepare(F)
    M.jour()
    J.missions = { { id = 7, sujet = 'guerre', cible = 1 } }
    M.jour()
    assert(M.note(1) == 0, 'le messager est en route : rien n’est encore arrivé')
    J.missions = {}; J.civs[1].etat = 'guerre'
    M.jour()
    assert(M.note(1) == -100 and M.note(2) == 15)
end
function T.test_guerre_qu_on_nous_declare(F)
    local M, J = prepare(F)
    M.jour()
    J.civs[1].etat = 'guerre'
    M.jour()
    assert(M.note(1) == -100 and M.note(2) == 0, 'pas notre faute : personne d’autre ne nous en veut')
end
function T.test_alliance_et_paix(F)
    local M, J = prepare(F)
    M.jour()
    J.civs[1].etat = 'alliee'; M.jour()
    assert(M.note(1) == 30 and M.note(2) == -25)
    J.civs[2].etat = 'guerre'; M.jour()
    J.civs[2].etat = 'paix'; M.jour()
    assert(M.note(2) == -30)
end
function T.test_caravane_comptee_une_fois(F)
    local M, J = prepare(F)
    M.jour()
    J.caravanes = { { cle = 'a', civ = 1, satisfaite = true, partie = false } }; M.jour()
    assert(M.note(1) == 0)
    J.caravanes[1].partie = true; M.jour(); M.jour()
    assert(M.note(1) == 2)
    J.caravanes = {}; M.jour()
    J.caravanes = { { cle = 'a', civ = 1, satisfaite = false, partie = true } }; M.jour()
    assert(M.note(1) == 2, 'repartie sans rien échanger')
end
function T.test_menace_annoncee_puis_guerre_subie(F)
    local M, J = prepare(F)
    M.jour(); M.changer(2, -80)
    J.saison = 1001; M.jour()
    assert(J.annonces[1] == 'menace:Drows' and #J.guerres == 0)
    J.saison = 1002; M.jour()
    assert(J.annonces[2] == 'guerre:Drows' and J.guerres[1] == 2)
    M.jour()
    assert(M.note(2) == -100 and M.note(1) == 0 and #J.guerres == 1)
end
function T.test_l_annee_passe_une_fois(F)
    local M, J = prepare(F)
    M.jour(); M.changer(1, 20)
    J.an = 251; M.jour(); M.jour()
    assert(M.note(1) == 15)
end
function T.test_peuple_nouveau_et_disparu(F)
    local M, J = prepare(F)
    M.jour()
    J.civs[3] = { nom = 'Nains', etat = 'alliee', ennemis = {}, allies = {} }; J.civs[1] = nil
    M.jour()
    assert(M.note(3) == 60)
end
function T.test_memoire_abimee(F)
    local M = prepare(F, '{["notes"]="n importe quoi"}')
    M.jour()
    assert(M.note(1) == 0)
end
function T.test_apercu_ne_change_rien(F)
    local M, J = prepare(F)
    M.jour()
    local avant = J.partie.t
    local e = M.apercu('alliance', 1)
    assert(#e == 2 and e[1].apres == 30 and M.note(1) == 0 and J.partie.t == avant)
end
function T.test_hors_fort(F)
    local M, J = prepare(F)
    M.acces.pret = function() return false end
    M.jour()
    assert(J.partie.t == nil)
end

function T.test_reponses_des_emissaires(F)
    local M, J = prepare(F)
    J.accords = { { id = 3, sujet = 'contact', avec = 1, oui = true } }
    M.jour()
    assert(M.note(1) == 0, 'les vieux accords du monde ne comptent pas')
    J.accords = { { id = 500, sujet = 'contact', avec = 1, oui = true }, { id = 501, sujet = 'contact', avec = 2, oui = false }, { id = 502, sujet = 'guerre', avec = 2, oui = true } }
    J.prochain = 503; M.jour(); M.jour()
    assert(M.note(1) == 10 and M.note(2) == 0)
    local r = M.reponse(2)
    assert(r.sujet == 'guerre' and M.reponse(1).oui == true)
    M.oublier(); assert(M.reponse(1).sujet == 'contact')
end
function T.test_raisons_gardees(F)
    local M, J = prepare(F)
    M.jour()
    J.missions = { { id = 7, sujet = 'guerre', cible = 1 } }; J.civs[1].etat = 'guerre'; M.jour()
    J.caravanes = { { cle = 'b', civ = 2, satisfaite = true, partie = true } }; M.jour()
    M.oublier()
    local h = M.historique(2)
    assert(#h == 2 and h[1].motif == 'caravane' and h[1].de == 2 and h[1].an == 250, 'la plus récente en premier')
    assert(h[2].motif == 'guerre_ennemi' and h[2].avec == 1 and h[2].de == 15)
    assert(M.historique(1)[1].motif == 'guerre_cible' and M.historique(1)[1].de == -100)
    for an = 251, 262 do J.an = an; J.caravanes = {}; M.jour(); J.caravanes = { { cle = 'b', civ = 2, satisfaite = true, partie = true } }; M.jour() end
    assert(#M.historique(2) == 5, 'on n’en garde que cinq')
end
function T.test_retour_sans_accord(F)
    local M, J = prepare(F)
    M.jour()
    J.missions = { { id = 7, sujet = 'contact', cible = 2 }, { id = 8, sujet = 'commerce', cible = 1 } }; M.jour()
    assert(M.reponse(2) == nil, 'encore en route')
    J.accords = { { id = 500, sujet = 'commerce', avec = 1, oui = true } }; J.prochain = 501; M.jour()
    M.oublier(); J.missions = {}; M.jour()
    assert(M.reponse(2).oui == false and M.reponse(2).sujet == 'contact' and M.note(2) == 0)
    assert(M.reponse(1).oui == true and M.note(1) == 5, 'l’accord reste, compté une fois')
end
function T.test_ville_attaquee_vaut_une_guerre(F)
    local M, J = prepare(F)
    M.jour()
    J.attaques = { { id = 30, cible = 1 } }; M.jour()
    assert(M.note(1) == 0, 'en route')
    J.civs[1].etat = 'guerre'; M.jour()
    assert(M.note(1) == -100 and M.note(2) == 15 and M.historique(1)[1].motif == 'guerre_cible')
    J.civs[1].etat = 'paix'; M.jour(); M.oublier(); M.jour()   -- l'expédition reste dans la ville : elle ne compte plus
    M.changer(2, 0); J.civs[1].etat = 'guerre'; M.jour()
    assert(M.note(2) == 0, 'cette fois, ce sont eux')
end
function T.test_ville_attaquee_et_guerre_le_meme_jour(F)
    local M, J = prepare(F)
    M.jour()
    J.attaques = { { id = 30, cible = 1 } }; J.civs[1].etat = 'guerre'; M.jour()
    assert(M.note(2) == 15)
end
function T.test_attaque_annulee(F)
    local M, J = prepare(F)
    M.jour()
    J.attaques = { { id = 30, cible = 1 } }; M.jour(); J.attaques = {}; M.jour()
    J.civs[1].etat = 'guerre'; M.jour()
    assert(M.note(2) == 0, 'ce sont eux qui déclarent la guerre')
end
local function fort(natif)
    local function liste() return { insert = function(l, _, v) table.insert(l, v) end, erase = function(l, i) table.remove(l, i) end } end
    local g = { id = 1145, positions = { own = {
            { id = 0, code = 'CHEF', responsibilities = { LAW_MAKING = true, DELIVER_MESSAGES = false } },
            { id = 1, code = 'PRETRE', responsibilities = { LAW_MAKING = false, DELIVER_MESSAGES = natif or false } },
            { id = 2, code = 'GARDE', responsibilities = { LAW_MAKING = false, DELIVER_MESSAGES = false } } },
        assignments = { { position_id = 0, histfig = 10 }, { position_id = 1, histfig = 11 }, { position_id = 2, histfig = -1 } } },
        assignments_by_type = { DELIVER_MESSAGES = liste() } }
    return g, g.assignments_by_type.DELIVER_MESSAGES, g.positions.own
end
function T.test_charge_de_messager(F)
    local M = prepare(F)
    local g, inscrits, postes = fort()
    M.donner_charge(g); M.donner_charge(g)
    assert(#inscrits == 1 and inscrits[1].histfig == 11, 'une seule inscription, jamais le chef ni un poste vide')
    assert(postes[2].responsibilities.DELIVER_MESSAGES and not postes[1].responsibilities.DELIVER_MESSAGES)
    g.positions.assignments[3].histfig = 12
    M.jour(); M.oublier()   -- partie sauvée puis rechargée
    g.positions.assignments[1].histfig, g.positions.assignments[3].histfig = 10, 12
    M.donner_charge(g)
    assert(#inscrits == 2, 'le nouveau titulaire est inscrit même après un rechargement')
    M.retirer_charge(g)
    assert(#inscrits == 0 and not postes[2].responsibilities.DELIVER_MESSAGES and not postes[3].responsibilities.DELIVER_MESSAGES)
end
function T.test_charge_deja_prevue_par_le_peuple(F)
    local M = prepare(F)
    local g, inscrits, postes = fort(true)
    g.positions.assignments[3].histfig = 12
    assert(M.donner_charge(g), 'on sait qu\'il faut nommer le messager du peuple')
    assert(#inscrits == 0 and not postes[3].responsibilities.DELIVER_MESSAGES, 'les nains ont leur messager : on ne touche à rien')
end
return T
