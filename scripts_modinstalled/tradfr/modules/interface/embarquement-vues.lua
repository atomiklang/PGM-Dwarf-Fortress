-- TradFr — dessin de la préparation soigneuse : nains, objets, animaux, sur toute la largeur de l'écran.
--@module = true

local V = reqscript('tradfr/socle/vitrine')
local function t(f, fr, en) return dfhack.utf2df(f.en and en or fr) end

ONGLETS = {
    { nom = { fr = 'Nains', en = 'Dwarves' }, icone = 'nain' },
    { nom = { fr = 'Objets', en = 'Items' }, icone = 'chariot' },
    { nom = { fr = 'Animaux', en = 'Animals' }, icone = 'patte' },
}

-- « - 12 + » : 13 cases sur une ligne
local function reglage(p, x, y, n, moins, plus)
    p:bouton{ x = x, y = y, w = 3, h = 1, texte = '-', actif = n > 0, agir = moins }
    p:centre(x + 3, y, 7, n, n > 0 and 'or' or 'sombre')
    p:bouton{ x = x + 10, y = y, w = 3, h = 1, texte = '+', style = 'vert', agir = plus }
end

local function entete(f, p)
    local l = {}
    for i, o in ipairs(ONGLETS) do l[i] = { nom = o.nom, icone = o.icone, detail = f.details[i], vif = f.vifs[i] } end
    local w = p.w
    p.w = w - 40; p:onglets(l, f.page, function(i) f:onglet(i) end); p.w = w
    p:cadre(w - 39, 3, 37, 4, 'comptoir')
    p:icone(w - 38, 3, 'piece')
    local x = p:grand(w - 33, 4, f.points, f.points > 0 and 'or' or 'gris') + 1
    p:txt(x, 4, t(f, 'points restants', 'points left'), 'creme')
    p:barre(x, 5, w - 4 - x, f.points / f.points_depart, 'or')
end

local function pied(f, p)
    local y = p.h - 4
    p:ligne(2, y - 1, p.w - 32)
    p:bouton{ x = 2, y = y, w = 24, texte = t(f, 'Mes préparations', 'My loadouts'), icone = 'parchemin', agir = function() f:preparations() end }
    p:bouton{ x = 27, y = y, w = 17, texte = t(f, 'Nom du fort', 'Fort name'), agir = function() f:nommer('fort') end }
    p:bouton{ x = 45, y = y, w = 17, texte = t(f, 'Nom du groupe', 'Group name'), agir = function() f:nommer('groupe') end }
    p:bouton{ x = 63, y = y, w = 13, texte = t(f, 'Symbole', 'Symbol'), agir = function() f:nommer('symbole') end }
    if f.message then p:para(78, y, p.w - 110, f.message[1], f.message[2], 3) end
    if f.demande then   -- on demande avant de partir
        local x = p.w - 80
        p:txt(x, y, t(f, 'Tout est prêt ?', 'All ready?'), 'or')
        p:txt(x, y + 1, f.points > 0 and f.points .. t(f, ' points non dépensés', ' points left to spend') or t(f, 'Tous vos points sont utilisés.', 'All your points are used.'), f.points > 0 and 'orange' or 'gris')
        p:bouton{ x = p.w - 48, y = y, w = 18, texte = t(f, 'Pas encore', 'Not yet'), agir = function() f:rester() end }
        p:bouton{ x = p.w - 28, y = y - 1, w = 26, h = 4, texte = t(f, 'EN ROUTE', 'LET US GO'), style = 'vert', grand = true, agir = function() f:partir_vraiment() end }
        return
    end
    p:bouton{ x = p.w - 28, y = y - 1, w = 26, h = 4, texte = t(f, 'PARTIR', 'EMBARK'), style = 'vert', grand = true, agir = function() f:partir() end }
end

