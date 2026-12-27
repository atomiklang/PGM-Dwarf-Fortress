-- TradFr — dessin de l'écran « Royaume » : quatre vues (voisins, villes, commerce, attaque) de 112 x 46 cases.
-- Rien n'est calculé ici : la fenêtre (gui/tradfr-royaume) prépare `f`, les vues le montrent et rappellent ses actions.
--@module = true

local VT = reqscript('tradfr/socle/vitrine')
local texte = VT.texte
function T(fr, en) return { fr = fr, en = en } end

ETATS = { paix = T('en paix', 'at peace'), guerre = T('en guerre', 'at war'), alliee = T('allié', 'ally') }
ACTES = {
    { id = 'alliance', icone = 'alliance', court = T('Alliance', 'Alliance'), nom = T('Proposer une alliance', 'Propose an alliance'), si = { paix = true } },
    { id = 'contact', icone = 'contact', court = T('Contact', 'Contact'), nom = T('Prendre contact', 'Make contact'), si = { paix = true, alliee = true } },
    { id = 'commerce', icone = 'balance', court = T('Commerce', 'Trade'), nom = T('Développer le commerce', 'Improve trade'), si = { paix = true, alliee = true } },
    { id = 'paix', icone = 'paix', court = T('Paix', 'Peace'), nom = T('Demander la paix', 'Ask for peace'), si = { guerre = true } },
    { id = 'guerre', icone = 'epees', court = T('Guerre', 'War'), nom = T('Déclarer la guerre', 'Declare war'), si = { paix = true, alliee = true } },
}
NOM_ACTE = {}
for _, a in ipairs(ACTES) do NOM_ACTE[a.id] = a.nom end
MOTIFS = {
    guerre_cible = T('vous leur avez déclaré la guerre', 'you declared war on them'), guerre_subie = T('ils vous ont déclaré la guerre', 'they declared war on you'),
    guerre_allie = T('guerre à leur allié : %s', 'war on their ally: %s'), guerre_ennemi = T('guerre à leur ennemi : %s', 'war on their enemy: %s'),
    alliance_cible = T('votre alliance', 'your alliance'), alliance_allie = T('allié avec leur allié : %s', 'allied with their ally: %s'),
    alliance_ennemi = T('allié avec leur ennemi : %s', 'allied with their enemy: %s'), paix_cible = T('paix signée', 'peace signed'),
    contact_cible = T('premier contact', 'first contact'), commerce_cible = T('commerce développé', 'improved trade'), caravane = T('caravane satisfaite', 'satisfied caravan'),
    pret = T('prêt rendu', 'loan repaid'), pret_manque = T('prêt jamais rendu', 'loan never repaid'),
    mission = T('mission réussie', 'mission accomplished'), mission_manque = T('mission manquée', 'mission failed'), mission_contre = T('attaqués pour le compte d\'un autre', 'attacked on behalf of others'),
    contrat = T('contrat tenu', 'contract fulfilled'), contrat_manque = T('contrat manqué', 'contract missed'),
}
CHOIX = {
    equilibre = { 'balance', T('Équilibré', 'Balanced'), T('Un peu de tout dans le convoi.', 'A bit of everything in the convoy.') },
    metaux = { 'bars', T('Métaux', 'Metals'), T('Métaux, armes et armures.', 'Metals, weapons and armor.') },
    nourriture = { 'pain', T('Nourriture', 'Food'), T('Nourriture, sans boisson.', 'Food, without drinks.') },
    materiaux = { 'wood', T('Matériaux', 'Materials'), T('Bois, pierre, cuir et étoffe.', 'Wood, stone, leather and cloth.') },
    rien = { 'cadenas', T('Rien', 'Nothing'), T('La ville garde tout : elle vous en sera reconnaissante.', 'The town keeps everything and will be grateful.') },
}
EFFETS = {
    convoi = T('convoi demandé', 'convoy requested'), garde = T('la ville garde tout', 'the town keeps everything'), garnison = T('garnison', 'garrison'),
    gouverneur = T('talents du gouverneur', "governor's talents"), guerre = T('guerre avec leur peuple', 'war with their people'), paix = T('paix avec leur peuple', 'peace with their people'),
}
FAMILLES = {
    { 'metaux', 'bars', T('Métaux', 'Metals') }, { 'nourriture', 'pain', T('Nourriture', 'Food') },
    { 'materiaux', 'wood', T('Matériaux', 'Materials') }, { 'divers', 'crafts', T('Objets', 'Goods') },
}
BIENS = {
    bars = T('Métal', 'Metal'), weapons = T('Armes', 'Weapons'), armour = T('Armures', 'Armor'), ammunition = T('Munitions', 'Ammo'), meat = T('Viande', 'Meat'), crops = T('Récoltes', 'Crops'), cheese = T('Fromage', 'Cheese'),
    wood = T('Bois', 'Wood'), stone = T('Pierre', 'Stone'), leather = T('Cuir', 'Leather'), cloth = T('Étoffe', 'Cloth'), cut_gems = T('Gemmes', 'Gems'), crafts = T('Artisanat', 'Crafts'),
}

