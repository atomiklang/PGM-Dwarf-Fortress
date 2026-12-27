-- TradFr — onglet « Missions » de l'écran Royaume : demandes des voisins, ce qu'il faut envoyer, prime, compagnie libre.
-- Rien n'est calculé ici : la fenêtre (gui/tradfr-royaume) prépare `f`.
--@module = true

local VT = reqscript('tradfr/socle/vitrine')
local R = reqscript('tradfr/modules/interface/royaume-vues')
local texte, T, nom, jours, signe = VT.texte, R.T, R.nom, R.jours, R.signe
local VALEUR = string.char(15)
SORTES = {
    camp = { 'crane', T('Chasser des bandits', 'Drive out bandits') }, taniere = { 'patte', T('Tuer une bête', 'Slay a beast') },
    renfort = { 'alliance', T('Aider un allié en guerre', 'Help an ally at war') }, mercenaire = { 'piece', T('Raid sous contrat', 'Hired raid') },
}
local RISQUES = { { T('faible', 'low'), 'vert' }, { T('moyen', 'medium'), 'orange' }, { T('élevé', 'high'), 'rouge' } }
local NIVEAUX = { [2] = T('débutants entraînés', 'trained beginners'), [5] = T('soldats confirmés', 'seasoned soldiers'), [9] = T('combattants d\'élite', 'elite fighters') }
local function recit(m)
    local client, ville, cible = nom(m.nom_client, 30), nom(m.nom_ville, 26), nom(m.nom_cible, 26)
    local t = m.sorte == 'camp' and T('Des bandits installés à %c menacent %v, village de %p. Rasez leur camp.', 'Bandits at %c threaten %v, a village of %p. Raze their camp.')
        or m.sorte == 'taniere' and T('Une bête rôde près de %v, village de %p. Tuez-la dans sa tanière, %c.', 'A beast prowls near %v, a village of %p. Slay it in its lair, %c.')
        or m.sorte == 'renfort' and T('%p, votre allié, est en guerre contre %e. Frappez leur ville, %c.', '%p, your ally, is at war with %e. Strike their town, %c.')
        or T('%p vous paie pour un raid sur %c, ville de %e. Vos soldats pillent et rentrent.', '%p pays you to raid %c, a town of %e. Your soldiers plunder and return.')
    local v = { c = cible, v = ville, p = client, e = nom(m.nom_contre, 30) }
    return (texte(t):gsub('%%(%a)', function(k) return v[k] end))
end
local function etat(m) return m.en_route and T('troupe en route', 'troop on its way') or m.etat == 'acceptee' and T('acceptée', 'accepted') or T('nouvelle demande', 'new request') end

local function compagnie(f, p)
    p:cadre(81, 24, 29, 20, 'comptoir')
    p:icone(83, 25, 'libre')
    p:txt(88, 25, texte(T('Compagnie libre', 'Free company')), 'or')
    p:txt(88, 26, texte(f.libre and T('en service', 'on duty') or T('non', 'no')), f.libre and 'vert' or 'gris')
    p:para(83, 29, 25, texte(T('Neutre avec tous : même ceux qui vous aiment peu vous paient, un quart de plus, et un raid sous contrat ne vous met pas en guerre. Les relations gagnent moitié moins.',
        'Neutral with all: even those who dislike you will pay, rewards +25%, and a hired raid does not put you at war. Relations grow half as fast.')), 'gris', 10)
    if f.non_libre and not f.libre then p:para(83, 39, 25, texte(f.non_libre), 'orange', 4) return end
    p:bouton{ x = 83, y = 40, w = 25, texte = texte(f.libre and T('Quitter ce rôle', 'Leave this role') or T('Se louer à tous', 'Hire out to all')), style = f.libre and 'bouton' or 'vert', agir = function() f:compagnie() end }