-- « Pour bien démarrer » : ce qui manque se voit d'un coup d'œil, un clic l'ajoute.
local function conseils(f, p, x, y, w)
    local manque = 0
    for _, c in ipairs(f.conseils) do if not c.ok then manque = manque + 1 end end
    p:cadre(x, y, w, #f.conseils + 6, 'comptoir')
    p:txt(x + 2, y + 1, t(f, 'Pour bien démarrer', 'A good start'), 'or')
    for i, c in ipairs(f.conseils) do
        local yy = y + 2 + i
        p:txt(x + 2, yy, '\254', c.ok and 'vert' or 'orange')
        p:txt(x + 4, yy, c.nom, c.ok and 'creme' or 'orange', w - 17)
        if c.ok then p:droite(x + w - 2, yy, c.detail, 'gris')
        else p:bouton{ x = x + w - 12, y = yy, w = 10, h = 1, texte = t(f, 'Ajouter', 'Add'), style = 'vert', agir = function() f:conseil(i) end } end
    end
    local yy = y + #f.conseils + 4
    if manque == 0 then p:txt(x + 2, yy, t(f, 'Rien ne manque.', 'Nothing is missing.'), 'vert')
    elseif f.refaire then p:bouton{ x = x + 2, y = yy, w = w - 4, h = 1, texte = t(f, 'Repartir du départ conseillé', 'Use the advised start'), style = 'vert', agir = function() f:repartir() end }
    else p:bouton{ x = x + 2, y = yy, w = w - 4, h = 1, texte = t(f, 'Tout compléter', 'Add everything'), style = 'vert', agir = function() f:completer() end } end
end

local function image(o)   -- le dessin du jeu pour cette ligne, cherché une seule fois ; nil = notre icône
    if type(o.dessin) == 'function' then o.dessin = o.dessin() or false end
    return o.dessin or nil
end

local function objets(f, p)
    local haut, bas = 8, p.h - 6
    local wd = p.w >= 140 and 44 or 38
    local xd = p.w - wd - 2
    local serre = p.w < 140   -- petit écran : les familles gardent seulement leur image
    p:liste{ cle = 'familles', x = 2, y = haut, w = serre and 8 or 26, h = bas - haut, n = #f.familles, haut = 3, choisi = f.famille_choisie, agir = function(i) f:choisir_famille(i) end,
        dessin = function(i, x, y, w, choisi, d)
            local c = f.familles[i]
            p:dessin(serre and x or x + 1, y, image(c), c.icone)
            if serre then if d then p.aide = c.nom end; return end
            p:txt(x + 6, y + 1, c.nom, (choisi or d) and 'or' or 'creme', w - 11)
            if c.pris > 0 then p:droite(x + w - 1, y + 1, c.pris, 'vert') end
        end }
    local xm = serre and 12 or 30
    local wm = xd - xm - 2
    p:saisie(xm, haut, wm - 15, 'recherche', f.page == 3 and t(f, 'Chercher une bête', 'Search an animal') or t(f, 'Chercher un objet, une matière', 'Search an item, a material'))
    p:bouton{ x = xm + wm - 14, y = haut, w = 14, texte = f.par_prix and t(f, 'Tri : prix', 'Sort: price') or t(f, 'Tri : A-Z', 'Sort: A-Z'), agir = function() f:trier() end }
    p:liste{ cle = 'objets', x = xm, y = haut + 4, w = wm, h = bas - haut - 4, n = #f.objets, haut = 3, ecart = 0,
        dessin = function(i, x, y, w)
            local o = f.objets[i]
            p:dessin(x + 1, y, image(o), o.icone)
            p:txt(x + 6, y + 1, o.nom, o.qte > 0 and 'or' or 'creme', w - 30)
            if o.sert then p:txt(x + 6, y + 2, o.sert, 'gris', w - 30) end
            p:droite(x + w - 15, y + 1, (type(o.prix) == 'function' and o.prix() or o.prix) .. ' pts', 'gris')
            reglage(p, x + w - 14, y + 1, o.qte, function() f:changer(o, -1) end, function() f:changer(o, 1) end)
        end }
    if #f.objets == 0 then p:txt(xm + 2, haut + 5, t(f, 'Rien de ce nom ici.', 'Nothing by that name here.'), 'gris') end
    conseils(f, p, xd, haut, wd)
    local y = haut + #f.conseils + 7
    p:txt(xd + 1, y, f.page == 3 and t(f, 'Avec vous', 'With you') or t(f, 'Dans le chariot', 'In the wagon'), 'or')
    p:bouton{ x = p.w - 12, y = y, w = 10, h = 1, texte = f.corbeille and t(f, 'Remettre', 'Undo') or t(f, 'Vider', 'Empty'), style = f.corbeille and 'vert' or 'rouge', agir = function() f:vider() end }
    p:liste{ cle = 'chariot', x = xd, y = y + 2, w = wd, h = bas - y - 2, n = #f.chariot, haut = 1, ecart = 0, nu = function(i) return f.chariot[i].titre end,
        dessin = function(i, x, yy, w)
            local o = f.chariot[i]
            if o.titre then p:txt(x, yy, o.titre, 'orange'); return end
            p:droite(x + 4, yy, o.qte, 'or'); p:txt(x + 5, yy, o.nom, 'creme', w - 18)
            p:droite(x + w - 9, yy, o.total, 'gris')
            p:bouton{ x = x + w - 8, y = yy, w = 3, h = 1, texte = '-', agir = function() f:changer(o, -1) end }
            p:bouton{ x = x + w - 4, y = yy, w = 3, h = 1, texte = '+', style = 'vert', agir = function() f:changer(o, 1) end }
        end }
end

local function nains(f, p)
    local haut, bas = 8, p.h - 6
    local wn = p.w >= 140 and 40 or 30
    p:liste{ cle = 'nains', x = 2, y = haut, w = wn, h = bas - haut, n = #f.nains, haut = 5, choisi = f.nain, agir = function(i) f:choisir_nain(i) end,
        dessin = function(i, x, y, w, choisi, d)
            local n = f.nains[i]
            p:icone(x + 1, y + 1, 'nain')
            p:txt(x + 6, y + 1, n.nom, (choisi or d) and 'or' or 'creme', w - 7)
            p:txt(x + 6, y + 2, n.role, n.role_vide and 'sombre' or 'gris', w - 7)
            p:txt(x + 6, y + 3, n.reste > 0 and n.reste .. t(f, ' talents à donner', ' talents to give') or t(f, 'prêt', 'ready'), n.reste > 0 and 'orange' or 'vert')
        end }
    local wd = p.w >= 140 and 40 or 34
    local xd = p.w - wd - 2
    local xm = wn + 4
    local wm = xd - xm - 2
    local n = f.nains[f.nain]
    p:grand(xm, haut, n.court, 'or')
    p:txt(xm, haut + 2, n.role, 'gris')
    p:droite(xm + wm, haut + 1, n.reste > 0 and n.reste .. t(f, ' talents à donner', ' talents to give') or t(f, 'prêt', 'ready'), n.reste > 0 and 'orange' or 'vert')
    local wo = math.floor((wm - 3) / 4)
    for i, s in ipairs(f.sortes) do
        p:bouton{ x = xm + (i - 1) * (wo + 1), y = haut + 4, w = wo, texte = s, style = i == f.sorte and 'vert' or 'bouton', agir = function() f:choisir_sorte(i) end }
    end
    p:liste{ cle = 'talents', x = xm, y = haut + 8, w = wm, h = bas - haut - 8, n = #f.talents, haut = 2,
        dessin = function(i, x, y, w)
            local s = f.talents[i]
            p:txt(x + 1, y, s.nom, s.niveau > 0 and 'or' or 'creme', w - 30)
            p:txt(x + 1, y + 1, s.sert, 'gris', w - 16)
            for k = 1, 5 do p:txt(x + w - 27 + k * 2, y, '\254', k <= s.niveau and 'vert' or 'sombre') end
            reglage(p, x + w - 14, y, s.niveau, function() f:talent(s, -1) end, function() f:talent(s, 1) end)
            p:centre(x + w - 14, y + 1, 13, s.rang, s.niveau > 0 and 'creme' or 'sombre')
        end }
    p:cadre(xd, haut, wd, #f.metiers + 4, 'comptoir')
    p:txt(xd + 2, haut + 1, t(f, 'Votre équipe sait', 'Your team can'), 'or')
    for i, m in ipairs(f.metiers) do
        p:txt(xd + 2, haut + 2 + i, '\254', m.qui and 'vert' or 'orange')
        p:txt(xd + 4, haut + 2 + i, m.nom, m.qui and 'creme' or 'orange')
        p:droite(xd + wd - 2, haut + 2 + i, m.qui or t(f, 'personne', 'nobody'), m.qui and 'gris' or 'orange')
    end
    local y = haut + #f.metiers + 5
    p:txt(xd + 1, y, t(f, 'Rôle tout prêt pour ', 'Ready-made role for ') .. n.court, 'or')
    local wr = math.floor((wd - 1) / 2)
    for i, r in ipairs(f.roles) do
        p:bouton{ x = xd + (i - 1) % 2 * (wr + 1), y = y + 2 + math.floor((i - 1) / 2) * 3, w = wr, texte = r.nom, icone = r.icone, agir = function() f:role(i) end }
    end
    if f.vifs[1] then p:bouton{ x = xd, y = y + 3 + math.ceil(#f.roles / 2) * 3, w = wr * 2 + 1, texte = t(f, 'Un métier pour chacun', 'A trade for everyone'), style = 'vert', agir = function() f:equipe() end } end
end

function ecran(f, p)
    entete(f, p)
    if f.page == 1 then nains(f, p) else objets(f, p) end
    pied(f, p)
end
