-- TradFr — dessin de la fenêtre des alertes : cinq pages, les types à gauche, les évènements à droite.
--@module = true

local VT = reqscript('tradfr/socle/vitrine')
local texte = VT.texte
local function T(fr, en) return { fr = fr, en = en } end
PAGES = {
    { cat = 'combat', icone = 'epees', nom = T('Combat', 'Combat'), gauche = T('Combattants', 'Fighters'), vide = T('Aucun combat récent.', 'No recent fight.') },
    { cat = 'prio', icone = 'danger', nom = T('Prioritaires', 'Priority'), gauche = T('Types', 'Types'),
        vide = T('Aucun type prioritaire. Dans « Normales », choisissez un type puis allumez « Prioritaire ».', 'No priority type. In Normal, pick a type, then switch Priority on.') },
    { cat = 'normal', icone = 'cloche', nom = T('Normales', 'Normal'), gauche = T('Types', 'Types'), vide = T('Aucune alerte pour le moment.', 'No alert yet.') },
    { cat = 'monde', icone = 'carte', nom = T('Monde', 'World'), gauche = T('Sujets', 'Topics'),
        vide = T('Aucune nouvelle. Convois, guerres, émissaires et villes prises arriveront ici.', 'No news. Convoys, wars, envoys and captured towns will show up here.') },
    { cat = 'muet', icone = 'lune', nom = T('Silencieuses', 'Silent'), gauche = T('Types', 'Types'),
        vide = T('Aucun type silencieux. Choisissez un type puis allumez « Silencieux ».', 'No silent type. Pick a type, then switch Silent on.') },
}
-- Couleurs du jeu (0 à 15) -> celles de nos fenêtres.
local COULEURS = { [0] = 'gris', 'bleu', 'vert', 'bleu', 'rouge', 'orange', 'or', 'creme', 'gris', 'bleu', 'vert', 'bleu', 'rouge', 'orange', 'or', 'creme' }

-- Évènements -> lignes à l'écran ; une ligne vide entre deux évènements. evenements : { lignes = { { text, pen } } }.
function mettre_en_lignes(evenements, large)
    local l = {}
    for k, e in ipairs(evenements) do
        if k > 1 then l[#l + 1] = {} end
        for _, x in ipairs(e.lignes) do
            for _, s in ipairs(VT.plier(x.text, large)) do l[#l + 1] = { texte = s, couleur = COULEURS[x.pen] or 'creme', evenement = k, premiere = #l == 0 or l[#l].evenement ~= k } end
        end
    end
    return l
end

local function reglage(f, p, x, nom, quoi, aide)
    local on = f:etat_type(quoi)
    local t = texte(nom)
    local d = p:zone(x, 9, #t + 4, 1, function() f:basculer(quoi) end, texte(aide))
    p:mini_interrupteur(x, 9, on)
    p:txt(x + 4, 9, t, d and 'or' or on and 'creme' or 'gris')
end

-- f : { page, comptes[cat] = { n, nonlu }, gauche[] = { nom, detail, couleur, icone }, choisi, sujet, lignes, evenement, localisable, message, type } + actions.
function alertes(f, p)
    local onglets, page = {}, PAGES[f.page]
    for i, o in ipairs(PAGES) do
        local c = f.comptes[o.cat]
        onglets[i] = { nom = o.nom, icone = o.icone, vif = c[2] > 0, detail = c[2] > 0 and T(c[2] .. (c[2] > 1 and ' nouvelles' or ' nouvelle'), c[2] .. ' new') or c[1] == 0 and T('rien', 'nothing') or T(c[1] .. ' en tout', c[1] .. ' in all') }
    end
    p:onglets(onglets, f.page, function(i) f:changer_page(PAGES[i].cat) end)
    if #f.gauche == 0 then
        p:cadre(24, 15, p.w - 48, 12, 'comptoir')
        p:grande_icone(28, 18, page.icone)
        return p:para(40, 19, p.w - 68, texte(page.vide), 'creme', 5)
    end
    p:txt(3, 9, texte(page.gauche), 'or')
    p:liste{ cle = 'gauche', x = 2, y = 11, w = 34, h = 26, n = #f.gauche, haut = 2, choisi = f.choisi, agir = function(i) f:choisir(i) end,
        dessin = function(i, x, y, w, choisi)
            local g = f.gauche[i]
            p:txt(x + 1, y, g.nom, choisi and 'or' or g.couleur or 'creme', w - 2)
            p:txt(x + 1, y + 1, g.detail, 'gris', w - 2)
        end }
    p:txt(39, 9, f.sujet, 'or', f.type and p.w - 80 or p.w - 42)
    if f.type then   -- nos sujets et les combattants n'ont ni priorité ni silence
        reglage(f, p, p.w - 36, T('Prioritaire', 'Priority'), 'prio', T('Ce type d\'alerte ira dans la page « Prioritaires ».', 'This type of alert will go to the Priority page.'))
        reglage(f, p, p.w - 18, T('Silencieux', 'Silent'), 'muet', T('Ce type d\'alerte n\'arrêtera plus le jeu et ne déplacera plus la vue.', 'This type of alert will no longer pause the game or move the view.'))
    end
    p:cadre(37, 10, p.w - 39, 27, 'comptoir')
    p:liste{ cle = 'droite', x = 38, y = 11, w = p.w - 41, h = 25, n = #f.lignes, haut = 1, ecart = 0, nu = function(i) return not f.lignes[i].evenement end,
        choisi = function(i) return f.lignes[i].evenement == f.evenement end, agir = function(i) f:choisir_evenement(f.lignes[i].evenement) end,
        dessin = function(i, x, y)
            local l = f.lignes[i]
            if l.texte then p:txt(x + 1, y, l.texte, l.couleur) end
        end }
    local b, combat = { y = 38 }, page.cat == 'combat'
    local function bouton(x, w, nom, agir, style, actif, aide) p:bouton{ x = x, y = b.y, w = w, texte = texte(nom), style = style, actif = actif, agir = agir, aide = aide and texte(aide) } end
    if combat then bouton(2, 16, T('Suivre', 'Follow'), function() f:suivre() end, 'vert', true, T('La vue suit ce combattant.', 'The view follows this fighter.')) end
    bouton(37, 18, T('Localiser', 'Locate'), function() f:localiser() end, 'vert', f.localisable, T('Montre l\'endroit sur la carte.', 'Shows the place on the map.'))
    bouton(p.w - 52, 18, T('Effacer celle-ci', 'Clear this one'), function() f:effacer('une') end, nil, f.evenement ~= nil)
    bouton(p.w - 33, 15, combat and T('Effacer', 'Clear') or page.cat == 'monde' and T('Ce sujet', 'This topic') or T('Ce type', 'This type'), function() f:effacer('type') end, nil, true, T('Efface toute la liste de droite.', 'Clears the whole list on the right.'))
    bouton(p.w - 17, 15, T('Tout effacer', 'Clear all'), function() f:effacer('tout') end, 'rouge', true, T('Vide toute cette page.', 'Empties this whole page.'))
    local s = p.aide or f.message
    if s then p:centre(2, 41, p.w - 4, s, p.aide and 'gris' or 'vert') end
end
