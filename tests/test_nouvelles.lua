-- Nouvelles du monde : journal de la page « Monde » des alertes.
local T = {}
local function prepare(F, partie)
    local M = reqscript('tradfr/modules/contenu/nouvelles')
    local J = { jour = 100, partie = partie or {}, annonces = {}, page = true }
    M.acces = { date = function() return 5, J.jour end, page = function() return J.page end,
        annonce = function(texte) J.annonces[#J.annonces + 1] = texte end }
    M.memoire = { lire = function() return J.partie.t and F.json.decode(J.partie.t) or nil end,
        garder = function(v) J.partie.t = F.json.encode(v) end }
    M.oublier()
    return M, J
end
function T.test_rangee_par_theme_la_plus_recente_d_abord(F)
    local M, J = prepare(F)
    M.publier('convois', 'Un convoi part.', 7); J.jour = 101; M.publier('convois', 'Un convoi arrive.', 10); M.publier('villes', 'Ville prise.', 10)
    local l = M.liste('convois')
    assert(#l == 2 and l[1].texte == 'Un convoi arrive.' and l[1].jour == 101 and l[2].jour == 100)
    assert(M.compte('convois') == 2 and M.compte() == 3 and M.non_lues() == 3)
end
function T.test_discrete_sauf_si_grave(F)
    local M, J = prepare(F)
    M.publier('convois', 'Un convoi part.', 7); assert(#J.annonces == 0, 'pas une bulle par nouvelle')
    M.publier('guerre', 'La guerre !', 12, true); assert(#J.annonces == 1)
end
function T.test_page_coupee_annonce_ordinaire(F)
    local M, J = prepare(F); J.page = false
    M.publier('convois', 'Un convoi part.', 7); assert(#J.annonces == 1, 'rien ne se perd quand les alertes PGM sont coupées')
end
function T.test_lue_puis_effacee(F)
    local M = prepare(F)
    M.publier('convois', 'a', 7); M.publier('guerre', 'b', 12)
    M.lire_tout(); assert(M.non_lues() == 0 and M.compte() == 2)
    M.publier('guerre', 'c', 12); assert(M.non_lues() == 1)
    M.effacer('guerre', 1); assert(M.compte('guerre') == 1 and M.liste('guerre')[1].texte == 'b')
    M.effacer('guerre'); assert(M.compte('guerre') == 0 and M.compte('convois') == 1)
    M.effacer(); assert(M.compte() == 0)
end
function T.test_garde_dans_la_partie(F)
    local M, J = prepare(F)
    M.publier('villes', 'Ville prise à Élan.', 10); M.lire_tout()
    M = prepare(F, J.partie)
    assert(M.liste('villes')[1].texte == 'Ville prise à Élan.' and M.non_lues() == 0)
end
function T.test_limite_et_memoire_abimee(F)
    local M, J = prepare(F)
    for i = 1, 80 do M.publier('convois', 'n' .. i, 7) end
    assert(M.compte('convois') == M.MAX and M.liste('convois')[1].texte == 'n80')
    for _, t in ipairs({ '3', '{["liste"]=4}', '{["liste"]={7,{["theme"]="inconnu",["texte"]="x"},{["theme"]="villes"}}}' }) do
        M = prepare(F, { t = t }); assert(M.compte() == 0, t); M.publier('villes', 'ok', 7); assert(M.compte() == 1)
    end
end
function T.test_theme_inconnu_refuse(F)
    local M = prepare(F); assert(not pcall(M.publier, 'cuisine', 'x', 7))
end
return T
