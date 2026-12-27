-- Université : métiers proposés, expérience, et ce que doit faire un élève à chaque instant.
local T = {}
local function Lo() return reqscript('tradfr/modules/contenu/universite-logique') end

function T.test_familles()
    local n, vus = 0, {}
    assert(#Lo().FAMILLES == 11)
    for _, f in ipairs(Lo().FAMILLES) do
        assert(f.nom.fr and f.nom.en)
        for _, m in ipairs(f.metiers) do assert(not vus[m], 'métier en double : ' .. m); vus[m] = true; n = n + 1; assert(Lo().METIERS[m] and Lo().NOMS[m].fr and Lo().NOMS[m].en, m) end
    end
    assert(n == 66, n)
    assert(vus.SURGERY and vus.FORGE_WEAPON and not vus.AXE and not vus.DODGING, 'soins oui, combat non')
end
function T.test_cinq_places_distinctes()
    local vus = {}
    assert(#Lo().PLACES == 5)
    for _, p in ipairs(Lo().PLACES) do
        assert(p.x >= 0 and p.x <= 4 and p.y >= 0 and p.y <= 4 and not vus[p.x .. ',' .. p.y])
        vus[p.x .. ',' .. p.y] = true
    end
end
function T.test_gagner()
    local G = Lo().gagner
    local n, e = G(0, 0, 499); assert(n == 0 and e == 499)
    n, e = G(0, 499, 1); assert(n == 1 and e == 0)
    n, e = G(0, 0, 1150); assert(n == 2 and e == 50, 'deux niveaux d un coup')
    n, e = G(0, 0, 3500); assert(n == 5 and e == 0)
    n, e = G(4, 800, 5000); assert(n == 5 and e == 0, 'jamais plus que 5')
    n, e = G(9, 300, 100); assert(n == 9 and e == 300, 'un expert ne perd ni ne gagne rien')
end
function T.test_progression()
    local P = Lo().progression
    assert(P(0, 250) == 0.5 and P(4, 0) == 0 and P(5, 100) == 1 and P(12, 0) == 1)
end
function T.test_une_saison_environ()
    local M = Lo()
    local jours = 3500 / (1200 * M.PAR_INSTANT) * 2   -- un jour de cours sur deux
    assert(jours > 55 and jours < 84, jours)
end
function T.test_un_jour_sur_deux()
    assert(Lo().jour_de_cours(10) and not Lo().jour_de_cours(11) and Lo().jour_de_cours(12))
end

local function cas(t)
    local e = { cours = true, disponible = true }
    for k, v in pairs(t) do e[k] = v end
    return Lo().decision(e)
end
function T.test_decision()
    local function dit(t, action, etat) local a, s = cas(t); assert(a == action and s == etat, tostring(a) .. ' ' .. tostring(s)) end
    dit({}, 'appeler', 'en_chemin')
    dit({ tache = true }, 'guider', 'en_chemin')
    dit({ tache = true, sur_place = true }, 'tenir', 'en_cours')
    dit({ disponible = false }, 'rien', 'occupe')
    dit({ cours = false }, 'rien', 'au_travail')
    dit({ cours = false, tache = true, sur_place = true }, 'liberer', 'au_travail')
    dit({ besoin = true, tache = true, sur_place = true }, 'liberer', 'en_pause')
    dit({ besoin = true }, 'rien', 'en_pause')
    dit({ alerte = true, tache = true }, 'liberer', 'alerte')
    dit({ alerte = true, cours = false }, 'rien', 'alerte')
    dit({ service = true, tache = true, sur_place = true }, 'liberer', 'service')
    dit({ bloque = true, tache = true }, 'liberer', 'bloque')
    dit({ bloque = true }, 'rien', 'bloque')
end
return T
