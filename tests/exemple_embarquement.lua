return function(page)   -- fausses données (tests et aperçu) ; PAGE = 1 (nains), 2 (objets), 3 (animaux) ; LARG, HAUT = taille
    local u = dfhack.utf2df
    page = tonumber(page or os.getenv('PAGE') or 2)
    local f = { titre = { fr = 'PRÉPARER LE VOYAGE', en = 'PREPARE FOR THE JOURNEY' }, page = page, en = false, w = tonumber(os.getenv('LARG') or 150), h = tonumber(os.getenv('HAUT') or 58), points = 412, points_depart = 1274 }
    f.details, f.vifs = { u'2 sans métier', u'16 sortes', u'3 bêtes' }, { true }
    local function T(champs, l)   -- lignes -> tables, textes en police du jeu
        local r = {}
        for i, x in ipairs(l) do
            r[i] = {}
            for k, c in ipairs(champs) do r[i][c] = type(x[k]) == 'string' and c ~= 'icone' and u(x[k]) or x[k] end
        end
        return r
    end
    f.famille_choisie = 1
    f.familles = T({ 'nom', 'icone', 'pris' }, { { 'Tout', 'chariot', 180 }, { 'Outils', 'pioche', 4 }, { 'Boissons', 'chope', 60 }, { 'Nourriture', 'meat', 45 }, { 'Graines', 'graines', 15 }, { 'Armes', 'epees', 0 },
        { 'Armures', 'armour', 0 }, { 'Bois et pierre', 'wood', 3 }, { 'Métaux', 'bars', 0 }, { 'Tissu et cuir', 'cloth', 13 }, { 'Contenants', 'sac', 5 }, { 'Divers', 'crafts', 0 } })
    f.objets = T({ 'nom', 'icone', 'prix', 'qte' }, { { 'pioche en cuivre', 'pioche', 20, 2 }, { "hache d'armes en cuivre", 'hache', 20, 1 }, { 'enclume en fer', 'enclume', 100, 1 }, { 'ale naine', 'chope', 2, 60 },
        { 'casques dodus', 'crops', 4, 15 }, { 'viande de poney', 'meat', 2, 15 }, { 'fromage de brebis', 'cheese', 2, 0 }, { 'spores de casque dodu', 'graines', 1, 15 }, { 'bouclier en chêne', 'ecu0', 10, 0 }, { 'casque en cuivre', 'casque', 20, 0 },
        { 'cotte de mailles en bronze', 'armour', 120, 0 }, { 'rondin de chêne', 'wood', 3, 3 }, { 'lingot de bronze', 'bars', 25, 0 }, { 'corde en queue-de-porc', 'corde', 20, 3 }, { 'carreaux en cuivre', 'ammunition', 2, 0 }, { 'cuir de vache', 'leather', 5, 0 }, { 'bloc de granite', 'stone', 3, 0 } })
    f.conseils = T({ 'nom', 'ok', 'detail' }, { { 'Pioches', true, '2' }, { 'Hache pour le bois', true, '1' }, { 'Enclume', true, '1' }, { 'Boissons (60)', true, '60' }, { 'Nourriture (40)', true, '45' }, { 'Graines à semer', true, '15' },
        { 'Sacs 1/3', false }, { 'Seaux 0/2', false } })
    f.chariot = {}
    for _, l in ipairs{ { 'Outils', { 'pioche en cuivre', 2, 40 }, { "hache d'armes en cuivre", 1, 20 }, { 'enclume en fer', 1, 100 } }, { 'Boissons', { 'ale naine', 60, 120 } },
        { 'Nourriture', { 'casques dodus', 15, 60 }, { 'viande de poney', 15, 30 }, { 'moules', 15, 30 } }, { 'Graines', { 'semences de casque dodu', 15, 15 } }, { 'Bois et pierre', { 'rondin de chêne', 3, 9 } },
        { 'Tissu et cuir', { 'corde en queue-de-cochon', 3, 60 }, { 'sac en queue-de-cochon', 5, 100 }, { 'fil de queue-de-cochon', 5, 60 } } } do
        f.chariot[#f.chariot + 1] = { titre = u(l[1]) }
        for i = 2, #l do f.chariot[#f.chariot + 1] = { nom = u(l[i][1]), qte = l[i][2], total = l[i][3] } end
    end
    if page == 3 then
        f.familles = T({ 'nom', 'icone', 'pris' }, { { 'Toutes', 'patte', 6 }, { 'Garde', 'ecu0', 2 }, { 'Vermine', 'danger', 1 }, { 'Oeufs', 'oeuf', 3 }, { 'Lait', 'cheese', 0 }, { 'Laine', 'cloth', 0 }, { 'Portage', 'chariot', 0 } })
        f.objets = T({ 'nom', 'icone', 'prix', 'qte', 'sert' }, { { 'agneau \11', 'cloth', 26, 0, 'donne de la laine, il lui faut de l\'herbe' }, { 'âne \11', 'chariot', 101, 0, 'porte des charges, il lui faut de l\'herbe' }, { 'brebis \12', 'cloth', 26, 0, 'donne du lait, donne de la laine, il lui faut de l\'herbe' },
            { 'chat \11', 'patte', 11, 0, 'chasse la vermine' }, { 'chat \12', 'patte', 11, 1, 'chasse la vermine' }, { 'chien \11', 'patte', 16, 1, 'à dresser pour la garde' }, { 'chien \12', 'patte', 16, 1, 'à dresser pour la garde' }, { 'chien de guerre \11', 'patte', 31, 0, 'déjà dressé' },
            { 'cochon \11', 'patte', 26, 0, 'viande et cuir' }, { 'poule \12', 'oeuf', 6, 3, 'pond des oeufs' }, { 'vache \12', 'cheese', 151, 0, 'donne du lait, il lui faut de l\'herbe' } })
        f.conseils = T({ 'nom', 'ok', 'detail' }, { { 'Chiens de garde', true, '2' }, { 'Chat contre la vermine', true, '1' }, { 'Volaille pondeuse', true, '3' } })
        f.chariot = T({ 'nom', 'qte', 'total' }, { { 'chat \12', 1, 11 }, { 'chien \11', 1, 16 }, { 'chien \12', 1, 16 }, { 'poule \12', 3, 18 } })
    end
    f.nain = 1
    f.nains = T({ 'nom', 'court', 'role', 'reste', 'role_vide' }, { { 'Logem Keskalstagshil', 'Logem', 'Mineur', 0 }, { 'Nomal Cilobdodok', 'Nomal', 'Bûcheron et charpentier', 0 }, { 'Limul Akrulodgub', 'Limul', 'Maçon', 2 },
        { 'Iden Gemsitzuntîr', 'Iden', 'Fermier et brasseur', 0 }, { 'Athel Dedukbomrek', 'Athel', 'Médecin', 0 }, { 'Urist Dorenlecad', 'Urist', 'sans métier', 10, true }, { 'Mörul Erushnefek', 'Mörul', 'sans métier', 10, true } })
    f.sorte, f.sortes = 1, { u'Essentiel', u'Travail', u'Combat', u'Autres' }
    f.talents = T({ 'nom', 'sert', 'niveau', 'rang' }, { { 'Mineur', 'creuse les galeries, extrait le minerai', 5, 'compétent' }, { 'Bûcheron', 'abat les arbres', 0, 'aucun' }, { 'Charpentier', 'lits, tonneaux, seaux', 0, 'aucun' },
        { 'Maçon', 'portes et meubles en pierre', 3, 'adéquat' }, { 'Forgeron', 'objets en métal', 0, 'aucun' }, { "Fabricant d'armes", 'armes en métal', 0, 'aucun' }, { 'Armurier', 'armures en métal', 0, 'aucun' },
        { 'Fondeur', 'transforme le minerai en lingots', 0, 'aucun' }, { 'Planteur', 'sème et récolte', 0, 'aucun' }, { 'Brasseur', 'prépare les boissons', 0, 'aucun' }, { 'Cuisinier', 'prépare les plats', 0, 'aucun' }, { 'Pêcheur', 'attrape le poisson', 0, 'aucun' },
        { 'Boucher', 'viande, os et peaux', 0, 'aucun' }, { 'Médecin', 'reconnaît les blessures', 2, 'novice' }, { 'Évaluateur', 'connaît le prix des marchandises', 0, 'aucun' }, { 'Lapidaire', 'taille les gemmes', 0, 'aucun' } })
    f.metiers = T({ 'nom', 'qui' }, { { 'Creuser', 'Logem' }, { 'Couper du bois', 'Nomal' }, { 'Tailler la pierre', 'Limul' }, { 'Cultiver', 'Iden' }, { 'Brasser', 'Iden' }, { 'Soigner', 'Athel' }, { 'Forger' }, { 'Se battre' }, { 'Commercer' } })
    f.roles = T({ 'nom', 'icone' }, { { 'Mineur', 'pioche' }, { 'Bûcheron', 'hache' }, { 'Maçon', 'stone' }, { 'Fermier', 'crops' }, { 'Forgeron', 'enclume' }, { 'Médecin', 'coeur' }, { 'Soldat', 'epees' }, { 'Marchand', 'balance' } })
    for _, n in ipairs{ 'onglet', 'preparations', 'nommer', 'partir', 'conseil', 'choisir_famille', 'trier', 'changer', 'vider', 'choisir_nain', 'choisir_sorte', 'talent', 'role', 'completer', 'equipe' } do f[n] = function(_, ...) f.dernier = { n, ... } end end
    return f
end
