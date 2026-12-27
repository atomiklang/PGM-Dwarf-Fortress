-- Les quatre vues se dessinent dans les deux langues, dans la fenêtre, et chaque bouton rappelle la bonne action.
local T = {}
local function prep(langue)
    dfhack.pen = { parse = function(t) return t end }
    dfhack.textures.loadTileset = function() local l = {}; for i = 1, 7000 do l[i] = i end; return l end
    dfhack.textures.getTexposByHandle = function(h) return h end
    dfhack.filesystem = { exists = function() return true end }
    dfhack.df2utf = dfhack.df2utf or function(s) return s end
    reqscript('tradfr/socle/reglages').langue = function() return langue or 'fr' end
    local V, vues = reqscript('tradfr/socle/vitrine'), reqscript('tradfr/modules/interface/royaume-vues')
    V._peindre, V._remplir = function() end, function() end
    return V, vues, dofile('tests/exemple_royaume.lua')()
end
local function agir(_, p) for _, z in ipairs(p.zones) do z.agir() end end
function T.test_les_vues_se_dessinent_en_deux_langues()
    for _, langue in ipairs({ 'fr', 'en' }) do
        local V, vues, f = prep(langue)
        for _, n in ipairs({ 'voisins', 'villes', 'commerce', 'attaquer' }) do local p = V.peintre(0, 0, 112, 46, 50, 25, {}); vues[n](f, p); assert(#p.zones > 3, n); agir(V, p) end
    end
end
function T.test_tout_tient_dans_la_fenetre()
    local V, vues, f = prep('fr')
    local vrai = V.Peintre.case
    V.Peintre.case = function(s, x, y, c) assert(x >= 1 and y >= 0 and x < 111 and y < 45, 'case hors du cadre : ' .. x .. ',' .. y); return vrai(s, x, y, c) end
    V._remplir = function(_, x1, y1, x2, y2) assert(x1 >= 1 and y1 >= 0 and x2 < 111 and y2 < 45, 'fond hors du cadre') end
    for _, n in ipairs({ 'voisins', 'villes', 'commerce', 'attaquer' }) do vues[n](f, V.peintre(0, 0, 112, 46, nil, nil, {})) end
    V.Peintre.case = vrai
end
function T.test_mondes_vides()
    local V, vues, f = prep('fr')
    f.ids, f.monde.civs, f.id, f.prises, f.marchands, f.affaires, f.cibles, f.fiche_cible, f.messagers = {}, {}, nil, {}, {}, {}, {}, nil, {}
    for _, n in ipairs({ 'voisins', 'villes', 'commerce', 'attaquer' }) do vues[n](f, V.peintre(0, 0, 112, 46, nil, nil, {})) end
end
function T.test_boutons_eteints_quand_c_est_impossible()
    local V, vues, f = prep('fr'); local n = 0
    rawset(f, 'commander', function() n = n + 1 end); f.don = nil
    local p = V.peintre(0, 0, 112, 46, nil, nil, {}); vues.commerce(f, p); V.cliquer(p, 90, 30); assert(n == 0)
    f.don = { icone = 'bars', texte = 'x', somme = 150 }; p = V.peintre(0, 0, 112, 46, nil, nil, {}); vues.commerce(f, p); V.cliquer(p, 90, 30); assert(n == 1)
    rawset(f, 'envoyer', function() n = n + 1 end); f.messagers = {}; p = V.peintre(0, 0, 112, 46, nil, nil, {}); vues.voisins(f, p); V.cliquer(p, 90, 41); assert(n == 1)
end
-- Les autres fenêtres du même style : même contrôle (deux langues, rien hors du cadre, tout se clique).
local AUTRES = { 'options', 'universite', { 'preparation', 'preparations' }, { 'astuces', 'astuces' }, { 'alertes', 'alertes' } }
function T.test_autres_fenetres()
    for _, langue in ipairs({ 'fr', 'en' }) do for _, nom in ipairs(AUTRES) do
        local vue = type(nom) == 'table' and nom[2] or nom
        nom = type(nom) == 'table' and nom[1] or nom
        local V = prep(langue)
        local vues, f = reqscript('tradfr/modules/interface/' .. nom .. '-vues'), dofile('tests/exemple_' .. nom .. '.lua')()
        local vrai = V.Peintre.case
        V.Peintre.case = function(s, x, y, c) assert(x >= 1 and y >= 0 and x < f.w - 1 and y < f.h - 1, nom .. ' hors du cadre : ' .. x .. ',' .. y); return vrai(s, x, y, c) end
        V._remplir = function(_, x1, y1, x2, y2) assert(x1 >= 1 and y1 >= 0 and x2 < f.w - 1 and y2 < f.h - 1, nom .. ' : fond hors du cadre') end
        local p = V.peintre(0, 0, f.w, f.h, 20, 20, {})
        vues[vue](f, p)
        V.Peintre.case = vrai
        if nom ~= 'astuces' then assert(#p.zones > 4, nom); agir(V, p); assert(f.dernier, nom .. ' : rien ne se clique') end
    end end
end
function T.test_routes_missions_et_prets()
    for _, langue in ipairs({ 'fr', 'en' }) do
        local V, vues, f = prep(langue)
        local vrai = V.Peintre.case
        V.Peintre.case = function(s, x, y, c) assert(x >= 1 and y >= 0 and x < 111 and y < 45, 'case hors du cadre : ' .. x .. ',' .. y); return vrai(s, x, y, c) end
        local function voir(vue, g, mini) local p = V.peintre(0, 0, 112, 46, 50, 25, {}); vue(g, p); assert(#p.zones >= mini, #p.zones .. ' zones'); agir(V, p) end
        f.voir_pret = true; voir(vues.commerce, f, 4)
        rawset(f, 'pret', { nom = 'X', sommes = {}, refus = { fr = 'non', en = 'no' } }); voir(vues.commerce, f, 2)
        rawset(f, 'pret', { nom = 'X', sommes = {}, en_cours = { nom = 'X', du = 1050, reste = 20, duree = 672 } }); voir(vues.commerce, f, 2)
        local R, M = reqscript('tradfr/modules/interface/routes-vues').routes, reqscript('tradfr/modules/interface/missions-vues').missions
        local r = dofile('tests/exemple_routes.lua')()
        for _, v in ipairs(r.trajets) do rawset(r, 'trajet', v); voir(R, r, 3) end
        rawset(r, 'trajets', {}); rawset(r, 'trajet', nil); voir(R, r, 0)
        local m = dofile('tests/exemple_missions.lua')()
        for _, v in ipairs(m.missions) do rawset(m, 'mission', v); voir(M, m, 4) end
        rawset(m, 'libre', true); voir(M, m, 4)
        rawset(m, 'missions', {}); rawset(m, 'mission', nil); voir(M, m, 1)
        V.Peintre.case = vrai
    end
end
function T.test_nom_d_un_nain()
    local _, vues = prep('fr')
    local n = 'Zaneg Libash "Axethrower", expedition leader'
    assert(vues.nom_nain(n, 30) == 'Zaneg Libash "Axethrower"', 'sans le métier')
    assert(vues.nom_nain(n, 20) == 'Zaneg Libash', 'le surnom saute en entier, jamais à moitié')
end
return T