local VALEUR = string.char(15)   -- le signe de valeur du jeu
local FLECHE = string.char(26)
function signe(n) return n > 0 and '+' .. n or tostring(n) end
function couleur(n) return n >= 30 and 'vert' or n <= -30 and 'rouge' or 'creme' end
local function teinte_barre(n) return n >= 30 and 'vert' or n <= -30 and 'rouge' or 'jaune' end
-- Nom d'un peuple ou d'une ville : sans « The », dans la police du jeu, coupé s'il le faut.
function nom(s, max)
    s = dfhack.utf2df(s or '?'):gsub('^The ', '')
    return max and VT.couper(s, max) or s
end
-- Un nain sans son métier, et sans son surnom traduit si la place manque.
function nom_nain(s, max)
    s = (s or '?'):gsub(', [^,]*$', '')
    if #dfhack.utf2df(s) > max then s = s:gsub(' "[^"]*"', '') end
    return nom(s, max)
end
-- Première lettre en capitale, « é » de la police du jeu compris.
function maj(s) s = s:gsub('^\130', '\144'); return s:sub(1, 1):upper() .. s:sub(2) end
function jours(n)
    n = math.max(0, n)
    return texte(n == 0 and T("aujourd'hui", 'today') or n == 1 and T('demain', 'tomorrow') or T(n .. ' jours', n .. ' days'))
end
local function delai(n) n = math.max(1, n); return texte(n == 1 and T('en 1 jour', 'in 1 day') or T('en ' .. n .. ' jours', 'in ' .. n .. ' days')) end
function loin(d) return texte(T('à ' .. d .. ' cases', d .. ' tiles away')) end
function relation(p, x, y, w, n)
    p:barre(x, y, w, (n + 100) / 200, teinte_barre(n))
    p:txt(x + w + 1, y, signe(n), couleur(n))
end
function cadre_vide(p, icone, titre, explication)   -- quand il n'y a rien à montrer
    p:cadre(24, 14, 64, 14, 'comptoir')
    p:grande_icone(28, 17, icone)
    p:txt(40, 17, texte(titre), 'or', 46)
    p:para(40, 19, 45, texte(explication), 'gris', 7)
end
local function reserves(p, x, y, r)   -- quatre familles, en deux lignes de deux
    for k, fa in ipairs(FAMILLES) do
        local X, Y, n = x + (k - 1) % 2 * 17, y + math.floor((k - 1) / 2) * 4, r[fa[1]] or 0
        p:icone(X, Y, fa[2])
        p:txt(X + 5, Y, texte(fa[3]), 'gris', 11)
        p:txt(X + 5, Y + 1, n, n > 0 and 'creme' or 'sombre')
    end
end
local function consequences(p, f, x, y, w, max)
    local l = f.apercu
    if #l == 0 then p:para(x, y, w, texte(T('Aucun autre peuple ne réagira.', 'No other people will react.')), 'gris') return end
    for i, e in ipairs(l) do
        local Y, c = y + i - 1, f.monde.civs[e.id]
        if i == max and #l > max then
            local n = #l - i + 1
            p:txt(x, Y, texte(T('et ' .. n .. ' autres peuples', 'and ' .. n .. ' other peoples')), 'gris')
            break
        end
        p:txt(x, Y, nom(c and c.nom, w - 13), e.risque and 'rouge' or 'creme')
        p:droite(x + w - 7, Y, signe(e.avant), couleur(e.avant))
        p:txt(x + w - 6, Y, FLECHE, 'gris')
        p:droite(x + w, Y, signe(e.apres), couleur(e.apres))
    end
end
local function teinte_etat(e) return e == 'guerre' and 'rouge' or e == 'alliee' and 'vert' or 'gris' end
local function teinte_loyaute(v) return v.loyaute >= 70 and 'vert' or (v.gronde or v.revoltee) and 'rouge' or 'jaune' end