end
function missions(f, p)
    p:txt(3, 8, texte(T('Demandes des voisins', 'Requests')), 'or')
    compagnie(f, p)
    local m = f.mission
    if not m then
        p:cadre(2, 10, 77, 34, 'comptoir')
        p:grande_icone(7, 14, 'bouclier')
        p:txt(18, 15, texte(T('Personne n\'a besoin de vous', 'Nobody needs you')), 'or')
        p:para(18, 17, 56, texte(T('Vos voisins demandent de l\'aide de temps en temps : un camp de bandits, une bête, une guerre. Une demande arrive au plus par saison.',
            'Your neighbours ask for help from time to time: a bandit camp, a beast, a war. At most one request comes each season.')), 'gris', 6)
        p:cadre(81, 8, 29, 15, 'comptoir')
        p:para(83, 10, 25, texte(T('Vos escouades partent pour de vrai : gardez de quoi défendre le fort.', 'Your squads really leave: keep enough to defend the fort.')), 'orange', 6)
        return
    end
    p:liste{ cle = 'missions', x = 2, y = 10, w = 34, h = 34, n = #f.missions, haut = 3, choisi = f:rang(f.missions, m.id, 'id'), agir = function(i) f:choisir_mission(f.missions[i].id) end,
        dessin = function(i, x, y, w, choisi)
            local v = f.missions[i]
            p:icone(x, y, SORTES[v.sorte][1])
            p:txt(x + 5, y, texte(SORTES[v.sorte][2]), choisi and 'creme' or 'gris', w - 5)
            p:txt(x + 5, y + 1, nom(v.nom_client, w - 5), 'gris')
            p:txt(x + 5, y + 2, texte(etat(v)), v.en_route and 'vert' or v.etat == 'offre' and 'orange' or 'creme')
        end }
    -- la demande
    p:cadre(37, 8, 73, 15, 'comptoir')
    p:cadre(39, 9, 10, 6, 'creux')
    p:grande_icone(40, 9, SORTES[m.sorte][1])
    p:txt(51, 9, texte(SORTES[m.sorte][2]), 'or')
    p:para(51, 11, 57, recit(m), 'creme', 4)
    local bete = m.sorte == 'taniere' and m.nom_bete
    if bete then p:txt(51, 15, texte(T('La bête : ', 'The beast: ')) .. bete, 'orange', 57) end
    p:icone(39, 18, f:ecu(m.client))
    p:txt(44, 19, nom(m.nom_client, 26), 'gris')
    p:icone(72, 18, 'piece')
    p:grand(77, 18, m.prime .. VALEUR, 'or')
    p:txt(92, 18, texte(T('relation ', 'relation ')) .. signe(m.gain), 'vert')
    if m.sorte == 'mercenaire' then p:txt(77, 20, nom(m.nom_contre, 24) .. ' ' .. f.contre, 'orange', 32)
    elseif m.sorte == 'renfort' then p:txt(77, 20, texte(T('Vous entrez en guerre !', 'You join the war!')), 'rouge') end
    -- ce qu'il faut envoyer
    p:cadre(37, 24, 43, 20, 'comptoir')
    p:icone(39, 25, 'casque')
    p:txt(44, 26, texte(T('Il vous faudra', 'What you need')), 'or')
    local function ligne(y, a, b, c) p:txt(39, y, texte(a), 'gris'); p:droite(78, y, b, c or 'creme') end
    ligne(29, T('Soldats conseillés', 'Advised soldiers'), m.soldats)
    ligne(30, T('Niveau', 'Level'), texte(NIVEAUX[m.niveau]))
    ligne(31, T('Ennemis estimés', 'Estimated enemies'), m.sorte == 'taniere' and texte(T('une bête', 'one beast')) or '~' .. m.force)
    ligne(32, T('Distance', 'Distance'), m.distance .. ' ' .. texte(T('cases', 'tiles')))
    ligne(33, T('Risque', 'Risk'), texte(RISQUES[m.risque][1]), RISQUES[m.risque][2])
    if m.etat == 'acceptee' then ligne(34, T('Temps restant', 'Time left'), jours(m.reste), m.reste <= 28 and 'rouge' or 'creme') end
    if m.etat == 'offre' then
        p:para(39, 36, 39, texte(T('Vous aurez un an. Promettre puis oublier : relation -8.', 'You will have a year. Promise then forget: relation -8.')), 'gris', 2)
        p:bouton{ x = 39, y = 39, w = 21, h = 4, grand = true, texte = texte(T('ACCEPTER', 'ACCEPT')), style = 'vert', actif = not m.non, agir = function() f:accepter_mission() end, aide = m.non and texte(m.non) or nil }
        p:bouton{ x = 62, y = 40, w = 16, texte = texte(T('Refuser', 'Decline')), style = 'rouge', agir = function() f:refuser_mission() end, aide = texte(T('Refuser ne coûte rien.', 'Declining costs nothing.')) }
    elseif m.en_route then p:para(39, 37, 39, texte(T('Votre troupe est partie. La prime arrive au dépôt à son retour, si la menace est levée.', 'Your troop has left. The reward reaches the depot on its return, if the threat is gone.')), 'vert', 4)
    else
        p:para(39, 36, 39, texte(T('La page de mission du jeu s\'ouvrira : cochez-y vos escouades.', "The game's mission page will open: tick your squads there.")), 'gris', 2)
        p:bouton{ x = 39, y = 39, w = 39, h = 4, grand = true, texte = texte(T('ENVOYER', 'SEND')), style = 'vert', actif = not f.occupe, agir = function() f:partir() end }
    end
end
