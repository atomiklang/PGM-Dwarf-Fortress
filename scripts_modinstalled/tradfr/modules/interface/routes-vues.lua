-- TradFr — onglet « Routes » de l'écran Royaume : trajet vers chaque ville utile, dangers, route et murailles.
-- Rien n'est calculé ici : la fenêtre (gui/tradfr-royaume) prépare `f`.
--@module = true

local VT = reqscript('tradfr/socle/vitrine')
local R = reqscript('tradfr/modules/interface/royaume-vues')
local texte, T, nom, jours = VT.texte, R.T, R.nom, R.jours
SORTES = {
    camp = { 'crane', T('camp de bandits', 'bandit camp') }, taniere = { 'patte', T('tanière', 'lair') }, ennemi = { 'epees', T('ville ennemie', 'enemy town') },
}
local function teinte(r) return r >= 30 and 'rouge' or r >= 10 and 'orange' or 'vert' end
local function etat(v) return v.sursis and T('à entretenir !', 'needs upkeep!') or v.etat == 'faite' and T('route', 'road') or v.etat == 'chantier' and T('en chantier', 'under way') or T('chemin', 'track') end

function routes(f, p)
    if #f.trajets == 0 then
        return R.cadre_vide(p, 'chariot', T('Aucun convoi à protéger', 'No convoy to protect'), T('Les routes relient votre fort à vos villes et aux peuples avec qui vous commercez.', 'Roads link your fort to your towns and to the peoples you trade with.'))
    end
    p:txt(3, 8, texte(T('Vos trajets', 'Your routes')), 'or')
    p:liste{ cle = 'trajets', x = 2, y = 10, w = 34, h = 34, n = #f.trajets, haut = 3, choisi = f:rang(f.trajets, f.trajet and f.trajet.id, 'id'), agir = function(i) f:choisir_route(f.trajets[i].id) end,
        dessin = function(i, x, y, w, choisi)
            local v = f.trajets[i]
            p:icone(x, y, v.a_nous and 'villes' or f:ecu(v.civ))
            p:txt(x + 5, y, nom(v.nom, w - 5), choisi and 'creme' or 'gris')
            p:txt(x + 5, y + 1, texte(T('risque ', 'risk ')) .. v.risque .. ' %', teinte(v.risque))
            p:txt(x + 5, y + 2, texte(etat(v)), v.sursis and 'rouge' or v.etat == 'faite' and 'vert' or 'gris')
        end }
    local v = f.trajet
    if not v then return end
    -- le trajet, du fort à la ville, avec ses dangers
    p:cadre(37, 8, 73, 13, 'comptoir')
    p:txt(39, 9, nom(v.nom, 45), 'or')
    p:droite(108, 9, v.jours .. ' ' .. texte(v.jours > 1 and T('jours', 'days') or T('jour', 'day')), 'creme')
    p:icone(39, 13, 'villes')
    p:icone(104, 13, v.a_nous and 'villes' or f:ecu(v.civ))
    p:route(43, 14, 61, v.etat == 'faite' and 1 or v.etat == 'chantier' and v.avance or 0)
    local pris = {}
    for _, d in ipairs(v.dangers) do
        local x = 44 + math.floor(d.part * 11 + 0.5) * 5
        if not pris[x] then
            pris[x] = true
            p:icone(x, d.mur == 'fait' and 13 or 11, d.mur == 'fait' and 'mur' or SORTES[d.sorte][1])
        end
    end
    p:txt(39, 18, texte(T('Risque d\'attaque', 'Risk of attack')), 'gris')
    p:barre(56, 18, 30, v.risque / 60, v.risque >= 30 and 'rouge' or v.risque >= 10 and 'jaune' or 'vert')
    p:txt(87, 18, v.risque .. ' %', teinte(v.risque))
    p:txt(39, 19, texte(T('Une attaque emporte la moitié du convoi, parfois tout.', 'An attack takes half the convoy, sometimes all of it.')), 'sombre')
    -- la route
    p:cadre(37, 22, 33, 22, 'comptoir')
    p:grande_icone(39, 23, 'route')
    p:txt(48, 24, texte(T('La route', 'The road')), 'or')
    p:txt(48, 25, texte(etat(v)), v.sursis and 'rouge' or v.etat == 'faite' and 'vert' or 'gris')
    if v.etat == 'aucune' then
        p:txt(39, 30, texte(T('Trajet', 'Trip')), 'gris'); p:droite(68, 30, v.jours .. ' ' .. string.char(26) .. ' ' .. v.apres.jours .. texte(T(' j', ' d')), 'vert')
        p:txt(39, 31, texte(T('Risque', 'Risk')), 'gris'); p:droite(68, 31, v.risque .. ' ' .. string.char(26) .. ' ' .. v.apres.risque .. ' %', 'vert')
        p:txt(39, 33, texte(T('Pierres', 'Stones')), 'gris'); p:droite(68, 33, v.pierres, f.pierres >= v.pierres and 'creme' or 'rouge')
        p:txt(39, 34, texte(T('Chantier', 'Building time')), 'gris'); p:droite(68, 34, v.chantier .. texte(T(' jours', ' days')), 'creme')
        p:txt(39, 35, texte(T('Pierres libres', 'Free stones')), 'gris'); p:droite(68, 35, f.pierres, 'gris')
        p:bouton{ x = 39, y = 39, w = 29, h = 4, grand = true, texte = texte(T('CONSTRUIRE', 'BUILD')), style = 'vert', actif = f.pierres >= v.pierres and not v.non, agir = function() f:construire() end,
            aide = texte(v.non or T('Pierres et blocs ordinaires du fort. Minerais et pierres réservées ne sont jamais pris.', 'Ordinary stone and blocks from the fort. Ores and reserved stone are never taken.')) }
    elseif v.etat == 'chantier' then
        p:barre(39, 31, 29, v.avance, 'jaune')
        p:centre(39, 32, 29, texte(T('finie : ', 'ready: ')) .. jours(v.reste), 'creme')
    else
        p:para(39, 30, 29, texte(T('Trajets deux fois plus courts, attaques deux fois plus rares.', 'Trips take half the time, attacks are half as likely.')), 'creme', 4)
        p:para(39, 35, 29, texte(T('Entretien : ', 'Upkeep: ')) .. v.entretien .. texte(T(' pierres au nouvel an.', ' stones every new year.')), 'gris', 2)
        if v.sursis then p:para(39, 38, 29, texte(T('Il manque de la pierre : la route sera perdue à la fin de la saison.', 'Stone is missing: the road will be lost when the season ends.')), 'rouge', 4) end
    end
    -- les dangers
    p:cadre(71, 22, 39, 22, 'comptoir')
    p:txt(73, 23, texte(T('Dangers du chemin', 'Dangers on the way')), 'or')
    if #v.dangers == 0 then p:para(73, 26, 35, texte(T('Aucun danger connu : ce trajet est sûr.', 'No known danger: this trip is safe.')), 'vert', 3) return end
    p:liste{ cle = 'dangers', x = 72, y = 25, w = 37, h = 16, n = #v.dangers, haut = 3,
        dessin = function(i, x, y, w)
            local d = v.dangers[i]
            p:icone(x, y, d.mur == 'fait' and 'mur' or SORTES[d.sorte][1])
            p:txt(x + 5, y, nom(d.nom, w - 5), d.mur == 'fait' and 'gris' or 'creme')
            p:txt(x + 5, y + 1, texte(SORTES[d.sorte][2]), 'gris', w - 5)
            if d.mur == 'fait' then p:txt(x + 5, y + 2, texte(T('muraille debout', 'wall standing')), 'vert')
            elseif d.mur then p:txt(x + 5, y + 2, texte(T('muraille : ', 'wall: ')) .. jours(d.reste), 'orange')
            else p:bouton{ x = x + 5, y = y + 2, w = 14, h = 1, texte = texte(T('Murailler', 'Build wall')), actif = f.pierres >= f.mur.pierres and not f.non_mur, agir = function() f:murer(d.id) end, aide = f.non_mur and texte(f.non_mur) or nil } end
        end }
    p:txt(73, 42, texte(T('Une muraille : ', 'One wall: ')) .. f.mur.pierres .. texte(T(' pierres, ', ' stones, ')) .. f.mur.jours .. texte(T(' jours.', ' days.')), f.pierres >= f.mur.pierres and 'gris' or 'rouge')
end