-- ---------- Voisins ----------
function voisins(f, p)
    p:txt(3, 8, texte(T('Vos voisins', 'Your neighbours')), 'or')
    if #f.ids == 0 then
        return cadre_vide(p, 'peuples', T('Aucun voisin connu', 'No known neighbour'), T("Votre peuple n'a encore rencontré personne dans ce monde.", 'Your people have not met anyone in this world yet.'))
    end
    p:liste{ cle = 'peuples', x = 2, y = 10, w = 34, h = 34, n = #f.ids, haut = 3, choisi = f:rang(f.ids, f.id), agir = function(i) f:choisir_peuple(f.ids[i]) end,
        dessin = function(i, x, y, w, choisi)
            local id = f.ids[i]
            local c = f.monde.civs[id]
            p:icone(x, y, f:ecu(id))
            p:txt(x + 5, y, nom(c.nom, w - 5), choisi and 'creme' or 'gris')
            relation(p, x + 5, y + 1, w - 11, f.notes[id])
            local e = p:txt(x + 5, y + 2, texte(ETATS[c.etat]), teinte_etat(c.etat))
            if f.menace == id then p:txt(e + 1, y + 2, texte(T('! menace', '! threat')), 'orange') end
        end }
    local c, n = f.monde.civs[f.id], f.notes[f.id]
    if not c then return end
    -- la fiche du peuple
    p:cadre(37, 8, 73, 14, 'comptoir')
    p:cadre(39, 9, 10, 6, 'creux')
    p:grande_icone(40, 9, f:ecu(f.id))
    p:txt(51, 9, nom(c.nom, 57), 'or')
    p:txt(51, 10, f.race, 'gris', 25)
    relation(p, 51, 12, 20, n)
    p:txt(51, 13, texte(ETATS[c.etat]), teinte_etat(c.etat))
    for i, l in ipairs(f.liens) do if i <= 4 then p:txt(39, 15 + i, l[1], l[2], 37) end end
    p:txt(78, 11, texte(T("Ce qu'ils retiennent de vous", 'What they remember of you')), 'gris', 31)
    if #f.histoire == 0 then p:txt(78, 13, texte(T('Rien pour le moment.', 'Nothing so far.')), 'sombre') end
    local y = 13
    for _, h in ipairs(f.histoire) do
        if y > 20 then break end
        p:droite(82, y, signe(h.de), h.de > 0 and 'vert' or 'rouge')
        y = y + p:para(83, y, 26, h.texte, 'creme', math.min(2, 21 - y))
    end
    -- l'émissaire
    p:txt(38, 23, texte(T('Envoyer un émissaire', 'Send an envoy')), 'or')
    for k, a in ipairs(f.actes) do
        local x, on = 37 + (k - 1) * 18, a.id == f.acte
        p:fiche(x, 24, 17, 3, on, function() f:choisir_acte(a.id) end, texte(a.nom))
        p:icone(x + 1, 24, a.icone)
        p:txt(x + 6, 25, texte(a.court), on and 'creme' or 'gris', 10)
    end
    p:cadre(37, 28, 43, 16, 'comptoir')
    p:txt(39, 29, texte(f.acte == 'guerre' and T('Conséquences', 'Consequences') or T("Si c'est accepté", 'If accepted')), 'or')
    consequences(p, f, 39, 31, 39, 12)
    p:cadre(81, 28, 29, 16, 'comptoir')
    local m = f.messagers[f.im]
    p:icone(83, 29, 'nain')
    p:txt(88, 29, texte(T('Messager', 'Messenger')), 'gris')
    if m then
        p:para(88, 30, 20, nom_nain(m.nom, 40), 'creme', 2)
        if m.en_route then p:txt(88, 32, texte(T('déjà en route', 'already away')), 'orange') end
        if #f.messagers > 1 then p:bouton{ x = 83, y = 34, w = 25, texte = texte(T('Un autre nain', 'Another dwarf')), agir = function() f:autre_messager() end } end
    else
        p:para(83, 32, 25, texte(f.poste_messager and T("Personne : nommez un messager dans l'écran Nobles.", 'Nobody: appoint a messenger in the Nobles screen.')
            or T("Personne : nommez un nain à un poste du fort, dans l'écran Nobles.", 'Nobody: appoint a dwarf to a fort position, in the Nobles screen.')), 'orange', 5)
    end
    p:bouton{ x = 83, y = 39, w = 25, h = 4, grand = true, texte = texte(T('ENVOYER', 'SEND')), style = f.acte == 'guerre' and 'rouge' or 'vert',
        actif = m ~= nil and not m.en_route and f.acte ~= nil and not f.occupe, agir = function() f:envoyer() end }
end

-- ---------- Vos villes ----------
local function convoi(p, v)
    if v.route then
        p:icone(51, 13, 'villes')
        p:route(56, 14, 34, v.route.part)
        p:icone(56 + math.floor(30 * v.route.part), 12, 'chariot')
        p:icone(91, 13, 'nain')
        p:txt(96, 13, v.route.objets .. ' ' .. texte(T('objets', 'items')), 'creme')
        p:txt(96, 14, jours(v.route.reste), 'vert')
    elseif v.revoltee then p:txt(51, 14, texte(T('Révoltée : aucun convoi avant 50 de loyauté.', 'In revolt: no convoy below 50 loyalty.')), 'rouge')
    elseif v.choix == 'rien' then p:txt(51, 14, texte(T('Aucun convoi demandé.', 'No convoy requested.')), 'gris')
    else p:txt(51, 14, texte(T('Prochain convoi à la saison prochaine.', 'Next convoy next season.')), 'creme') end
