-- Université : la vie des cinq places dans un fort simulé.
local T = {}
local function fort(o)
    local M = reqscript('tradfr/modules/contenu/universite')
    local m = { t = 1200 * 10, bats = { [7] = { x = 100, y = 50, z = 3 } }, dits = {}, garde = nil, gens = {}, alerte = false }
    for i = 1, 7 do m.gens[i] = { nom = 'Nain ' .. i, disponible = true, x = 0, y = 0, z = 3, comp = {} } end
    for k, v in pairs(o or {}) do m[k] = v end
    M.memoire = { lire = function() return m.garde end, garder = function(v) m.garde = F_json(v) end }
    M.oublier()
    local A = M.acces
    A.pret = function() return true end
    A.instant = function() return m.t end
    A.universites = function() return m.bats end
    A.alerte = function() return m.alerte end
    A.eleve = function(id)
        local g = m.gens[id]
        if not g or g.mort then return nil end
        return { pause_facile = g.peche, nom = g.nom, absent = g.absent, service = g.service, besoin = g.besoin, disponible = g.disponible and not g.tache, tache = g.tache, x = g.x, y = g.y, z = g.z }
    end
    A.chemin = function(id) return not m.gens[id].mure end
    A.appeler = function(id, x, y, z) m.gens[id].tache = { x = x, y = y, z = z } end
    A.interrompre = function(id) local g = m.gens[id]; g.coupe, g.disponible = true, true end
    A.guider = function(id) local g = m.gens[id]; if not g.coince then g.x, g.y, g.z = g.tache.x, g.tache.y, g.tache.z end end
    A.tenir = function(id) m.gens[id].tenu = (m.gens[id].tenu or 0) + 1 end
    A.liberer = function(id) if m.gens[id] then m.gens[id].tache = nil end end
    A.fantomes = function(connus) for id, g in pairs(m.gens) do if g.tache and not connus[id] then g.tache = nil end end end
    A.competence = function(id, s) local c = m.gens[id].comp[s]; if c then return c[1], c[2] end return 0, 0 end
    A.former = function(id, s, n, e) m.gens[id].comp[s] = { n, e } end
    A.annoncer = function(q, nom, s) m.dits[#m.dits + 1] = q end
    function m.passer(n) for _ = 1, n / 20 do m.t = m.t + 20; M.avancer() end end
    return M, m
end
-- La sauvegarde passe par du JSON : les clés reviennent en texte.
function F_json(v)
    if type(v) ~= 'table' then return v end
    local r = {}
    for k, x in pairs(v) do r[tostring(k)] = F_json(x) end
    return r
end

function T.test_cinq_eleves_cinq_metiers()
    local M, m = fort()
    for i, s in ipairs({ 'MINING', 'SURGERY', 'COOK', 'MASONRY', 'COOK' }) do assert(M.placer(7, i, i, s)) end
    m.passer(400)
    local cases = {}
    for i = 1, 5 do
        assert(M.etat(7, i) == 'en_cours', M.etat(7, i)); assert(m.gens[i].tenu)
        cases[m.gens[i].x .. ',' .. m.gens[i].y] = true
    end
    local n = 0; for _ in pairs(cases) do n = n + 1 end
    assert(n == 5, 'chacun sa case')
    local niveau, e = m.gens[2].comp.SURGERY[1], m.gens[2].comp.SURGERY[2]
    assert(niveau == 0 and e >= 34 and e <= 40, e)
end
function T.test_refus()
    local M = fort()
    assert(M.placer(7, 1, 1, 'MINING'))
    assert(not M.placer(7, 2, 1, 'COOK'), 'un nain n occupe qu une place')
    assert(not M.placer(7, 6, 2, 'COOK') and not M.placer(7, 2, 2, 'AXE') and not M.placer(99, 1, 2, 'COOK'))
end
function T.test_deja_competent()
    local M, m = fort()
    m.gens[1].comp.MINING = { 5, 0 }
    assert(not M.placer(7, 1, 1, 'MINING'))
end
function T.test_un_jour_sur_deux()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); m.passer(200)
    assert(m.gens[1].tache)
    m.passer(1100)
    assert(not m.gens[1].tache and M.etat(7, 1) == 'au_travail')
    m.passer(1200)
    assert(m.gens[1].tache and M.etat(7, 1) == 'en_cours')
end
function T.test_une_saison_puis_place_libre()
    local M, m = fort()
    M.placer(7, 3, 1, 'MINING')
    m.passer(1200 * 70)
    assert(m.gens[1].comp.MINING[1] == 5 and M.places(7)[3] == nil and not m.gens[1].tache)
    assert(#m.dits == 1 and m.dits[1] == 'fini')
end
function T.test_besoin_puis_retour()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); m.passer(200)
    m.gens[1].besoin = true; m.passer(20)
    assert(not m.gens[1].tache and M.etat(7, 1) == 'en_pause')
    m.gens[1].besoin = false; m.passer(60)
    assert(M.etat(7, 1) == 'en_cours')
end
function T.test_alerte_et_service()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); M.placer(7, 2, 2, 'COOK'); m.passer(200)
    m.gens[2].service = true; m.passer(20)
    assert(m.gens[1].tache and not m.gens[2].tache and M.etat(7, 2) == 'service')
    m.alerte = true; m.passer(20)
    assert(not m.gens[1].tache and M.etat(7, 1) == 'alerte')
