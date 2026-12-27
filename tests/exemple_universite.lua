-- Fausses données pour la fenêtre Université (tests et aperçu).
return function()
    local L, V = reqscript('tradfr/modules/contenu/universite-logique'), reqscript('tradfr/socle/vitrine')
    local f = { w = 108, h = 45, titre = { fr = 'UNIVERSITE', en = 'UNIVERSITY' }, jour = true, place = 2, metier = 'MASONRY', niveau_choisi = 2, eleves = {}, metiers = {}, places = {} }
    local ms = {}
    for _, fam in ipairs(L.FAMILLES) do
        f.metiers[#f.metiers + 1] = { titre = true, nom = V.texte(fam.nom) }
        for k, m in ipairs(fam.metiers) do ms[#ms + 1] = m; f.metiers[#f.metiers + 1] = { metier = m, nom = V.texte(L.NOMS[m]), niveau = (k * 2) % 6, plein = (k * 2) % 6 == 5 } end
    end
    f.metier = ms[3]
    f.places[1] = { nom = 'Urist Pierretonnerre', metier = ms[1], niveau = 2, part = 0.4, etat = 'en_cours' }
    f.places[2] = { nom = 'Kadol Tunnelchant', metier = ms[2], niveau = 4, part = 0.9, etat = 'en_pause' }
    f.places[5] = { nom = 'Bomrek', metier = ms[4], niveau = 5, part = 1, etat = 'bloque' }
    for i = 1, 20 do f.eleves[i] = { id = i, nom = 'Zefon Forgemontagne ' .. i, fin = i % 3 == 0 and V.texte({ fr = 'débutant', en = 'beginner' }) or V.texte(L.NOMS[ms[i]]) .. ' 3' } end
    f.eleve = f.eleves[2]
    function f:filtrer(l) return l end
    function f:rang(l, x, champ) for i, y in ipairs(l) do if x and (champ and y[champ] or y) == x then return i end end end
    for _, n in ipairs({ 'choisir_place', 'choisir_eleve', 'choisir_metier', 'inscrire', 'changer_metier', 'liberer' }) do f[n] = function(_, x) f.dernier = { n, x } end end
    return f
end
