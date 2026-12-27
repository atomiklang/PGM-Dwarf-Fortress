return function(page)   -- fausses données (tests et aperçu) ; PAGE = quete, sommaire, mode, lexique, reduit
    local Q = reqscript('tradfr/modules/interface/quetes-vues')
    page = page or os.getenv('PAGE') or 'quete'
    local f = { page = page, en = false, mode = 'aide', rang = 'Contremaitre', points = 240, reste = 3, suite = 'Ranger la nourriture a l\'interieur du fort', chapitres = {}, faites = 3, total = 8 }
    for i, n in ipairs({ 'Arrivee', 'Survie', 'Organisation', 'Outils PGM', 'Securite', 'Metallurgie', 'Confort', 'Armee', 'Profondeurs', 'Vivres', 'Artisanat', 'Mecanique', 'Commerce', 'Royaume', 'Metaux rares', 'Croissance', 'Gloire', 'Evenements' }) do
        f.chapitres[i] = { id = ({ 0, 1, 15, 16, 2, 5, 3, 13, 6, 9, 10, 11, 12, 17, 18, 7, 14, 8 })[i], nom = n, faites = i < 4 and 6 or i % 5, total = 6 }
    end
    if page == 'quete' then
        f.nom, f.titre, f.plusieurs, f.a_valider = 'Survie', 'Premiere ferme', true, true
        f.lignes = Q.lignes_quete(f, { lettre = true, intro = 'Les reserves du voyage vont baisser. Donnez-moi un lopin sous terre pour semer nos casques dodus.',
            etapes = { { texte = 'Trouvez de la terre ou de la boue sous terre.', faite = true }, { texte = 'Construisez un terrain agricole dessus, assez grand pour nourrir tout le monde pendant l\'hiver.', faite = true }, { texte = 'Choisissez les casques dodus pour chaque saison.' } },
            astuce = 'Le casque dodu (plump helmet) se cultive sous terre toute l\'annee.', recompense = 'Recompense : 2 tonneaux, +20 points' })
    elseif page == 'lexique' then
        f.lexique = { { titre = 'Etiquettes des matieres' } }
        for i = 1, 9 do f.lexique[#f.lexique + 1] = { '[pour l\'acier]', 'pierre a garder : elle sert a faire l\'acier, avec du fer et du combustible' } end
        f.lexique[#f.lexique + 1] = { titre = 'Qualite d\'un objet' }
        for i, n in ipairs({ 'ordinaire', 'bien fait', 'finement ouvrage', 'superieur', 'exceptionnel' }) do f.lexique[#f.lexique + 1] = { n, jeu = ({ 15, 10, 9, 13, 14 })[i] } end
    end
    f.w, f.h = Q.mesurer(f, 60)
    for _, n in ipairs({ 'choisir', 'reprendre', 'reduire', 'basculer_lexique', 'ouvrir_chap', 'tourner', 'valider', 'passer', 'fermer' }) do f[n] = function(_, x) f.dernier = { n, x } end end
    return f
end
