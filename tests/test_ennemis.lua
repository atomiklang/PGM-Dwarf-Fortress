-- Ennemis plus malins : niveaux posés sur les réglages de difficulté du jeu, valeurs de la partie toujours retrouvées.
local T = {}
local function jeu()
    local morts = { [0] = 0, 0, 0, 0, 5, 6, 8, 10, 20, 100 }
    return { invader_dig_speed = 50, invader_deconstruct_speed = 50, invader_construct_speed = 50,
        invader_dig_path_weight_horizontal = 50, invader_dig_path_weight_vertical = 1000, invader_deconstruct_path_weight = 20,
        invader_death_path_weight = morts, invasion_unit_cap = 140, siege_frequency = 25,
        flags = { no_digging_invaders = true } }
end
local function prepare(F, o)
    o = o or {}
    local G = reqscript('tradfr/socle/reglages'); G._fs, G._json = F.fs, F.json; G.charger()
    local R = reqscript('tradfr/socle/registre')
    local M = reqscript('tradfr/modules/contenu/ennemis')
    local d, partie = jeu(), {}
    M.difficulte = function() if o.hors_fort then return nil end; return d end
    M.pack_full = function() return o.full or false end
    -- la mémoire passe par du texte, comme dans la sauvegarde du jeu
    M.memoire = { lire = function() return partie.t and F.json.decode(partie.t) or nil end,
                  garder = function(v) partie.t = F.json.encode(v) end }
    return M, d, G, R, partie
end
local function morts(d) local t = {}; for i = 0, 9 do t[#t+1] = d.invader_death_path_weight[i] end; return table.concat(t, ',') end

function T.test_normal_ne_touche_a_rien(F)
    local M, d, _, _, partie = prepare(F)
    M.appliquer()
    assert(M.niveau() == 1 and d.invader_dig_speed == 50 and morts(d) == '0,0,0,0,5,6,8,10,20,100' and partie.t == nil)
end
function T.test_ruse_et_impitoyable(F)
    local M, d = prepare(F)
    M.choisir(2)
    assert(d.invader_dig_speed == 100 and d.invader_deconstruct_speed == 100 and d.invader_construct_speed == 100)
    assert(d.invader_dig_path_weight_horizontal == 25 and d.invader_deconstruct_path_weight == 10)
    assert(morts(d) == '0,2,4,6,8,10,15,20,50,100', morts(d))
    M.choisir(3)
    assert(d.invader_dig_speed == 200 and d.invader_dig_path_weight_horizontal == 10 and d.invader_deconstruct_path_weight == 5)
    assert(morts(d) == '5,10,15,20,30,40,50,60,80,100', morts(d))
end
function T.test_impitoyable_vers_ruse_puis_normal(F)
    local M, d = prepare(F)
    M.choisir(3); M.choisir(2)
    assert(d.invader_dig_speed == 100 and d.invader_dig_path_weight_horizontal == 25)
    M.choisir(1)
    assert(d.invader_dig_speed == 50 and d.invader_deconstruct_path_weight == 20 and morts(d) == '0,0,0,0,5,6,8,10,20,100')
end
function T.test_jamais_plus_doux_que_la_partie(F)
    local M, d = prepare(F)
    d.invader_dig_speed = 300; d.invader_dig_path_weight_horizontal = 5; d.invader_death_path_weight[0] = 50
    M.choisir(2)
    assert(d.invader_dig_speed == 300 and d.invader_dig_path_weight_horizontal == 5 and d.invader_death_path_weight[0] == 50)
end
function T.test_retour_a_normal_apres_rechargement(F)
    local M, d = prepare(F)
    d.invader_dig_speed = 70
    M.choisir(3); M.appliquer(); M.appliquer()   -- parties rechargées : le jeu a gardé 200 dans la sauvegarde
    assert(d.invader_dig_speed == 200)
    M.choisir(1)
    assert(d.invader_dig_speed == 70, d.invader_dig_speed)
end
function T.test_valeur_changee_par_le_joueur_devient_l_origine(F)
    local M, d = prepare(F)
    M.choisir(2); d.invader_dig_speed = 60
    M.choisir(1)
    assert(d.invader_dig_speed == 60 and d.invader_construct_speed == 50)
    M.choisir(2); d.invader_dig_speed = 500; M.appliquer()
    assert(d.invader_dig_speed == 500)
    M.choisir(1)
    assert(d.invader_dig_speed == 500)
end
function T.test_interdictions_nombre_et_frequence_intacts(F)
    local M, d = prepare(F)
    M.choisir(3)
    assert(d.flags.no_digging_invaders == true and d.invasion_unit_cap == 140 and d.siege_frequency == 25 and d.invader_dig_path_weight_vertical == 1000)
end
function T.test_depart_selon_le_pack_puis_choix_garde(F)
    local M, d, G = prepare(F, { full = true })
    M.appliquer()
    assert(M.niveau() == 2 and d.invader_dig_speed == 100)
    M.suivant(); assert(M.niveau() == 3)
    M.suivant(); assert(M.niveau() == 1 and d.invader_dig_speed == 50)
    G.charger(); assert(M.niveau() == 1, 'choix non gardé')
    G.ecrire('ennemis', 9); assert(M.niveau() == 2, 'valeur absurde : départ du pack')
end
function T.test_hors_forteresse_rien(F)
    local M = prepare(F, { hors_fort = true })
    M.appliquer(); M.choisir(2); M.arreter()
    assert(M.niveau() == 2)
end
function T.test_module_coupe_remet_les_valeurs(F)
    local M, d, _, R = prepare(F, { full = true })
    R.activer('ennemis'); assert(d.invader_dig_speed == 100)
    R.desactiver('ennemis'); assert(d.invader_dig_speed == 50 and R.etat('ennemis') == 'inactif')
end
function T.test_module_coupe_reste_coupe_au_changement(F)
    local M, d, _, R = prepare(F)
    R.activer('ennemis'); R.desactiver('ennemis')
    assert(#M.lignes_options() == 0)
end
function T.test_memoire_du_monde_partagee_entre_forts(F)
    prepare(F)
    local M = reqscript('tradfr/modules/contenu/ennemis')
    local monde = {}
    dfhack.persistent = { getWorldData = function(k) return monde[k] end, saveWorldData = function(k, v) monde[k] = v end }
    M.memoire = M.memoire_du_monde
    local a = jeu(); M.difficulte = function() return a end
    M.choisir(3)
    local b = jeu(); for k, v in pairs(a) do b[k] = v end   -- nouveau fort qui hérite des valeurs posées
    M.difficulte = function() return b end
    M.choisir(1)
    assert(b.invader_dig_speed == 50, 'valeurs PGM prises pour celles de la partie')
end
return T
