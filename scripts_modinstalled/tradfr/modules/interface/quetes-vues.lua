-- TradFr — dessin du panneau des quêtes : bouton réduit, choix du mode, sommaire, quête, lexique.
-- Les textes des quêtes arrivent déjà en police du jeu ; ceux d'ici passent par t(f, fr, en).
--@module = true

local V = reqscript('tradfr/socle/vitrine')
local planches = reqscript('tradfr/socle/planches')
LARGE = 62
local function t(f, fr, en) return dfhack.utf2df(f.en and en or fr) end

-- Une image par chapitre.
ICONES = { [0] = 'chariot', 'pain', 'cadenas', 'coeur', 'casque', 'marteau', 'crane', 'nain', 'danger', 'crops', 'crafts', 'roue', 'balance', 'epees', 'etoile', 'parchemin', 'loupe' }

-- ---------- une quête -> lignes ----------
-- q : { titre, intro, lettre (l'intro est dite par le chef d'expédition), etapes[] = { texte, faite }, astuce, fin, recompense, faite }
function lignes_quete(f, q)
    local l = {}
    local function mettre(texte, couleur, x) l[#l + 1] = { texte = texte, couleur = couleur, x = x or 0 } end
    local function bloc(style, contenu)   -- encadré : une ligne vide en haut et en bas
        local debut = #l + 1
        mettre(''); contenu(); mettre('')
        for i = debut, #l do l[i].cadre, l[i].rang = style, i == debut and 0 or i == #l and 6 or 3 end
        mettre('')
    end
    if q.lettre then
        bloc('comptoir', function()
            for _, s in ipairs(V.plier((f.en and '"' or '\174 ') .. q.intro .. (f.en and '"' or ' \175'), LARGE - 12)) do mettre(s, 'creme', 2) end
            local signe = t(f, '- votre chef d\'expédition', '- your expedition leader')
            mettre(signe, 'orange', LARGE - 8 - #signe)
        end)
    else
        for _, s in ipairs(V.plier(q.intro, LARGE - 8)) do mettre(s, 'creme', 1) end
        mettre('')
    end
    for _, e in ipairs(q.etapes) do
        for j, s in ipairs(V.plier(e.texte, LARGE - 12)) do
            mettre(s, e.faite and 'gris' or 'creme', 5)
            if j == 1 then l[#l].coche = e.faite and 1 or 0 end
        end
        mettre('')
    end
    if q.astuce then
        bloc('fiche', function()
            mettre(t(f, 'Astuce', 'Tip'), 'or', 2)
            for _, s in ipairs(V.plier(q.astuce, LARGE - 12)) do mettre(s, 'creme', 2) end
        end)
    end
    if q.recompense then for _, s in ipairs(V.plier(q.recompense, LARGE - 8)) do mettre(s, 'vert', 1) end end
    if q.fin then mettre(q.fin, 'gris', 1) end
    while l[#l].texte == '' and not l[#l].cadre do l[#l] = nil end
    return l
end

-- ---------- hauteur du panneau ----------
-- place : cases libres sous le haut du panneau.
function mesurer(f, place)
    if f.page == 'reduit' then return 20, 3 end
    if f.page == 'mode' then return LARGE, 27 end
    local voulu = f.page == 'lexique' and 44 or f.page == 'sommaire' and 17 + math.ceil(#f.chapitres / 2) * 3 or 13 + #f.lignes
    return LARGE, math.max(20, math.min(voulu, place))
end

-- ---------- pages ----------
local function page_mode(f, p)
    p:centre(2, 4, LARGE - 4, t(f, 'Comment voulez-vous jouer les quêtes ?', 'How do you want to play the quests?'), 'creme')
    local function choix(y, mode, icone, nom, phrase)
        local d = p:fiche(3, y, LARGE - 6, 9, false, function() f:choisir(mode) end)
        p:grande_icone(5, y + 1, icone)
        p:grand(16, y + 1, nom, d and 'or' or 'creme')
        p:para(16, y + 4, LARGE - 22, phrase, 'gris', 4)
    end
    choix(6, 'aide', 'chariot', t(f, 'Mode aisé', 'Assisted'), t(f, 'Certaines quêtes livrent du matériel près de votre chef d\'expédition, pour vous aider aux étapes suivantes.', 'Some quests deliver supplies near your expedition leader to help with the next steps.'))
    choix(16, 'gloire', 'couronne', t(f, 'Mode gloire', 'Glory'), t(f, 'Les mêmes objectifs, les mêmes points et les mêmes rangs, mais vous réunissez le matériel vous-même.', 'Same goals, points and ranks, but you gather your own supplies.'))
end

local function sommaire(f, p)
    p:icone(3, 4, 'etoile')
    p:txt(9, 4, f.rang, 'or', 30)
    p:txt(9, 5, f.points .. ' points', 'gris')
    local aide = f.mode == 'aide'
    p:txt(LARGE - 23, 4, t(f, 'Mode des quêtes', 'Quest mode'), 'gris')
    p:bouton{ x = LARGE - 23, y = 5, w = 10, h = 1, texte = t(f, 'Aisé', 'Assisted'), style = aide and 'vert' or 'bouton', agir = function() f:choisir('aide', true) end }
    p:bouton{ x = LARGE - 12, y = 5, w = 10, h = 1, texte = t(f, 'Gloire', 'Glory'), style = aide and 'bouton' or 'vert', agir = function() f:choisir('gloire', true) end }
    p:droite(LARGE - 2, 6, aide and t(f, 'certaines quêtes vous livrent du matériel', 'some quests bring you supplies')
        or t(f, 'vous réunissez le matériel vous-même', 'you gather all supplies yourself'), 'gris')
    if f.suite then
        p:cadre(2, 7, LARGE - 4, 5, 'fiche_choisie')
        p:txt(4, 8, t(f, 'Prochaine quête', 'Up next'), 'gris')
        for i, s in ipairs(V.plier(f.suite, LARGE - 26)) do if i <= 2 then p:txt(4, 8 + i, s, 'or') end end
        p:bouton{ x = LARGE - 20, y = 8, w = 16, texte = t(f, 'Reprendre', 'Resume'), style = 'vert', agir = function() f:reprendre() end }
    else p:centre(2, 9, LARGE - 4, t(f, 'Toutes les quêtes du moment sont faites.', 'Every quest available for now is done.'), 'vert') end
    local w = math.floor((LARGE - 7) / 2)
    p:liste{ cle = 'chapitres', x = 2, y = 13, w = LARGE - 4, h = p.h - 16, n = math.ceil(#f.chapitres / 2), haut = 3, ecart = 0, nu = function() return true end,
        dessin = function(i, _, y)
            for k = 0, 1 do
                local c = f.chapitres[i * 2 - 1 + k]
                if c then
                    local x = 2 + k * (w + 1)
                    local fini = c.faites >= c.total
                    local dessus = p:fiche(x, y, w, 3, false, function() f:ouvrir_chap(c.id) end)
                    p:icone(x + 1, y, ICONES[c.id] or (c.id == 17 and 'couronne') or 'bars')
                    p:txt(x + 6, y + 1, c.nom, dessus and 'or' or fini and 'gris' or 'creme', w - 13)
                    p:droite(x + w - 1, y + 1, c.faites .. '/' .. c.total, fini and 'vert' or 'gris')
                end
            end
        end }
    p:centre(1, p.h - 2, LARGE - 2, t(f, 'Tirez la planche du haut pour déplacer ce panneau.', 'Drag the top plank to move this panel.'), 'sombre')
end

local function quete(f, p)
    p:barre(3, 4, 40, f.faites / math.max(1, f.total), f.faites >= f.total and 'vert' or 'or')
    p:droite(LARGE - 3, 4, f.faites .. ' ' .. t(f, 'sur', 'of') .. ' ' .. f.total, 'gris')
    if f.plusieurs then
        p:bouton{ x = 2, y = 6, w = 5, h = 1, texte = '\27', agir = function() f:tourner(-1) end }
        p:bouton{ x = LARGE - 7, y = 6, w = 5, h = 1, texte = '\26', agir = function() f:tourner(1) end }
    end
    p:centre(8, 6, LARGE - 16, f.titre, f.etat == true and 'vert' or 'or')
    if f.etat then p:centre(8, 7, LARGE - 16, f.etat == true and t(f, 'terminée', 'done') or t(f, 'passée', 'skipped'), f.etat == true and 'vert' or 'gris') end
    p:liste{ cle = 'corps', x = 2, y = 8, w = LARGE - 4, h = p.h - 13, n = #f.lignes, haut = 1, ecart = 0, nu = function() return true end,
        dessin = function(i, _, y)
            local l = f.lignes[i]
            if l.cadre then
                local b = planches.CASES['cadre:' .. l.cadre] + l.rang
                p:plaque(2, y, 1, 1, b); p:plaque(3, y, LARGE - 8, 1, b + 1); p:plaque(LARGE - 5, y, 1, 1, b + 2)
            end
            if l.coche then for c = 0, 1 do p:dessus(4 + c, y, planches.CASES.coche + l.coche * 2 + c) end end
            p:txt(3 + l.x, y, l.texte, l.couleur)
        end }
    local y = p.h - 4
    p:bouton{ x = 2, y = y, w = 16, texte = t(f, 'Sommaire', 'Contents'), agir = function() f:ouvrir_chap(nil) end }
    if f.suivante then p:bouton{ x = 20, y = y, w = 20, texte = t(f, 'Continuer', 'Continue'), style = 'vert', agir = function() f:reprendre() end }
    elseif f.a_valider then p:bouton{ x = 20, y = y, w = 20, texte = t(f, 'C\'est fait', 'Done'), style = 'vert', agir = function() f:valider() end }
    elseif not f.etat then p:centre(19, y + 1, 22, t(f, 'se coche toute seule', 'checks itself'), 'gris') end
    if not f.etat then p:bouton{ x = LARGE - 18, y = y, w = 16, texte = f.sur and t(f, 'Vraiment ?', 'Really?') or t(f, 'Passer', 'Skip'), style = f.sur and 'rouge' or 'bouton', agir = function() f:passer() end } end
end

-- Lexique : { titre } ou { mot, sens } ou { mot, jeu = couleur du jeu }
local function lignes_lexique(f)
    local l = {}
    for _, e in ipairs(f.lexique) do
        if e.titre then
            if #l > 0 then l[#l + 1] = {} end
            l[#l + 1] = { titre = e.titre }
        else
            for i, s in ipairs(V.plier(e[2] or '', LARGE - 26)) do l[#l + 1] = { mot = i == 1 and e[1] or nil, sens = s, jeu = e.jeu } end
        end
    end
    return l
end
local function lexique(f, p)
    f.lignes_lexique = f.lignes_lexique or lignes_lexique(f)
    p:cadre(2, 4, LARGE - 4, p.h - 9, 'comptoir')
    p:liste{ cle = 'lexique', x = 3, y = 5, w = LARGE - 6, h = p.h - 11, n = #f.lignes_lexique, haut = 1, ecart = 0, nu = function() return true end,
        dessin = function(i, x, y)
            local l = f.lignes_lexique[i]
            if l.titre then p:txt(x, y, l.titre, 'or')
            elseif l.jeu then p:lettres_jeu(x + 2, y, l.mot, l.jeu)
            else
                if l.mot then p:txt(x + 2, y, l.mot, 'orange') end
                if l.sens then p:txt(x + 17, y, l.sens, 'creme') end
            end
        end }
    p:bouton{ x = 2, y = p.h - 4, w = 16, texte = t(f, 'Sommaire', 'Contents'), agir = function() f:ouvrir_chap(nil) end }
end

local PAGES = { mode = page_mode, sommaire = sommaire, quete = quete, lexique = lexique }
function panneau(f, p)
    if f.page == 'reduit' then
        return p:bouton{ x = 0, y = 0, w = p.w, texte = t(f, 'Quêtes', 'Quests') .. (f.reste > 0 and ' ' .. f.reste or ''), icone = 'parchemin', agir = function() f:reduire(false) end }
    end
    p:cadre(0, 0, p.w, p.h, 'fenetre')
    p:cadre(13, 0, LARGE - 26, 3, 'planche')
    p:centre(14, 1, LARGE - 28, f.nom or f.page == 'lexique' and t(f, 'Lexique', 'Glossary') or t(f, 'Quêtes', 'Quests'), 'or')
    if f.page ~= 'mode' then p:signe(2, 1, 'question', function() f:basculer_lexique() end) end
    p:signe(LARGE - 11, 1, 'moins', function() f:reduire(true) end)
    p:signe(LARGE - 6, 1, 'croix', function() f:fermer() end)
    PAGES[f.page](f, p)
end

-- Question posée une seule fois : garder ou couper les fenêtres d'aide du jeu. f : { en, repondre(couper) }
function astuces(f, p)
    p:grande_icone(3, 5, 'livre')
    p:para(14, 5, p.w - 17, t(f, 'Couper les astuces du jeu ? Ce sont les fenêtres d\'aide qui s\'ouvrent, par exemple, quand vous cliquez sur Zones. Vous les retrouverez à tout moment avec le bouton Aide.',
        'Turn off the game\'s tips? These are the help windows that open, for example, when you click Zones. You can get them back at any time with the Help button.'), 'creme', 6)
    p:bouton{ x = 3, y = 12, w = 25, texte = t(f, 'Oui, les couper', 'Yes, turn them off'), style = 'vert', agir = function() f:repondre(true) end }
    p:bouton{ x = p.w - 28, y = 12, w = 25, texte = t(f, 'Non, les garder', 'No, keep them'), agir = function() f:repondre(false) end }
end
