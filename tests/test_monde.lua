-- Monde varié : climats par bandes et contrôle du terrain pendant la création.
local T = {}
local function L() return reqscript('tradfr/modules/contenu/monde-logique') end

function T.test_deux_poles_un_equateur()
    local M = L()
    assert(M.distance(0, 129) == 1 and M.distance(128, 129) == 1 and M.distance(64, 129) == 0)
    assert(M.bande(0) == 'chaud' and M.bande(1) == 'froid' and M.bande(0.5) == 'facile')
    assert(M.bande(0.3) == 'moyen' and M.bande(0.75) == 'moyen')
end
function T.test_poles_plus_petits_que_l_equateur()
    local M, n = L(), {}
    for y = 0, 128 do local b = M.bande(M.distance(y, 129)); n[b] = (n[b] or 0) + 1 end
    assert(n.froid < n.chaud and n.froid >= 10 and n.facile >= 24 and n.moyen >= 24)
end
function T.test_faune_dure_aux_extremes_calme_entre()
    local M = L()
    assert(M.sauvagerie(0, 50) >= 66 and M.sauvagerie(1, 50) >= 66, 'équateur et pôles sauvages')
    assert(M.sauvagerie(0.5, 50) < 33, 'bande facile calme')
    local m = M.sauvagerie(0.3, 50); assert(m >= 33 and m < 66, 'entre les deux : moyen')
    assert(M.sauvagerie(0.5, 100) < 66, 'jamais très sauvage dans la bande facile')
    assert(M.sauvagerie(0, 0) < 66, 'il reste des coins moins durs sous les tropiques')
end
function T.test_pas_de_frontiere_nette()
    local M = L()
    for i = 0, 99 do for _, v in ipairs({ 0, 50, 100 }) do
        assert(math.abs(M.sauvagerie(i / 100, v) - M.sauvagerie((i + 1) / 100, v)) <= 8, i) end end
end
function T.test_toujours_des_entiers_dans_les_bornes()
    local M = L()
    for i = 0, 50 do for v = 0, 100, 7 do
        local s, p = M.sauvagerie(i / 50, v), M.pluie(i / 50, v)
        assert(s % 1 == 0 and s >= 0 and s <= 100 and p % 1 == 0 and p >= 0 and p <= 100)
        assert(M.temperature(i / 50, v, 120) % 1 == 0)
    end end
end
function T.test_climat_doux_dans_la_bande_facile()
    local M = L()
    assert(M.temperature(0.5, 5, 120) >= 40 and M.temperature(0.5, 95, 120) <= 64)
    assert(M.temperature(0.5, 5, 200) == 5, 'une montagne reste froide')
    assert(M.temperature(1, -26, 120) == -26 and M.temperature(0, 150, 120) == 150, 'pôles et équateur gardent leur climat')
    assert(M.pluie(0.5, 0) >= 10 and M.drainage(0.5, 0) >= 20 and M.pluie(0, 0) == 0, 'pas de désert dans la bande facile, permis ailleurs')
end

-- Monde fabriqué : chaque case dit son climat ; une rivière une colonne sur quatre.
local function monde(change)
    local w, h = 129, 129
    return w, h, function(x, y)
        local M = L(); local b = M.bande(M.distance(y, h))
        local c = { biome = 'FOREST_TEMPERATE_CONIFER', sauvage = 20, riviere = x % 4 == 0 }
        if x % 3 == 0 then c.biome = 'GRASSLAND_TEMPERATE' end
        if b == 'chaud' then c.biome, c.sauvage = 'DESERT_SAND', 80
        elseif b == 'froid' then c.biome, c.sauvage = 'TUNDRA', 80
        elseif b == 'moyen' then c.sauvage = 50 end
        if x > 120 then c.biome = 'MOUNTAIN' end
        return change and change(c, x, y) or c
    end
