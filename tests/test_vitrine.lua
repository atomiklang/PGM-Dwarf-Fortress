local T = {}
local function prep(F)
    local V = reqscript('tradfr/socle/vitrine')
    local vus = {}
    dfhack.pen = { parse = function(t) return t end }
    dfhack.textures.loadTileset = function(chemin) local l = {}; for i = 1, 5000 do l[i] = i end; return l end
    dfhack.textures.getTexposByHandle = function(h) return h end
    dfhack.filesystem = { exists = function() return true end }
    V._peindre = function(c, x, y) vus[#vus + 1] = { c = c, x = x, y = y } end
    V._remplir = function(c, x1, y1, x2, y2) for y = y1, y2 do for x = x1, x2 do V._peindre(c, x, y) end end end
    return V, vus
end
local function lire(chemin) local f = assert(io.open(chemin, 'rb')); local s = f:read('*a'); f:close(); return s end
local function taille(png) local s = lire('art/' .. png .. '.png'); local function n(i) return s:byte(i) * 16777216 + s:byte(i + 1) * 65536 + s:byte(i + 2) * 256 + s:byte(i + 3) end; return n(17), n(21) end
function T.test_plier_et_couper()
    local V = prep()
    local l = V.plier('un deux trois\nquatre', 8)
    assert(#l == 3 and l[1] == 'un deux' and l[2] == 'trois' and l[3] == 'quatre')
    assert(#V.plier('abcdefghij', 4) == 3 and #V.plier('', 5) == 1)
    assert(V.couper('abcdef', 4) == 'abc.' and V.couper('abcd', 4) == 'abcd')
end
function T.test_barre_en_huitiemes()
    local V = prep(); local l = V.remplissage(4, 0.5)
    assert(l[1] == 8 and l[2] == 8 and l[3] == 0 and l[4] == 0)
    assert(V.remplissage(4, 0.28)[2] == 1 and V.remplissage(2, 7)[2] == 8 and V.remplissage(2, -1)[1] == 0)
end
function T.test_les_planches_contiennent_toutes_les_cases()
    prep(); local P = reqscript('tradfr/socle/planches')
    local w, h = taille('pgm-fenetres'); assert(w == 256 and w / 8 * h / 12 >= P.TOTAL)
    local n = 0; for _ in pairs(P.ICONES) do n = n + 1 end
    w, h = taille('pgm-icones'); assert(w == 256 and w / 32 * h / 36 >= n)
    w, h = taille('pgm-icones-grandes'); assert(w == 512 and w / 64 * h / 72 >= n)
    for _, c in ipairs({ 'creme', 'gris', 'or', 'vert', 'rouge', 'sombre', 'orange', 'bleu' }) do w, h = taille('pgm-police-' .. c); assert(w == 128 and h == 192) end
    for _, c in ipairs({ 'creme', 'or', 'vert', 'gris' }) do w, h = taille('pgm-police-grande-' .. c); assert(w == 256 and h == 384) end
end
function T.test_cadre_dessous_texte_dessus_jamais_hors_de_la_fenetre()
    local V, vus = prep(); local p = V.peintre(10, 5, 6, 4)
    p:cadre(0, 0, 8, 8, 'fiche'); assert(#vus == 24 and vus[1].c.write_to_lower and not vus[1].c.keep_lower and vus[1].x == 10 and vus[1].y == 5)
    p:txt(4, 0, 'abc', 'or'); assert(#vus == 26 and vus[25].c.keep_lower and not vus[25].c.write_to_lower and vus[25].c.ch == 97)
end
function T.test_bouton_eteint_ne_clique_pas()
    local V = prep(); local n = 0; local p = V.peintre(0, 0, 40, 10)
    p:bouton{ x = 0, y = 0, w = 10, texte = 'Oui', agir = function() n = n + 1 end }
    p:bouton{ x = 12, y = 0, w = 10, texte = 'Non', actif = false, agir = function() n = n + 10 end }
    assert(V.cliquer(p, 9, 2) and not V.cliquer(p, 10, 2) and not V.cliquer(p, 13, 1) and n == 1)
end
function T.test_zone_du_dessus_gagne()
    local V = prep(); local q; local p = V.peintre(0, 0, 40, 10)
    p:zone(0, 0, 10, 10, function() q = 'fiche' end); p:zone(2, 2, 3, 1, function() q = 'bouton' end)
    V.cliquer(p, 3, 2); assert(q == 'bouton'); V.cliquer(p, 0, 0); assert(q == 'fiche')
end
function T.test_liste_defile_et_garde_sa_place()
    local V = prep(); local etat, vues, pris = {}, {}
    local function peindre() vues = {}; local p = V.peintre(0, 0, 40, 20, nil, nil, etat)
        p:liste{ cle = 'l', x = 0, y = 0, w = 20, h = 11, n = 5, haut = 3, agir = function(i) pris = i end, dessin = function(i) vues[#vues + 1] = i end }; return p end
    local p = peindre(); assert(table.concat(vues) == '123')
    assert(V.rouler(p, 1, 1, 1)); p = peindre(); assert(table.concat(vues) == '234'); V.cliquer(p, 2, 4); assert(pris == 3)
    V.rouler(p, 1, 1, 9); p = peindre(); assert(table.concat(vues) == '345'); assert(not V.rouler(p, 30, 1, 1))
    V.rouler(p, 1, 1, -9); peindre(); assert(table.concat(vues) == '123')
end
function T.test_liste_vide_ou_raccourcie()
    local V = prep(); local etat = { l = 9 }; local p = V.peintre(0, 0, 40, 20, nil, nil, etat); local vues = 0
    p:liste{ cle = 'l', x = 0, y = 0, w = 20, h = 11, n = 2, haut = 3, dessin = function() vues = vues + 1 end }; assert(vues == 2 and etat.l == 0)
    p:liste{ cle = 'm', x = 0, y = 0, w = 20, h = 11, n = 0, haut = 3, dessin = error }
end
function T.test_recherche()
    local V = prep(); local e = {}
    assert(not V.taper(e, 97)); e.saisie = 'q'; V.taper(e, 97); V.taper(e, 98); V.taper(e, 0); assert(e.q == 'a')
    V.taper(e, 0); V.taper(e, 0); assert(e.q == '')
end
function T.test_images_renumerotees()
    local V, vus = prep(); local p = V.peintre(0, 0, 9, 9); p:txt(0, 0, 'a'); assert(vus[1].c.tile == 98)
    dfhack.textures.getTexposByHandle = function(h) return h + 1000 end; V.verifier(); p:txt(0, 0, 'a'); assert(vus[2].c.tile == 1098)
end
function T.test_un_peuple_garde_son_blason() local V = prep(); assert(V.ecu(3) == V.ecu(3) and V.ecu(1) ~= V.ecu(2) and V.ecu(nil)) end
function T.test_plier_ne_coupe_pas_la_ponctuation(F)
    local V = reqscript('tradfr/socle/vitrine')
    local l = V.plier('un \174 mot \175 ; fin', 9)
    assert(table.concat(l, '|') == 'un|\174 mot \175 ;|fin', table.concat(l, '|'))
end
return T
