-- Fausses données pour la fenêtre Options (tests et aperçu) : les vrais textes du catalogue, avec quelques états différents.
return function()
    local C, O = reqscript('tradfr/socle/catalogue'), reqscript('tradfr/modules/interface/options-vues')
    local f = { titre = { fr = 'OPTIONS PGM', en = 'PGM OPTIONS' }, w = 100, h = 46, onglets = {}, onglet = 1, langue = 'fr', lignes = {} }
    for i, o in ipairs(C.ONGLETS) do f.onglets[i] = { nom = o.nom, icone = O.ICONES[o.id], detail = { fr = '12 sur 14', en = '12 of 14' } } end
    for _, s in ipairs(C.ONGLETS[1].sections) do
        if #s.modules > 0 then f.lignes[#f.lignes + 1] = { titre = true, texte = s.nom } end
        for k, id in ipairs(s.modules) do
            local t = C.TEXTES[id]
            if t then f.lignes[#f.lignes + 1] = { id = id, texte = t.nom, aide = t.aide, coche = k ~= 2 } end
            if id == 'ennemis' then f.lignes[#f.lignes + 1] = { retrait = true, texte = { fr = 'Niveau : normal', en = 'Level: normal' }, aide = t.aide, agir = function() end } end
        end
    end
    f.lignes[4].erreur = true
    for _, n in ipairs({ 'choisir_onglet', 'changer_langue', 'basculer' }) do f[n] = function(_, x) f.dernier = { n, x } end end
    return f
end