end
function villes(f, p)
    if #f.prises == 0 then
        return cadre_vide(p, 'villes', T('Aucune ville prise', 'No captured town'), T(
            "L'onglet « Attaquer » montre les villes de vos voisins. Une ville prise envoie un convoi au fort à chaque saison.",
            'The Attack tab shows the towns of your neighbours. A captured town sends your fort a convoy every season.'))
    end
    p:txt(3, 8, texte(T('Vos villes', 'Your towns')), 'or')
    p:liste{ cle = 'prises', x = 2, y = 10, w = 34, h = 34, n = #f.prises, haut = 3, choisi = f:rang(f.prises, f.ville, 'id'), agir = function(i) f:choisir_ville(f.prises[i].id) end,
        dessin = function(i, x, y, w, choisi)
            local v = f.prises[i]
            p:icone(x, y, 'villes')
            p:txt(x + 5, y, nom(v.nom, w - 5), choisi and 'creme' or 'gris')
            p:barre(x + 5, y + 1, w - 11, v.loyaute / 100, teinte_loyaute(v))
            p:txt(x + w - 5, y + 1, v.loyaute, 'creme')
            p:txt(x + 5, y + 2, texte(v.revoltee and T('révoltée !', 'in revolt!') or v.gronde and T('la ville gronde', 'restless') or T('loyauté', 'loyalty')), (v.revoltee or v.gronde) and 'rouge' or 'gris')
        end }
    local v = f.fiche_ville
    if not v then return end
    p:cadre(37, 8, 73, 9, 'comptoir')
    p:cadre(39, 9, 10, 6, 'creux')
    p:grande_icone(40, 9, 'villes')
    p:txt(51, 9, nom(v.nom, 57), 'or')
    p:txt(51, 10, v.habitants .. ' ' .. texte(T('habitants, ', 'people, ')) .. loin(v.distance), 'gris')
    if v.dirigeant then p:txt(51, 11, texte(T('Dirigée par ', 'Led by ')) .. nom(v.dirigeant), 'gris', 57) end
    convoi(p, v)
    -- loyauté
    p:cadre(37, 18, 36, 11, 'comptoir')
    p:icone(39, 19, 'coeur')
    p:txt(44, 19, texte(T('Loyauté', 'Loyalty')), 'or')
    p:barre(44, 20, 17, v.loyaute / 100, teinte_loyaute(v))
    p:txt(62, 20, v.loyaute .. ' ' .. FLECHE .. ' ' .. v.apres, v.apres < v.loyaute and 'rouge' or 'vert')
    for i, e in ipairs(v.effets) do
        if i <= 4 then
            p:droite(43, 21 + i, signe(e.de), e.de > 0 and 'vert' or 'rouge')
            p:txt(44, 21 + i, texte(EFFETS[e.motif]), 'creme', 27)
        end
    end
    if v.conseil then p:para(39, 26, 32, texte(v.conseil[1]), v.conseil[2], 2) end
    -- réserves
    p:cadre(74, 18, 36, 11, 'comptoir')
    p:txt(76, 19, texte(T('Réserves de la ville', 'Town stores')), 'or')
    reserves(p, 76, 21, v.reserves)
    -- convoi demandé
    p:txt(38, 30, texte(T('Ce que le convoi apporte', 'What the convoy brings')), 'or')
    for k, id in ipairs(f.choix) do
        local x, c, on = 37 + (k - 1) * 15, CHOIX[id], id == v.choix
        p:fiche(x, 31, 13, 5, on, function() f:regler_convoi(id) end, texte(c[3]))
        p:icone(x + 4, 31, c[1])
        p:centre(x, 34, 13, texte(c[2]), on and 'creme' or 'gris')
    end
    -- garnison
    local n = #v.garnison
    p:txt(38, 37, texte(n > 0 and T('Garnison : ' .. n .. '. Choisissez le gouverneur', 'Garrison: ' .. n .. '. Pick the governor') or T('Aucun de vos soldats sur place', 'None of your soldiers there')), 'or')
    p:liste{ cle = 'garnison', x = 37, y = 38, w = 73, h = 6, n = n, haut = 1, ecart = 0, agir = function(i) f:nommer(v.garnison[i].id) end,
        dessin = function(i, x, y, w)
            local s = v.garnison[i]
            p:txt(x + 1, y, nom(s.nom, 40), 'creme')
            p:txt(x + 43, y, texte(T('talent ', 'talent ')) .. s.talent, 'gris')
            if s.gouverneur then p:droite(x + w - 1, y, texte(T('gouverneur', 'governor')), 'or') end
        end }
end

