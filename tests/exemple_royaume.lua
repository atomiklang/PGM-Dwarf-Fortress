-- Fausses données pour l'écran Royaume : servent aux tests et à tests/apercu_fenetres.py.
return function()
    local vues = reqscript('tradfr/modules/interface/royaume-vues')
    local T, texte = vues.T, reqscript('tradfr/socle/vitrine').texte
    local rien = function() end
    local f = { titre = { fr = 'ROYAUME', en = 'REALM' }, ids = { 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 }, id = 12, notes = {}, monde = { civs = {} }, menace = 14, race = 'Elfes', acte = 'alliance', im = 1, choix = { 'equilibre', 'metaux', 'nourriture', 'materiaux', 'rien' },
        messagers = { { id = 1, nom = 'Urist Pierretonnerre' }, { id = 2, nom = 'Kadol' } }, actes = {}, liens = { { 'En guerre avec Prestigious Ring +1', 'rouge' }, { 'Dernier emissaire : sans accord', 'rouge' } },
        histoire = { { de = 6, texte = 'contrat tenu' }, { de = -20, texte = 'guerre a leur allie : Coastal Sienna Confederation' }, { de = 3, texte = 'caravane satisfaite' } } }
    local noms = { 'The Permanent Confederacy', 'The Lyrics of Whispering', 'The Prestigious Ring', 'The Windy Desert Confederacy', 'The Thief of Crewing', 'The Coastal Sienna Confederation', 'The Fragile Walls', 'The Hairy Dagger', 'The Oily Lances', 'The Last' }
    for i, id in ipairs(f.ids) do f.notes[id] = 90 - i * 18; f.monde.civs[id] = { nom = noms[i], etat = i == 4 and 'guerre' or i == 1 and 'alliee' or 'paix' } end
    for _, a in ipairs(vues.ACTES) do if a.si.paix then f.actes[#f.actes + 1] = a end end
    f.apercu = {}; for i, id in ipairs(f.ids) do f.apercu[i] = { id = id, avant = f.notes[id], apres = f.notes[id] - 15, risque = i == 8 } end
    function f:rang(l, id, champ) for i, x in ipairs(l) do if (champ and x[champ] or x) == id then return i end end end
    function f:ecu(id) return 'ecu' .. id % 8 end
    setmetatable(f, { __index = function(_, k) if ({ choisir_peuple = 1, choisir_acte = 1, autre_messager = 1, envoyer = 1, choisir_ville = 1, regler_convoi = 1, nommer = 1, choisir_marchand = 1, choisir_offre = 1, quantite = 1, commander = 1, repondre = 1, peuple_suivant = 1, choisir_cible = 1, montrer_pret = 1, choisir_pret = 1, emprunter = 1, rendre_pret = 1, choisir_route = 1, construire = 1, murer = 1, accepter_mission = 1, refuser_mission = 1, partir = 1, compagnie = 1, choisir_mission = 1, attaquer = 1 })[k] then return rien end end })
    local r = { metaux = 1240, nourriture = 3800, materiaux = 0, divers = 215 }
    f.prises = { { id = 1, nom = 'The Channel of Hammers', loyaute = 74 }, { id = 2, nom = 'Bridgeseed', loyaute = 31, gronde = true }, { id = 3, nom = 'Oar', loyaute = 12, revoltee = true } }
    f.ville = 1
    f.fiche_ville = { id = 1, nom = 'The Channel of Hammers', loyaute = 74, apres = 71, distance = 9, habitants = 312, dirigeant = 'Urist Pierretonnerre', reserves = r, choix = 'metaux', route = { objets = 34, reste = 2, part = 0.6 },
        effets = { { de = -6, motif = 'convoi' }, { de = 2, motif = 'garnison' }, { de = 1, motif = 'gouverneur' } }, conseil = { T('Ville fidèle : convois plus gros.', 'Loyal town: larger convoys.'), 'vert' }, garnison = {} }
    for i = 1, 9 do f.fiche_ville.garnison[i] = { id = i, nom = 'Soldat ' .. i, talent = 10 - i, gouverneur = i == 1 } end
    f.marchands = {}; for i = 1, 6 do f.marchands[i] = { civ = f.ids[i], nom = noms[i], note = f.notes[f.ids[i]], jours = i } end
    f.im_marchand = 1
    f.offres = {}
    for i, o in ipairs({ { 'ammunition', 180, 25 }, { 'armour', 75, 1 }, { 'bars', 39, 1 }, { 'cheese', 24, 5 }, { 'cloth', 9, 1 }, { 'crafts', 10, 1 }, { 'crops', 13, 5 }, { 'cut_gems', 36, 1 }, { 'leather', 8, 1 }, { 'meat', 10, 5 }, { 'stone', 4, 1 }, { 'weapons', 194, 1 }, { 'wood', 6, 1 } }) do f.offres[i] = { cle = o[1], prix = o[2], pile = o[3], max = 30, sorte = 'Casque en laiton au nickel' } end
    f.offre, f.n, f.prix, f.total = f.offres[2], 2, 150, 320
    f.don = { icone = 'bars', texte = 'lingots en or', somme = 150 }
    f.affaires = { { contrat = { unites = 40 }, nom = noms[2], demande = T('récoltes', 'crops'), paie = '12 cuir', depot = 0, reste = 168 }, { contrat = { unites = 20, accepte = true }, nom = noms[1], demande = T('bois', 'wood'), paie = '3 armures', depot = 12, reste = 40 },
        { civ = 11, nom = noms[1], lot = '50 munitions', part = 0.3, reste = 3 }, { civ = 13, nom = noms[3], lot = '8 etoffes', part = 0.8, reste = 1 } }
    f.pret = { nom = noms[1], sommes = { { somme = 500, an = 550 }, { somme = 1000, an = 1100 }, { somme = 20000, an = 22000 } }, choisie = 1000 }
    f.cibles = {}; for i = 1, 4 do f.cibles[i] = { id = i, nom = noms[i], habitants = 100 * i, distance = i * 3 } end
    f.cible, f.fiche_cible = 1, { nom = noms[1], habitants = 100, distance = 3, reserves = r }
    local PL = reqscript('tradfr/modules/contenu/postes-logique')
    f.service = PL.SERVICES.commerce
    f.responsable = { nom = 'Kadol Lanternebarbe', effectif = 4, rang = 2, efficacite = 75, etats = { besoins = -25, moral = 0, bureau = 0 } }
    f.ouvre = { maintenant = PL.OUVRE.commerce[2], ensuite = PL.OUVRE.commerce[3], seuil = texte(T('niveau ', 'level ')) .. 6 }
    return f
end
