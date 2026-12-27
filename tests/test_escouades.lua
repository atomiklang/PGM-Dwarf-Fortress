-- Escouades : souris, boutons, touches et ordres, avec un faux jeu.
local T = {}
local function p(x, y, z) return { x = x, y = y, z = z or 5 } end
local function prepare()
    local E = reqscript('tradfr/modules/interface/escouades')
    local R = reqscript('tradfr/socle/registre')
    local jeu = { donnes = {}, liberes = {}, bas = false, maj = false, px = 500, py = 500, col = 100, lig = 40, pos = p(20, 20),
        rejoues = 0, centres = {}, temps = 0, cible = nil, ennemis = {}, camera = {}, vitesse = 1, rappels = {}, rondes = {}, routes = {}, libre = function() return true end }
    jeu.liste = {
        { id = 7, nom = 'Haches', total = 10, soldats = { { id = 1, pos = p(10, 10) }, { id = 2, pos = p(12, 10) } } },
        { id = 9, nom = 'Garde', total = 10, soldats = { { id = 3, pos = p(30, 10) } } },
    }
    E._api = {
        escouades = function() return jeu.liste end,
        souris = function() return { px = jeu.px, py = jeu.py, col = jeu.col, lig = jeu.lig, pos = jeu.pos, bas = jeu.bas } end,
        ecran = function() return 240, 80 end,
        majuscule = function() return jeu.maj end,
        rejouer = function() jeu.rejoues = jeu.rejoues + 1; assert(E.clic({ _MOUSE_L = true }) == false, 'le clic rejoué doit passer') end,
        centrer = function(q) jeu.centres[#jeu.centres + 1] = q end,
        cible_sous = function() return jeu.cible end,
        libre = function(c) return jeu.libre(c) end,
        donner = function(l) for _, o in ipairs(l) do jeu.donnes[#jeu.donnes + 1] = o end end,
        liberer = function(ids) jeu.liberes = ids end,
        temps = function() return jeu.temps end,
        ennemis = function() return jeu.ennemis end,
        lettres_camera = function() return jeu.camera end,
        controle = function() return jeu.ctrl end,
        lire = function() return jeu.memoire end,
        garder = function(m) jeu.memoire = m end,
        repli_par_defaut = function() return jeu.caserne end,
        facteur = function() return jeu.vitesse end,
        vitesse = function(f) jeu.vitesse = f end,
        position = function(id) for _, e in ipairs(jeu.liste) do for _, x in ipairs(e.soldats) do if x.id == id then return x.pos end end end end,
        cible_visible = function(id) for _, e in ipairs(jeu.ennemis) do if e.id == id then return e.pos end end end,
        cadre_fin = function(a, b) return a.x, a.y, b.x, b.y end,
        patrouiller = function(ids, pts) jeu.rondes[#jeu.rondes + 1] = { ids = ids, points = pts } end,
        points_de = function(id) return jeu.routes[id] end,
        rappeler = function(id, c) jeu.rappels[#jeu.rappels + 1] = id end,
    }
    R.activer('escouades')
    return E, jeu, R
end
local function choisis(E) local l = E.choisis(); table.sort(l); return table.concat(l, ',') end
local function clic_gauche(E, jeu)
    jeu.bas = true; local pris = E.clic({ _MOUSE_L = true }); E.suivre(); jeu.bas = false; E.suivre(); return pris
end
function T.test_clic_simple_rendu_au_jeu()
    local E, jeu = prepare()
    assert(clic_gauche(E, jeu) == true and jeu.rejoues == 0, 'trop tôt : DFHack ignore encore le bouton gauche')
    E.suivre(); assert(jeu.rejoues == 1 and choisis(E) == ''); E.suivre(); assert(jeu.rejoues == 1)
end
function T.test_cadre_ne_prend_que_les_soldats_dedans()
    local E, jeu = prepare()
    jeu.pos = p(9, 9); jeu.bas = true; assert(E.clic({ _MOUSE_L = true }))
    jeu.px, jeu.py, jeu.pos = 700, 600, p(15, 12); E.suivre(); jeu.bas = false; E.suivre()
    assert(choisis(E) == '1,2' and jeu.rejoues == 0, choisis(E))
end
function T.test_cadre_vide_deselectionne_sauf_majuscule()
    local E, jeu = prepare()
    local function vide() jeu.px, jeu.pos = 500, p(50, 50); jeu.bas = true; E.clic({ _MOUSE_L = true }); jeu.px, jeu.pos = 800, p(60, 60); E.suivre(); jeu.bas = false; E.suivre() end
    E.clic({ _STRING = 49 }); jeu.maj = true; vide(); assert(choisis(E) == '1,2')
    jeu.maj = false; vide(); assert(choisis(E) == '')
end
function T.test_chiffre_choisit_l_escouade()
    local E, jeu = prepare()
    assert(E.clic({ _STRING = 38 }) == true and choisis(E) == '1,2')
    assert(E.clic({ _STRING = 50 }) == true and choisis(E) == '3')
    assert(E.clic({ _STRING = 53 }) == false and choisis(E) == '3', 'escouade 5 absente : touche rendue au jeu')
end
function T.test_bouton_choisit_et_double_clic_centre()
    local E, jeu = prepare()
    local b = E.boutons()[2]; jeu.col, jeu.lig = b.x1 + 1, b.y1 + 1
    assert(clic_gauche(E, jeu) and choisis(E) == '3' and #jeu.centres == 0 and jeu.rejoues == 0)
    jeu.temps = 200; clic_gauche(E, jeu); assert(#jeu.centres == 1 and jeu.centres[1].x == 30)
    b = E.boutons()[1]; jeu.lig = b.y1 + 1; jeu.maj = true; clic_gauche(E, jeu); assert(choisis(E) == '1,2,3')
end
function T.test_clic_droit_sol_envoie_sur_cases_differentes()
    local E, jeu = prepare(); E.clic({ _STRING = 49 })
    assert(E.clic({ _MOUSE_R = true }) == true and #jeu.donnes == 2)
    local a, b = jeu.donnes[1], jeu.donnes[2]
    assert(a.quoi == 'aller' and b.quoi == 'aller' and (a.pos.x ~= b.pos.x or a.pos.y ~= b.pos.y))
    assert(choisis(E) == '1,2', 'la sélection reste')
end
function T.test_clic_droit_ennemi_attaque()
    local E, jeu = prepare(); E.clic({ _STRING = 49 }); jeu.cible = { id = 77, nom = 'Ours' }
    E.clic({ _MOUSE_R = true })
    assert(#jeu.donnes == 2 and jeu.donnes[1].quoi == 'tuer' and jeu.donnes[2].cible.id == 77)
end
function T.test_sans_selection_rien_n_est_pris()
    local E, jeu = prepare()
    assert(E.clic({ _MOUSE_R = true }) == false and E.clic({ _STRING = 102 }) == false and E.clic({ LEAVESCREEN = true }) == false)
end
function T.test_lieu_inaccessible_aucun_ordre()
    local E, jeu = prepare(); E.clic({ _STRING = 49 }); jeu.libre = function() return false end
    assert(E.clic({ _MOUSE_R = true }) == true and #jeu.donnes == 0 and E.message() ~= nil)
end
function T.test_fin_de_service_et_echap()
    local E, jeu = prepare(); E.clic({ _STRING = 49 })
    assert(E.clic({ _STRING = 102 }) == true and #jeu.liberes == 2 and choisis(E) == '1,2')
    assert(E.clic({ LEAVESCREEN = true }) == true and choisis(E) == '')
end
function T.test_interface_du_jeu_jamais_prise()
    local E, jeu = prepare(); E.clic({ _STRING = 49 })
    for _, c in ipairs({ { 230, 10 }, { 238, 40 }, { 100, 77 }, { 100, 1 }, { 1, 40 } }) do
        jeu.col, jeu.lig = c[1], c[2]
        assert(E.clic({ _MOUSE_L = true }) == false and E.clic({ _MOUSE_R = true }) == false, c[1] .. ',' .. c[2])
    end
end
function T.test_soldat_mort_ou_escouade_dissoute_sort()
    local E, jeu = prepare(); E.clic({ _STRING = 49 })
    table.remove(jeu.liste[1].soldats, 1); E.suivre(true); assert(choisis(E) == '2')
    table.remove(jeu.liste, 1); E.suivre(true); assert(choisis(E) == '')
end
function T.test_sans_escouade_souris_intacte()
    local E, jeu = prepare(); jeu.liste = {}; E.suivre(true)
    assert(E.clic({ _MOUSE_L = true }) == false and #E.boutons() == 0)
end
function T.test_nom_absent_remplace()
    local E = prepare()
    assert(E.nom_affiche({ nom = '' }, 3):find('3') and E.nom_affiche({ nom = 'Haches' }, 3) == 'Haches')
end
function T.test_arret_et_changement_de_monde_oublient()
    local E, jeu, R = prepare(); E.clic({ _STRING = 49 }); R.desactiver('escouades'); assert(choisis(E) == '' and #jeu.liberes == 0)
end
local function ours() return { id = 77, nom = 'Ours', titre = 'Bear', pos = p(40, 10) } end
local function loup() return { id = 78, nom = 'Loup', titre = 'Wolf', pos = p(14, 10) } end
local function appuie(E, lettre) return E.clic({ _STRING = lettre:byte() }) end
function T.test_ennemi_suivant_centre_et_marque()
    local E, jeu = prepare(); jeu.ennemis = { ours(), loup() }; E.suivre(true); appuie(E, '1')
    assert(appuie(E, 'e') and jeu.centres[1].x == 14 and E.marque().id == 78)
    appuie(E, 'e'); assert(jeu.centres[2].x == 40 and E.marque().id == 77 and #jeu.donnes == 0)
end
function T.test_escouade_puis_a_attaque_le_plus_proche()
    local E, jeu = prepare(); jeu.ennemis = { ours(), loup() }; E.suivre(true); appuie(E, '1')
    assert(appuie(E, 'a') and #jeu.donnes == 2 and jeu.donnes[1].cibles[1].id == 78 and #jeu.donnes[1].cibles == 1)
end
function T.test_attaquer_la_cible_montree_puis_tous()
    local E, jeu = prepare(); jeu.ennemis = { ours(), loup() }; E.suivre(true); appuie(E, '1')
    appuie(E, 'e'); appuie(E, 'e'); appuie(E, 'a'); assert(jeu.donnes[1].cibles[1].id == 77)
    jeu.donnes = {}; appuie(E, 'A'); assert(#jeu.donnes == 2 and #jeu.donnes[1].cibles == 2)
end
function T.test_cible_disparue_oubliee()
    local E, jeu = prepare(); jeu.ennemis = { ours() }; E.suivre(true); appuie(E, '1'); appuie(E, 'e')
    jeu.ennemis = {}; E.suivre(true); assert(E.marque() == nil)
    appuie(E, 'a'); assert(#jeu.donnes == 0 and E.message())
end
function T.test_tenir_puis_rappel_et_oubli()
    local E, jeu = prepare(); appuie(E, '1'); appuie(E, 't')
    assert(#jeu.donnes == 2 and jeu.donnes[1].quoi == 'aller' and jeu.donnes[1].pos.x == 10 and jeu.donnes[2].pos.x == 12)
    E.surveiller(); assert(#jeu.rappels == 0, 'à sa place : pas de rappel')
    local s = jeu.liste[1].soldats[1]; s.ordre, s.but = 'MOVE', p(10, 10)
    jeu.liste[1].soldats[1].pos = p(13, 10); E.surveiller(); assert(#jeu.rappels == 1 and jeu.rappels[1] == 1)
    s.but = p(50, 50); E.surveiller(); assert(#jeu.rappels == 1, 'autre ordre donné par le menu du jeu : on le laisse')
    s.but = p(10, 10)
    appuie(E, 'f'); E.surveiller(); assert(#jeu.rappels == 1, 'libéré : plus de rappel')
end
function T.test_repli_au_point_choisi_sinon_caserne_sinon_message()
    local E, jeu = prepare(); appuie(E, '1'); appuie(E, 'r'); assert(#jeu.donnes == 0 and E.message())
    jeu.caserne = p(60, 60); appuie(E, 'r'); assert(jeu.donnes[1].pos.x == 60)
    jeu.donnes = {}; jeu.pos = p(70, 70); appuie(E, 'R'); assert(#jeu.donnes == 0 and jeu.memoire.repli.x == 70)
    appuie(E, 'r'); assert(jeu.donnes[1].pos.x == 70)
end
function T.test_ctrl_ou_alt_laisse_au_jeu()
    local E, jeu = prepare(); appuie(E, '1'); jeu.ctrl = true
    assert(appuie(E, 'f') == false and appuie(E, 't') == false and appuie(E, '2') == false)
end
function T.test_boutons_de_la_barre_et_vitesse()
    local E, jeu = prepare(); appuie(E, '1')
    local par = {}; for _, b in ipairs(E.barre()) do par[b.cle] = b end
    jeu.col, jeu.lig = par['x0,25'].x1 + 1, par['x0,25'].y; assert(E.clic({ _MOUSE_L = true }) and jeu.vitesse == 0.25)
    jeu.col = par.tenir.x1; assert(E.clic({ _MOUSE_L = true }) and #jeu.donnes == 2)
    assert(E.clic({ _MOUSE_R = true }) == true and #jeu.donnes == 2, 'clic droit sur la barre : aucun ordre')
end
function T.test_bouton_ennemis_sans_soldat_choisi()
    local E, jeu = prepare(); assert(E.bouton_ennemis() == nil)
    jeu.ennemis = { ours() }; E.suivre(true); local b = E.bouton_ennemis(); jeu.col, jeu.lig = b.x1 + 1, b.y1 + 1
    assert(E.clic({ _MOUSE_L = true }) and jeu.centres[1].x == 40)
end
function T.test_etat_en_route_puis_en_place()
    local E = prepare()
    local e = { soldats = { { id = 1, pos = p(10, 10), ordre = 'MOVE', but = p(30, 10) } } }
    assert(E.etat_de(e) == 'en route' or E.etat_de(e) == 'on the way')
    e.soldats[1].pos = p(28, 10); assert(E.etat_de(e) == 'en place' or E.etat_de(e) == 'posted')
end
local function clique(E, jeu, x, y, droit) jeu.pos = p(x, y); return E.clic(droit and { _MOUSE_R = true } or { _MOUSE_L = true }) end
function T.test_patrouille_points_retrait_validation()
    local E, jeu = prepare(); appuie(E, '1'); assert(appuie(E, 'p') and #E.trace() == 0)
    clique(E, jeu, 20, 20); clique(E, jeu, 30, 20); clique(E, jeu, 30, 30); assert(#E.trace() == 3)
    assert(clique(E, jeu, 1, 1, true) and #E.trace() == 2 and #jeu.donnes == 0, 'clic droit : retire, ne commande pas')
    assert(E.clic({ SELECT = true }) and E.trace() == nil and #jeu.rondes == 1)
    local r = jeu.rondes[1]; assert(#r.ids == 2 and #r.points == 2 and r.points[2].x == 30 and r.points[2].y == 20)
end
function T.test_patrouille_un_seul_point_refusee_et_echap()
    local E, jeu = prepare(); appuie(E, '1'); appuie(E, 'p'); clique(E, jeu, 20, 20); clique(E, jeu, 20, 20)
    assert(#E.trace() == 1, 'même case deux fois : un seul point')
    E.clic({ SELECT = true }); assert(#jeu.rondes == 0 and #E.trace() == 1 and E.message())
    assert(E.clic({ LEAVESCREEN = true }) and E.trace() == nil and #E.choisis() == 2, 'Échap annule le tracé, garde les soldats')
    assert(E.clic({ SELECT = true }) == false, 'hors tracé, Entrée reste au jeu')
end
function T.test_patrouille_clic_droit_sans_point_quitte()
    local E, jeu = prepare(); appuie(E, '1'); appuie(E, 'p'); assert(clique(E, jeu, 5, 5, true) and E.trace() == nil and #jeu.donnes == 0)
end
function T.test_patrouille_point_inaccessible()
    local E, jeu = prepare(); appuie(E, '1'); appuie(E, 'p'); jeu.libre = function() return false end
    clique(E, jeu, 20, 20); assert(#E.trace() == 0 and E.message())
end
function T.test_patrouille_boutons_et_fin_de_tenir()
    local E, jeu = prepare(); appuie(E, '1'); appuie(E, 't'); appuie(E, 'p')
    clique(E, jeu, 20, 20); clique(E, jeu, 30, 20)
    local par = {}; for _, b in ipairs(E.barre()) do par[b.cle] = b end
    assert(par.valider and par.retirer and par.annuler and not par.attaquer)
    jeu.col, jeu.lig = par.valider.x1, par.valider.y; E.clic({ _MOUSE_L = true })
    assert(#jeu.rondes == 1 and next(jeu.memoire.tenus) == nil)
end
function T.test_autre_ordre_ou_autre_escouade_abandonne_le_trace()
    local E, jeu = prepare(); appuie(E, '1'); appuie(E, 'p'); appuie(E, '2'); assert(E.trace() == nil)
    appuie(E, 'p'); appuie(E, 'f'); assert(E.trace() == nil)
end
function T.test_marques_pour_le_plugin()
    local E, jeu = prepare(); jeu.liste[1].soldats[1].but, jeu.liste[1].soldats[1].ordre = p(30, 10), 'MOVE'
    jeu.liste[1].soldats[2].ordre, jeu.liste[1].soldats[2].route = 'PATROL_ROUTE', 4
    jeu.routes[4] = { p(1, 1), p(9, 1), p(9, 9) }
    E.suivre(true); appuie(E, '1')
    local t = E.marques(5); local n = {}
    for l in t:gmatch('[^\n]+') do n[l:sub(1, 1)] = (n[l:sub(1, 1)] or 0) + 1 end
    assert(n.C == 2, 'un cercle par soldat choisi')
    assert(n.L == 4, 'trajet du soldat + 3 côtés de la patrouille fermée : ' .. tostring(n.L))
    assert(E.marques(6) == '', 'autre étage : rien')
    E._api.cadre_fin = function() return 1.5, 2, 3.25, 4 end
    jeu.bas = true; E.clic({ _MOUSE_L = true }); jeu.px = 900; E.suivre()
    assert(E.marques(5):find('R 1500 2000 3250 4000', 1, true), E.marques(5))
end
return T
