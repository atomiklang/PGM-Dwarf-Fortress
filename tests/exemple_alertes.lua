return function()   -- fausses données (tests et aperçu)
    local A = reqscript('tradfr/modules/interface/alertes-vues')
    local f = { w = 110, h = 43, titre = { fr = 'ALERTES', en = 'ALERTS' }, sujet = 'Migrants', page = 3, type = 5, choisi = 2, evenement = 2, localisable = true, gauche = {}, comptes = { combat = { 3, 0 }, prio = { 0, 0 }, normal = { 24, 0 }, monde = { 5, 2 }, muet = { 12, 0 } } }
    for i, n in ipairs({ 'Travail annule', 'Migrants', 'Saison', 'Naissances', 'Objet de qualite' }) do f.gauche[i] = { nom = n, detail = 12 - i .. ' alertes' } end
    local e = {}
    for i = 1, 12 do e[i] = { lignes = { { text = i % 3 == 0 and 'Des migrants sont arrives. Ils ont entendu parler de votre fort et esperent y trouver du travail, un toit et de la biere en quantite.' or 'Urist Pierretonnerre a rejoint le fort.', pen = ({ 7, 14, 12, 10 })[i % 4 + 1] } } } end
    f.lignes = A.mettre_en_lignes(e, 64)
    function f:etat_type(q) return q == 'prio' end
    for _, n in ipairs({ 'changer_page', 'choisir', 'choisir_evenement', 'basculer', 'suivre', 'localiser', 'effacer' }) do f[n] = function(_, x) f.dernier = { n, x } end end
    return f
end
