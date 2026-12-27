-- TradFr — dessin de la fenêtre « Options PGM » : une ligne par option, un interrupteur, une phrase d'explication.
--@module = true

local VT = reqscript('tradfr/socle/vitrine')
local texte = VT.texte
local function T(fr, en) return { fr = fr, en = en } end
ICONES = { gameplay = 'epees', interface = 'oeil', graphismes = 'soleil', musique = 'note' }

-- f : { onglets, onglet, lignes, message, langue } et les actions choisir_onglet(i), changer_langue(), basculer(ligne).
function options(f, p)
    p:onglets(f.onglets, f.onglet, function(i) f:choisir_onglet(i) end)
    p:bouton{ x = 2, y = 0, w = 13, texte = f.langue == 'fr' and 'Fran\135ais' or 'English', agir = function() f:changer_langue() end, aide = texte(T('Passer PGM en anglais.', 'Switch PGM to French.')) }
    local montree
    p:liste{ cle = 'options' .. f.onglet, x = 2, y = 8, w = p.w - 4, h = p.h - 13, n = #f.lignes, haut = 2, nu = function(i) return f.lignes[i].titre end, agir = function(i) f:basculer(f.lignes[i]) end,
        dessin = function(i, x, y, w, _, survol)
            local l = f.lignes[i]
            if l.titre then
                local fin = p:txt(x, y + 1, texte(l.texte), 'or')
                return p:ligne(fin + 1, y + 1, x + w - fin - 1)
            end
            if survol then montree = l end
            local d = l.retrait and 5 or 1
            p:txt(x + d, y, texte(l.texte), l.erreur and 'rouge' or l.coche == false and 'gris' or 'creme', w - d - 14)
            if not l.retrait or l.erreur then
                local lignes = VT.plier(texte(l.aide), w - d - 11)
                p:txt(x + d, y + 1, lignes[1] .. (lignes[2] and '...' or ''), l.erreur and 'orange' or 'gris')
            end
            if l.coche ~= nil then p:interrupteur(x + w - 6, y, l.coche)
            else p:droite(x + w - 1, y, texte(l.relancer and T('relancer', 'restart') or T('changer', 'change')), survol and 'or' or 'gris') end
        end }
    p:cadre(2, p.h - 5, p.w - 4, 4, 'creux')
    local s, c = p.aide or montree and texte(montree.aide), 'creme'
    if not s and f.message then s, c = f.message, 'or' end
    p:para(4, p.h - 4, p.w - 8, s or texte(T('Passez la souris sur une option pour savoir ce qu\'elle fait. Un clic la change.', 'Hover an option to see what it does. Click to change it.')), s and c or 'sombre', 2)
end