-- ---------- Onglets ----------
function onglets(f, p, choisi)
    local rien = T('rien', 'none')
    local function n(l, vide) return #l > 0 and T(#l .. ' ', #l .. ' ') or vide end
    p:onglets({
        { nom = T('Voisins', 'Peoples'), icone = 'peuples', vif = f.menace ~= nil, detail = f.menace and T('menace !', 'threat!') or n(f.ids, rien) },
        { nom = T('Villes', 'Towns'), icone = 'villes', detail = #f.prises > 0 and T(#f.prises .. ' à vous', #f.prises .. ' yours') or T('aucune', 'none') },
        { nom = T('Commerce', 'Trade'), icone = 'balance', vif = f.a_repondre > 0, detail = f.a_repondre > 0 and T('contrat !', 'contract!') or #f.affaires > 0 and T('en cours', 'active') or rien },
        { nom = T('Routes', 'Roads'), icone = 'route', detail = T('convois', 'convoys') },
        { nom = T('Missions', 'Missions'), icone = 'bouclier', vif = f.nb_offres > 0, detail = f.nb_offres > 0 and T(f.nb_offres .. (f.nb_offres > 1 and ' offres' or ' offre'), f.nb_offres .. (f.nb_offres > 1 and ' offers' or ' offer')) or rien },
        { nom = T('Attaquer', 'Attack'), icone = 'epees', detail = T('villes', 'towns') },
    }, choisi, function(i) f:montrer(i) end)
end

-- ---------- Le responsable, de part et d'autre du titre ----------
-- f.service = { nom, un } ; f.responsable = { nom, effectif, rang, efficacite, etats } ou nil ; f.ouvre = { maintenant, ensuite, seuil }.
local function humeur(r)
    local e = r.etats
    if e.moral == -100 then return T('à bout de nerfs', 'at breaking point'), 'rouge' end
    if e.bureau < 0 then return T('sans bureau', 'no office'), 'orange' end
    if e.moral < 0 and e.moral <= e.besoins then return T('malheureux', 'unhappy'), 'orange' end
    if e.besoins < 0 then return T('distrait', 'distracted'), 'orange' end
    if e.besoins > 0 then return T('comblé', 'fulfilled'), 'vert' end
    return T('en forme', 'fit'), 'gris'
end
function responsable(f, p)
    if not f.service then return end
    local r, poste = f.responsable, texte(f.service.nom)
    local ou = texte(T("Le poste se donne dans l'écran Nobles. Compétences, besoins, moral et bureau comptent.", 'Appoint in the Nobles screen. Skills, needs, mood and an office all count.'))
    p:zone(2, 1, 38, 2, function() end, ou)
    p:txt(3, 1, poste, 'or')
    if not r then
        p:txt(4 + #poste, 1, texte(T('personne', 'nobody')), 'rouge')
        p:txt(3, 2, texte(T("à nommer dans l'écran Nobles", 'appoint in the Nobles screen')), 'orange')
        return
    end
    p:txt(4 + #poste, 1, nom_nain(r.nom, 36 - #poste), 'creme')
    local h, c = humeur(r)
    p:barre(3, 2, 10, r.effectif / 15, r.rang == 0 and 'rouge' or 'vert')
    local x = p:txt(14, 2, texte(T('niveau ', 'level ')) .. r.effectif, 'creme')
    p:txt(x + 2, 2, texte(h) .. (r.efficacite ~= 100 and r.efficacite > 0 and ' ' .. signe(r.efficacite - 100) .. ' %' or ''), c, 40 - x)
    if f.ouvre.maintenant then p:droite(105, 1, VT.couper(texte(f.ouvre.maintenant), 33), 'vert') end
    if f.ouvre.ensuite then p:droite(105, 2, VT.couper(f.ouvre.seuil .. ' : ' .. texte(f.ouvre.ensuite), 33), 'gris') end
end

-- ---------- Commerce ----------
local function carte_contrat(f, p, x, w, a)
    local c = a.contrat
    p:cadre(x, 35, w, 9, c.accepte and 'fiche' or 'fiche_vive')
    p:icone(x + 1, 36, 'parchemin')
    p:txt(x + 6, 36, nom(a.nom, w - 8), 'creme')
    p:txt(x + 6, 37, texte(T('veut ', 'wants ')) .. c.unites .. ' ' .. texte(a.demande), 'gris', w - 8)
    p:txt(x + 6, 38, texte(T('paie ', 'pays ')) .. a.paie, 'vert', w - 8)
    if c.accepte then
        p:barre(x + 2, 39, w - 12, a.depot / c.unites, a.pret and 'vert' or 'or')
        p:droite(x + w - 2, 39, math.min(a.depot, c.unites) .. '/' .. c.unites, 'creme')
        p:bouton{ x = x + 2, y = 40, w = w - 4, texte = texte(T('Donner le lot', 'Hand over the lot')), style = 'vert', actif = a.pret, agir = function() f:repondre(c, true) end,
            aide = texte(T('Le lot doit être au dépôt. Il reste ', 'The lot must be at the depot. Time left: ')) .. jours(a.reste) .. '.' }
    else
        local m = math.floor((w - 5) / 2)
        p:txt(x + 6, 39, texte(T('délai : ', 'within ')) .. jours(a.reste), 'gris', w - 8)
        p:bouton{ x = x + 2, y = 40, w = m, texte = texte(T('Accepter', 'Accept')), style = 'vert', agir = function() f:repondre(c, true) end, aide = f.aide_contrat }
        p:bouton{ x = x + 3 + m, y = 40, w = m, texte = texte(T('Refuser', 'Decline')), style = 'rouge', agir = function() f:repondre(c, false) end, aide = texte(T('Refuser ne coûte rien.', 'Declining costs nothing.')) }
    end
end
local function carte_commande(f, p, x, w, a)
    p:cadre(x, 35, w, 9, 'fiche')
    p:txt(x + 2, 36, nom(a.nom, w - 4), 'creme')
    p:txt(x + 2, 37, a.lot, 'gris', w - 4)
    p:droite(x + w - 2, 38, jours(a.reste), 'vert')
    p:icone(x + 1, 40, f:ecu(a.civ))
    p:icone(x + w - 5, 40, 'villes')
    p:route(x + 5, 41, w - 10, a.part)
    p:icone(x + 5 + math.floor((w - 14) * a.part), 39, 'chariot')
end
local function comptoir(f, p)
    local o = f.offre
    p:cadre(76, 8, 34, 26, 'comptoir')
    if not o then return p:para(78, 10, 30, texte(T("Cette ville n'a rien à vendre cette saison.", 'This town has nothing to sell this season.')), 'gris') end
    p:cadre(78, 9, 10, 6, 'creux')
    p:grande_icone(79, 9, o.cle)
    local n = texte(BIENS[o.cle])
    if #n <= 9 then p:grand(90, 9, n, 'creme') else p:txt(90, 10, n, 'creme') end
    p:para(90, 12, 18, o.sorte, 'gris', 3)
    p:bouton{ x = 78, y = 16, w = 4, texte = '-5', actif = f.n > 1, agir = function() f:quantite(-5) end }
    p:bouton{ x = 82, y = 16, w = 4, texte = '-1', actif = f.n > 1, agir = function() f:quantite(-1) end }
    p:grand(93 - #tostring(f.n), 16, f.n, 'or')
    p:centre(87, 18, 12, texte(T('sur ', 'of ')) .. o.max, 'gris')
    p:bouton{ x = 100, y = 16, w = 4, texte = '+1', actif = f.n < o.max, agir = function() f:quantite(1) end }
    p:bouton{ x = 104, y = 16, w = 4, texte = '+5', actif = f.n < o.max, agir = function() f:quantite(5) end }
    local prix = f.prix .. VALEUR
    p:txt(78, 20, texte(T('Prix', 'Price')), 'gris')
    p:grand(108 - #prix * 2, 20, prix, 'or')
    if o.pile > 1 then p:txt(78, 21, f.n * o.pile .. ' ' .. texte(T('unités', 'units')), 'sombre') end
    p:txt(78, 23, texte(T('Au dépôt', 'At depot')), 'gris')
    p:barre(87, 23, 10, f.total / f.prix, f.don and 'vert' or 'rouge')
    p:droite(108, 23, f.total .. VALEUR, f.don and 'creme' or 'rouge')
    if f.don then
        p:icone(78, 25, f.don.icone)
        p:txt(83, 25, texte(T('Vous donnez', 'You give')), 'gris')
        p:txt(83, 26, f.don.texte, 'creme', 25)
        p:txt(83, 27, f.don.somme == f.prix and texte(T('compte juste', 'exact amount')) or texte(T('valeur ', 'worth ')) .. f.don.somme .. VALEUR, f.don.somme > f.prix * 1.2 and 'orange' or 'vert')
    else
        p:para(78, 25, 30, texte(T('Faites porter des marchandises au dépôt de commerce pour payer.', 'Have goods brought to the trade depot to pay.')), 'orange', 3)
    end
    p:bouton{ x = 78, y = 29, w = 30, h = 4, grand = true, texte = texte(T('COMMANDER', 'ORDER')), style = 'vert', actif = f.don ~= nil and not f.non_commande, agir = function() f:commander() end }
    if f.non_commande then p:zone(78, 29, 30, 4, function() end, texte(f.non_commande)) end
end
-- Prêt : trois sommes chez ce voisin, ou le prêt en cours et de quoi le rendre.
local function pret(f, p)
    local a = f.pret
    p:cadre(34, 10, 76, 23, 'comptoir')
    p:grande_icone(37, 12, 'piece')
    if a.en_cours then
        local c = a.en_cours
        p:txt(48, 12, texte(T('Prêt en cours', 'Current loan')), 'or')
        p:txt(48, 13, texte(T('chez ', 'from ')) .. nom(c.nom, 40), 'gris')
        p:grand(48, 15, c.du .. VALEUR, 'or')
        p:txt(49 + #(c.du .. VALEUR) * 2, 16, texte(T('à rendre', 'to repay')), 'gris')
        p:txt(37, 20, texte(T('Temps écoulé', 'Time elapsed')), 'gris')
        p:barre(51, 20, 30, 1 - c.reste / c.duree, c.reste < 60 and 'rouge' or 'jaune')
        p:txt(82, 20, texte(T('reste ', 'left: ')) .. jours(c.reste), c.reste < 60 and 'rouge' or 'creme')
        if f.don then
            p:icone(37, 23, f.don.icone)
            p:txt(42, 23, texte(T('Vous donnez', 'You give')), 'gris')
            p:txt(42, 24, f.don.texte, 'creme', 30)
        else p:para(37, 23, 38, texte(T('Au dépôt : ', 'At the depot: ')) .. f.total .. VALEUR .. texte(T('. Faites-y porter des pièces ou des marchandises.', '. Have coins or goods brought there.')), 'orange', 3) end
        p:para(37, 28, 38, texte(T('Jamais rendu : relation -60 et trois ans sans prêt.', 'Never repaid: relation -60 and three years without a loan.')), 'gris', 3)
        p:bouton{ x = 78, y = 27, w = 30, h = 4, grand = true, texte = texte(T('RENDRE', 'REPAY')), style = 'vert', actif = f.don ~= nil, agir = function() f:rendre_pret() end }
        return
    end
    p:txt(48, 12, texte(T('Emprunter à ', 'Borrow from ')) .. nom(a.nom, 45), 'or')
    p:para(48, 13, 58, texte(T('Versé en pièces à leur frappe, posées au dépôt. Rendez-les avant deux ans, avec 10 % d\'intérêt par an.', 'Paid in their own coins, left at the depot. Repay within two years, with 10% interest a year.')), 'gris', 3)
    if a.refus then return p:para(37, 20, 70, texte(a.refus), 'orange', 3) end
    for k, o in ipairs(a.sommes) do
        local x, on = 37 + (k - 1) * 24, a.choisie == o.somme
        p:fiche(x, 18, 22, 7, on, function() f:choisir_pret(o.somme) end)
        p:centre(x, 19, 22, texte(k == 1 and T('Petit prêt', 'Small loan') or k == 2 and T('Prêt moyen', 'Medium loan') or T('Gros prêt', 'Large loan')), on and 'creme' or 'gris')
        local t = o.somme .. VALEUR
        p:grand(x + math.floor((22 - #t * 2) / 2), 20, t, 'or')
        p:centre(x, 23, 22, texte(T('dans 1 an : ', 'in 1 year: ')) .. o.an, 'gris')
    end
    p:para(37, 28, 38, texte(T('Jamais rendu : relation -60 et trois ans sans prêt.', 'Never repaid: relation -60 and three years without a loan.')), 'gris', 3)
    p:bouton{ x = 78, y = 27, w = 30, h = 4, grand = true, texte = texte(T('EMPRUNTER', 'BORROW')), style = 'vert', actif = a.choisie ~= nil, agir = function() f:emprunter() end }
end
function commerce(f, p)
    p:txt(3, 34, texte(T('En cours', 'Under way')), 'or')
    if #f.affaires == 0 then
        p:txt(3, 36, texte(T('Aucune commande en route. Vos voisins vous proposeront parfois des contrats.', 'No order on its way. Your neighbours will sometimes offer you contracts.')), 'gris')
    end
    local w = math.min(36, math.floor((109 - #f.affaires) / math.max(1, #f.affaires)))
    for k, a in ipairs(f.affaires) do
        local x = 2 + (k - 1) * (w + 1)
        if a.contrat then carte_contrat(f, p, x, w, a) else carte_commande(f, p, x, w, a) end
    end
    if #f.marchands == 0 then
        return cadre_vide(p, 'balance', T('Personne ne veut commercer', 'Nobody wants to trade'), T(
            "Il faut être en paix avec un peuple, et une relation de 0 au moins. L'onglet « Voisins » permet d'améliorer vos relations.",
            'You need peace with a people, and a relation of at least 0. The Neighbours tab lets you improve your relations.'))
    end
    p:txt(3, 8, texte(T('Choisir un voisin', 'Pick a neighbour')), 'or')
    p:liste{ cle = 'marchands', x = 2, y = 10, w = 31, h = 23, n = #f.marchands, haut = 3, choisi = f.im_marchand, agir = function(i) f:choisir_marchand(i) end,
        dessin = function(i, x, y, l, choisi)
            local v = f.marchands[i]
            p:icone(x, y, f:ecu(v.civ))
            p:txt(x + 5, y, nom(v.nom, l - 5), choisi and 'creme' or 'gris')
            relation(p, x + 5, y + 1, l - 10, v.note)
            p:txt(x + 5, y + 2, texte(T('livre ', 'delivers ')) .. delai(v.jours), 'gris')
        end }
    local du = f.pret and f.pret.en_cours ~= nil
    p:bouton{ x = 34, y = 8, w = 12, h = 1, texte = texte(T('Marché', 'Market')), style = f.voir_pret and 'bouton' or 'vert', agir = function() f:montrer_pret(false) end }
    p:bouton{ x = 47, y = 8, w = 12, h = 1, texte = texte(du and T('Prêt dû', 'Loan due') or T('Prêt', 'Loan')), style = f.voir_pret and 'vert' or 'bouton', agir = function() f:montrer_pret(true) end }
    if f.voir_pret and f.pret then return pret(f, p) end
    p:droite(75, 8, texte(T('prix pièce', 'price each')), 'gris')
    for k, o in ipairs(f.offres) do
        local x, y, on = 34 + (k - 1) % 2 * 21, 10 + math.floor((k - 1) / 2) * 3, f.offre == o
        p:fiche(x, y, 20, 3, on, function() f:choisir_offre(o) end, o.sorte)
        p:icone(x + 1, y, o.cle)
        p:txt(x + 5, y + 1, texte(BIENS[o.cle]), on and 'creme' or 'gris', 9)
        p:droite(x + 19, y + 1, o.prix .. VALEUR, 'or')
    end
    comptoir(f, p)
end

-- ---------- Attaquer ----------
function attaquer(f, p)
    local civ = f.monde.civs[f.id or -1]
    if not civ then return cadre_vide(p, 'epees', T('Aucun voisin connu', 'No known neighbour'), T("Il n'y a personne à attaquer.", 'There is nobody to attack.')) end
    p:bouton{ x = 2, y = 8, w = 4, texte = '<', agir = function() f:peuple_suivant(-1) end }
    p:cadre(6, 8, 26, 3, 'creux')
    p:centre(7, 9, 24, nom(civ.nom, 24), 'or')
    p:bouton{ x = 32, y = 8, w = 4, texte = '>', agir = function() f:peuple_suivant(1) end }
    if #f.cibles == 0 then p:para(3, 13, 31, texte(T('Aucune ville connue de ce peuple à portée.', 'No known town of this people within reach.')), 'gris') end
    p:liste{ cle = 'cibles', x = 2, y = 12, w = 34, h = 32, n = #f.cibles, haut = 3, choisi = f:rang(f.cibles, f.cible, 'id'), agir = function(i) f:choisir_cible(f.cibles[i].id) end,
        dessin = function(i, x, y, w, choisi)
            local v = f.cibles[i]
            p:icone(x, y, 'villes')
            p:txt(x + 5, y, nom(v.nom, w - 5), choisi and 'creme' or 'gris')
            p:txt(x + 5, y + 1, v.habitants .. ' ' .. texte(T('habitants', 'people')), 'gris')
            p:txt(x + 5, y + 2, loin(v.distance), 'gris')
        end }
    local v = f.fiche_cible
    p:cadre(37, 8, 73, 11, 'comptoir')
    if v then
        p:cadre(39, 9, 10, 6, 'creux')
        p:grande_icone(40, 9, 'villes')
        p:txt(51, 9, nom(v.nom, 22), 'or')
        p:txt(51, 11, v.habitants .. ' ' .. texte(T('habitants', 'people')), 'creme')
        p:txt(51, 12, loin(v.distance), 'creme')
        p:txt(75, 9, texte(T('Ses réserves', 'Its stores')), 'or')
        reserves(p, 75, 11, v.reserves)
    end
    p:cadre(37, 20, 43, 24, 'comptoir')
    if civ.etat == 'guerre' then
        p:icone(39, 21, 'epees')
        p:para(44, 21, 34, texte(T('Vous êtes déjà en guerre avec ce peuple.', 'You are already at war with this people.')), 'creme')
    else
        p:txt(39, 21, texte(T("Attaquer, c'est déclarer la guerre", 'Attacking means declaring war')), 'or')
        consequences(p, f, 39, 23, 39, 19)
    end
    p:cadre(81, 20, 29, 24, 'comptoir')
    p:icone(83, 21, 'casque')
    p:txt(88, 22, texte(T('Vos soldats', 'Your soldiers')), 'or')
    p:para(83, 25, 25, texte(T('Ils resteront dans la ville prise et quitteront le fort. Gardez assez de monde pour vous défendre.', 'They will stay in the captured town and leave the fort. Keep enough people to defend yourself.')), 'orange', 8)
    p:para(83, 34, 25, texte(T("La page de mission du jeu s'ouvrira pour choisir vos escouades.", "The game's mission page will open to pick your squads.")), 'gris', 4)
    p:bouton{ x = 83, y = 39, w = 25, h = 4, grand = true, texte = texte(T('ATTAQUER', 'ATTACK')), style = 'rouge', actif = v ~= nil and not f.occupe, agir = function() f:attaquer() end }
end
