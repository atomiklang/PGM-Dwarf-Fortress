-- TradFr — dessin de la fenêtre « Préparations » : enregistrer ses objets de départ sous un nom, ou en reprendre.
--@module = true

local VT = reqscript('tradfr/socle/vitrine')
local texte = VT.texte
local function T(fr, en) return { fr = fr, en = en } end

-- f : { liste[] = { nom, sortes }, choisi, message = { texte, couleur } } ; actions choisir(i), charger(), sauver() ; f.etat.nom : le nom tapé.
function preparations(f, p)
    p:txt(3, 4, texte(T('Vos préparations', 'Your loadouts')), 'or')
    p:liste{ cle = 'presets', x = 2, y = 6, w = 40, h = 27, n = #f.liste, haut = 3, choisi = f.choisi, agir = function(i) f:choisir(i) end,
        dessin = function(i, x, y, w, choisi)
            local l = f.liste[i]
            p:icone(x, y, 'chariot')
            p:txt(x + 6, y, l.nom, choisi and 'or' or 'creme', w - 7)
            p:txt(x + 6, y + 1, l.sortes .. ' ' .. texte(T("sortes d'objets", 'kinds of items')) .. (l.betes and l.betes > 0 and ', ' .. l.betes .. ' ' .. texte(T('bêtes', 'animals')) or ''), 'gris')
        end }
    if #f.liste == 0 then p:para(4, 8, 34, texte(T('Rien pour le moment. Choisissez vos objets, donnez un nom à droite et enregistrez : vous les retrouverez dans vos prochaines parties.',
        'Nothing yet. Pick your items, type a name on the right and save: you will find them again in your next games.')), 'gris') end
    p:cadre(44, 4, 32, 12, 'comptoir')
    p:icone(46, 5, 'chariot')
    p:txt(51, 6, texte(T('Reprendre', 'Load')), 'or')
    p:para(46, 8, 28, f.liste[f.choisi or 0] and f.liste[f.choisi].nom or texte(T('Choisissez à gauche.', 'Pick one on the left.')), f.choisi and 'creme' or 'gris', 2)
    p:bouton{ x = 46, y = 11, w = 28, h = 4, grand = true, texte = texte(T('CHARGER', 'LOAD')), style = 'vert', actif = f.choisi ~= nil, agir = function() f:charger() end }
    p:cadre(44, 17, 32, 16, 'comptoir')
    p:icone(46, 18, 'parchemin')
    p:txt(51, 19, texte(T('Enregistrer', 'Save')), 'or')
    p:para(46, 21, 28, texte(T('Garde vos nains, objets et animaux.', 'Keeps your dwarves, items and animals.')), 'gris', 2)
    p:saisie(46, 24, 28, 'nom', texte(T('Nom', 'Name')))
    local nom = f.etat.nom or ''
    p:bouton{ x = 46, y = 28, w = 28, h = 4, grand = true, texte = texte(f:existe(nom) and T('REMPLACER', 'REPLACE') or T('SAUVER', 'SAVE')), style = f:existe(nom) and 'rouge' or 'vert', actif = nom:match('%S') ~= nil, agir = function() f:sauver() end }
    if f.message then p:para(3, 34, p.w - 6, f.message[1], f.message[2], 3) end
end