end
function T.test_pecheur_jamais_libre()
    local M, m = fort()
    m.gens[1].disponible, m.gens[1].peche = false, true
    m.gens[2].disponible = false
    M.placer(7, 1, 1, 'MINING'); M.placer(7, 2, 2, 'COOK')
    m.passer(200)
    assert(not m.gens[1].coupe and M.etat(7, 1) == 'occupe', 'on lui laisse finir sa prise')
    m.passer(400)
    assert(m.gens[1].coupe and M.etat(7, 1) == 'en_cours', 'puis on l appelle')
    assert(not m.gens[2].coupe and M.etat(7, 2) == 'occupe', 'un vrai travail n est jamais coupé')
end
-- Sous un système français, DFHack écrit « 0,5 » : la donnée devient illisible.
function T.test_que_des_entiers_gardes()
    local M, m = fort()
    local vus = 0
    local function verifier(v) for _, x in pairs(v) do
        if type(x) == 'table' then verifier(x) elseif type(x) == 'number' then vus = vus + 1; assert(x == math.floor(x) and not tostring(x):find('[.,]'), 'nombre à virgule gardé') end
    end end
    local garder = M.memoire.garder
    M.memoire.garder = function(v) verifier(v); return garder(v) end
    M.placer(7, 1, 1, 'MINING'); m.passer(210)
    m.t = m.t + 7; M.avancer()
    M.placer(7, 2, 2, 'COOK')
    assert(vus > 0)
end
function T.test_jeu_tres_rapide()
    local M, m = fort()
    M.avancer()
    local n, vrai = 0, M.avancer
    M.avancer = function() n = n + 1; return vrai() end
    m.t = m.t + 20; M.guetter()
    assert(n == 0, 'rien à faire si tôt')
    m.t = m.t + 40; M.guetter()
    assert(n == 1, 'plus de 50 instants par image : on repasse sans attendre')
end
function T.test_mort_et_absent()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); M.placer(7, 2, 2, 'COOK'); m.passer(200)
    m.gens[1].mort = true; m.gens[2].absent = true; m.passer(40)
    assert(M.places(7)[1] == nil and M.places(7)[2] ~= nil and M.etat(7, 2) == 'absent')
    assert(#m.dits == 1 and m.dits[1] == 'parti')
end
function T.test_batiment_detruit()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); m.passer(200)
    m.bats = {}; m.passer(40)
    assert(not m.gens[1].tache and next(M.places(7)) == nil and not M.ou_est(1))
end
function T.test_demolition_commandee()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); m.passer(200)
    m.bats[7].ferme = true; m.passer(40)
    assert(not m.gens[1].tache and M.places(7)[1], 'les places restent si la démolition est annulée')
end
function T.test_chemin_coupe()
    local M, m = fort()
    m.gens[1].mure = true; m.gens[2].coince = true
    M.placer(7, 1, 1, 'MINING'); M.placer(7, 2, 2, 'COOK'); m.passer(1100)
    assert(not m.gens[1].tache and M.etat(7, 1) == 'bloque')
    assert(not m.gens[2].tache and M.etat(7, 2) == 'bloque', 'parti mais jamais arrivé')
    m.gens[1].mure, m.gens[2].coince = false, false
    m.passer(2400)
    assert(M.etat(7, 1) ~= 'bloque' and m.gens[1].comp.MINING[2] > 0, 'on réessaie au cours suivant')
end
function T.test_sauvegarde_et_rechargement()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); M.placer(7, 5, 2, 'COOK'); m.passer(200)
    m.gens[6].tache = { x = 1, y = 1, z = 1 }   -- tâche orpheline
    M.oublier()
    local p = M.places(7)
    assert(p[1].u == 1 and p[1].m == 'MINING' and p[5].u == 2 and p[5].m == 'COOK')
    m.passer(40)
    assert(not m.gens[6].tache and m.gens[1].tache, 'les tâches orphelines sont levées, les autres gardées')
end
function T.test_sauvegarde_abimee()
    local M, m = fort({ garde = { ['7'] = { ['1'] = { u = 'x' }, ['2'] = 4, ['9'] = { u = 1, m = 'COOK' }, ['3'] = { u = 2, m = 'AXE' } }, zz = 3 } })
    m.passer(40)
    assert(next(M.places(7)) == nil)
end
function T.test_changer_et_retirer()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); m.passer(200)
    assert(M.changer(7, 1, 'COOK') and M.places(7)[1].m == 'COOK' and not M.changer(7, 1, 'AXE'))
    m.passer(100); assert(m.gens[1].comp.COOK)
    M.retirer(7, 1)
    assert(not m.gens[1].tache and not M.places(7)[1] and M.placer(7, 4, 1, 'MINING'))
end
function T.test_module_coupe()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); m.passer(200)
    M.suspendre()
    assert(not m.gens[1].tache and M.places(7)[1], 'plus de tâche, mais la place reste enregistrée')
end
function T.test_pause_du_jeu()
    local M, m = fort()
    M.placer(7, 1, 1, 'MINING'); m.passer(200)
    local e = m.gens[1].comp.MINING[2]
    for _ = 1, 50 do M.avancer() end
    assert(m.gens[1].comp.MINING[2] == e, 'jeu en pause : pas d expérience')
end
function T.test_monde_sans_universite()
    local M, m = fort({ bats = {} })
    m.passer(200)
    assert(#m.dits == 0 and m.garde == nil)
end
function T.test_pupitres_des_studieux()
    local M, m = fort()
    assert(#M.studieux(3) == 0)
    assert(M.placer(7, 1, 1, 'MINING') and M.placer(7, 4, 2, 'COOK') and M.placer(7, 5, 3, 'COOK'))
    m.gens[3].coince = true   -- en route : pas encore au pupitre
    m.passer(200)
    local l = M.studieux(3)
    assert(#l == 2 and l[1].n == 1 and l[1].x == 101 and l[1].y == 52 and l[2].n == 4, #l)
    assert(#M.studieux(4) == 0, 'autre étage')
end
return T
