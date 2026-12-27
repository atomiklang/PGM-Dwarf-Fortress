-- TradFr — dessin de la fenêtre « Université » : cinq places en haut, puis l'élève, son métier et l'inscription.
--@module = true

local VT = reqscript('tradfr/socle/vitrine')
local L = reqscript('tradfr/modules/contenu/universite-logique')
local texte = VT.texte
local function T(fr, en) return { fr = fr, en = en } end
ETATS = {
    en_cours = { T('en cours', 'in class'), 'vert' }, en_chemin = { T('arrive', 'on the way'), 'vert' },
    occupe = { T('finit son travail', 'finishing a job'), 'jaune' }, au_travail = { T('travaille', 'working today'), 'creme' },
    en_pause = { T('mange ou dort', 'eating, sleeping'), 'jaune' }, alerte = { T('alerte au fort', 'fort on alert'), 'rouge' },
    service = { T('en escouade', 'on squad duty'), 'jaune' }, bloque = { T('ne peut pas venir', 'cannot get there'), 'rouge' }, absent = { T('absent du fort', 'away'), 'jaune' },
}
AIDE = T("Un jour de cours, un jour de travail. L'université mène un débutant au niveau 5 en une saison environ. Ensuite, seul le vrai travail fait progresser.",
    'One day of classes, one day of work. A beginner reaches level 5 in about a season; after that only real work improves skills.')
local function niveau(n) return texte(T('niveau ', 'level ')) .. n end

local function place(f, p, i, x)
    local e = f.places[i]
    p:fiche(x, 4, 20, 9, f.place == i, function() f:choisir_place(i) end)
    if not e then
        p:icone(x + 8, 5, 'place')
        p:centre(x, 9, 20, texte(T('Place ' .. i, 'Place ' .. i)), 'gris')
        return p:centre(x, 10, 20, texte(T('libre', 'free')), 'sombre')
    end
    local s = ETATS[e.etat] or ETATS.occupe
    p:icone(x + 1, 5, 'nain')
    local prenom, reste = e.nom:match('^(%S+)%s+(.+)$')
    p:txt(x + 6, 5, prenom or e.nom, 'creme', 13)
    if reste then p:txt(x + 6, 6, reste, 'creme', 13) end
    p:txt(x + 6, 7, texte(L.NOMS[e.metier]), 'or', 13)
    p:barre(x + 2, 9, 16, e.part, 'or')
    p:txt(x + 2, 10, niveau(e.niveau), 'gris')
    if e.niveau < L.MAX then p:txt(x + 14, 10, string.char(26) .. ' ' .. e.niveau + 1, 'vert') end
    p:txt(x + 2, 11, texte(s[1]), s[2] == 'jaune' and 'orange' or s[2], 17)
end

local function inscription(f, p)
    p:cadre(74, 15, 32, 26, 'comptoir')
    local occupee, e, m = f.places[f.place], f.eleve, f.metier
    p:txt(76, 16, texte(T('Place ' .. f.place, 'Place ' .. f.place)), 'or')
    p:cadre(76, 17, 10, 6, 'creux')
    p:grande_icone(77, 17, 'livre')
    if e then
        p:para(88, 18, 16, e.nom, 'creme', 2)
        p:txt(88, 20, e.fin, 'gris', 16)
    else p:para(88, 18, 16, texte(T('Choisissez un élève.', 'Pick a student.')), 'gris', 3) end
    p:txt(76, 24, texte(T('apprendra', 'will learn')), 'gris')
    if m then
        p:txt(76, 25, texte(L.NOMS[m]), 'or', 28)
        if e then
            p:barre(76, 26, 18, f.niveau_choisi / L.MAX, f.plein and 'vert' or 'or')
            p:txt(95, 26, niveau(f.niveau_choisi), 'creme', 11)
        end
    else p:txt(76, 25, texte(T('Choisissez un métier.', 'Pick a trade.')), 'gris') end
    if f.plein then p:para(76, 28, 28, texte(T('Il connaît déjà ce métier au niveau 5 : seul le vrai travail le fera progresser.', 'Already level 5 in this trade: only real work will help now.')), 'orange', 3)
    elseif f.message then p:para(76, 28, 28, texte(f.message[1]), f.message[2], 3) end
    if occupee then
        p:bouton{ x = 76, y = 31, w = 14, texte = texte(T('Ce métier', 'This trade')), actif = m ~= nil, agir = function() f:changer_metier() end, aide = texte(T('L\'élève de cette place apprendra le métier choisi.', 'The student in this place will learn the chosen trade.')) }
        p:bouton{ x = 90, y = 31, w = 14, texte = texte(T('Libérer', 'Free')), style = 'rouge', agir = function() f:liberer() end, aide = texte(T('La place redevient libre. Ce qu\'il a appris est gardé.', 'The place is free again. What they learned is kept.')) }
    end
    p:bouton{ x = 76, y = 36, w = 28, h = 4, grand = true, style = 'vert', texte = texte(occupee and T('REMPLACER', 'REPLACE') or T('INSCRIRE', 'ENROL')), actif = e ~= nil and m ~= nil and not f.plein, agir = function() f:inscrire() end }