end
function T.test_monde_varie_accepte()
    local M = L(); local w, h, lire = monde()
    assert(#M.manques(M.bilan(w, h, lire), w, h) == 0)
end
function T.test_monde_incomplet_refuse()
    local M = L()
    local function manque(cle, change)
        local w, h, lire = monde(change)
        for _, m in ipairs(M.manques(M.bilan(w, h, lire), w, h)) do if m == cle then return true end end
        return false
    end
    assert(manque('riviere', function(c) c.riviere = false; return c end))
    assert(manque('foret', function(c) if c.biome:find('FOREST') then c.biome = 'SHRUBLAND_TEMPERATE' end return c end))
    assert(manque('prairie', function(c) if c.biome:find('GRASS') then c.biome = 'SWAMP_TEMPERATE_FRESHWATER' end return c end))
    assert(manque('chaud', function(c) if c.biome:find('DESERT') then c.biome = 'OCEAN_TROPICAL' end return c end))
    assert(manque('froid', function(c) if c.biome == 'TUNDRA' then c.biome = 'OCEAN_ARCTIC' end return c end))
    assert(manque('montagne', function(c) if c.biome == 'MOUNTAIN' then c.biome = 'HILLS' end return c end))
    assert(manque('nord', function(c, _, y) if y < 64 and c.sauvage < 33 then c.biome = 'OCEAN_TEMPERATE' end return c end), 'une bande facile de chaque côté')
    assert(manque('continent', function(c, x) if x % 8 == 7 then c.biome = 'OCEAN_TEMPERATE' end return c end), 'que des îles : pas de routes possibles')
end
function T.test_petit_monde_exigences_a_sa_taille()
    local M = L()
    assert(M.seuils(65, 65).facile < M.seuils(129, 129).facile and M.seuils(129, 129).facile < M.seuils(257, 257).facile)
    assert(M.assez_grand(65, 65) and not M.assez_grand(33, 33), 'un monde minuscule ne peut pas tout contenir')
end

-- Pilote : lit et règle le jeu, demande un rejet si le terrain ne convient pas.
local function pilote(manques)
    local M = reqscript('tradfr/modules/contenu/monde')
    local J = { etat = 1, rejets = 0, hauteur = 700, poles = 0, corrige = 0, manques = manques or {}, notre = true }
    M.acces = { etat = function() return J.etat, J.rejets end, notre = function() return J.notre end,
        deux_poles = function() J.poles = J.poles + 1 end, corriger = function() J.corrige = J.corrige + 1 end,
        manques = function() return J.manques end, grand = function() return true end, note = function() end,
        exigence = function(v) if v then J.hauteur = v end return J.hauteur end }
    M.oublier()
    return M, J
end
function T.test_valeur_des_deux_poles()
    local s = assert(io.open('scripts_modinstalled/tradfr/modules/contenu/monde.lua')):read('*a')
    assert(s:find('DEUX_POLES = 5', 1, true), 'mesuré au banc : 2 donne un seul pôle')
end
function T.test_corrige_une_seule_fois_par_terrain()
    local M, J = pilote()
    M.pas(); assert(J.poles == 1)
    J.etat = 4; M.pas(); M.pas(); M.pas(); assert(J.corrige == 1)
    J.etat, J.rejets = 2, 1; M.pas(); J.etat = 4; M.pas(); assert(J.corrige == 2, 'nouveau terrain, nouvelle correction')
end
function T.test_bon_terrain_garde()
    local M, J = pilote()
    for _, e in ipairs({ 1, 4, 5, 6, 7, 8, 9 }) do J.etat = e; M.pas() end
    assert(J.hauteur == 700)
end
function T.test_mauvais_terrain_refait_puis_reglage_remis()
    local M, J = pilote({ 'foret' })
    J.etat = 4; M.pas(); J.etat = 6; M.pas(); assert(J.hauteur > 1e5, 'rejet demandé au jeu')
    J.etat, J.rejets, J.manques = 2, 1, {}; M.pas(); assert(J.hauteur == 700, 'réglage du joueur remis')
    J.etat = 4; M.pas(); J.etat = 6; M.pas(); assert(J.hauteur == 700)
end
function T.test_reglage_remis_meme_sans_rejet()
    local M, J = pilote({ 'foret' })
    J.etat = 4; M.pas(); J.etat = 6; M.pas(); J.etat = 8; M.pas(); assert(J.hauteur == 700, 'le joueur a accepté le terrain')
    M, J = pilote({ 'foret' }); J.etat = 4; M.pas(); J.etat = 6; M.pas(); M.arreter(); assert(J.hauteur == 700)
end
function T.test_reglages_du_joueur_respectes()
    local M, J = pilote({ 'foret' }); J.notre = false
    for _, e in ipairs({ 1, 4, 6, 8 }) do J.etat = e; M.pas() end
    assert(J.poles == 0 and J.corrige == 0 and J.hauteur == 700)
end
return T