end

-- f : { places[1..5] = { nom, metier, niveau, part, etat }, place, eleves, metiers, eleve, metier, niveau_choisi, plein, message, jour }
function universite(f, p)
    for i = 1, #L.PLACES do place(f, p, i, 2 + (i - 1) * 21) end
    p:txt(3, 14, texte(T('1. L\'élève', '1. The student')), 'or')
    p:saisie(2, 15, 34, 'cherche_eleve', texte(T('Rechercher un nain', 'Search a dwarf')))
    local eleves, metiers = f:filtrer(f.eleves, 'cherche_eleve'), f:filtrer(f.metiers, 'cherche_metier')
    p:liste{ cle = 'eleves', x = 2, y = 18, w = 34, h = 22, n = #eleves, haut = 2, ecart = 0, choisi = f:rang(eleves, f.eleve), agir = function(i) f:choisir_eleve(eleves[i]) end,
        dessin = function(i, x, y, w, choisi)
            p:txt(x + 1, y, eleves[i].nom, choisi and 'or' or 'creme', w - 2)
            p:txt(x + 1, y + 1, eleves[i].fin, 'gris', w - 2)
        end }
    if #eleves == 0 then p:para(4, 19, 30, texte(T('Personne ne correspond.', 'Nobody matches.')), 'gris') end
    p:txt(39, 14, texte(T('2. Son métier', '2. Their trade')), 'or')
    p:saisie(38, 15, 34, 'cherche_metier', texte(T('Rechercher un métier', 'Search a trade')))
    p:liste{ cle = 'metiers', x = 38, y = 18, w = 34, h = 22, n = #metiers, haut = 1, ecart = 0, choisi = f:rang(metiers, f.metier, 'metier'), nu = function(i) return metiers[i].titre end, agir = function(i) f:choisir_metier(metiers[i].metier) end,
        dessin = function(i, x, y, w, choisi)
            local m = metiers[i]
            if m.titre then return p:txt(x, y, m.nom, 'or', w) end
            p:txt(x + 1, y, m.nom, m.plein and 'sombre' or choisi and 'or' or 'creme', w - 8)
            for k = 1, L.MAX do p:txt(x + w - 7 + k, y, string.char(k <= m.niveau and 254 or 250), k <= m.niveau and (m.plein and 'vert' or 'or') or 'sombre') end
        end }
    if #metiers == 0 then p:para(40, 19, 30, texte(T('Aucun métier ne correspond.', 'No trade matches.')), 'gris') end
    inscription(f, p)
    p:para(3, 42, p.w - 6, p.aide or texte(AIDE), p.aide and 'creme' or 'gris', 2)
    p:txt(2, 1, texte(f.jour and T('Jour de cours', 'Class day') or T('Jour de travail', 'Work day')), f.jour and 'vert' or 'gris')
end
