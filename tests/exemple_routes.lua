-- Fausses données pour l'onglet Routes.
return function()
    local f = dofile('tests/exemple_royaume.lua')()
    f.pierres, f.mur = 84, { pierres = 15, jours = 14 }
    local d = { { id = 1, sorte = 'camp', nom = 'Heavensadmires', part = 0.2 }, { id = 2, sorte = 'taniere', nom = 'Malignedmine', part = 0.55, mur = 'fait', reste = 0 }, { id = 3, sorte = 'ennemi', nom = 'Cradleskins', part = 0.8 }, { id = 4, sorte = 'camp', nom = 'Questedpads', part = 0.9, mur = 'chantier', reste = 6 }, { id = 5, sorte = 'camp', nom = 'Sunbeach', part = 1 } }
    local base = { distance = 18, dangers = d, jours = 5, risque = 42, apres = { jours = 3, risque = 21 }, pierres = 54, chantier = 43, entretien = 12, etat = 'aucune' }
    f.trajets = {}
    for i, n in ipairs({ 'The Channel of Hammers', 'Bridgeseed', 'Oar', 'Slidedives' }) do
        local v = {}; for k, x in pairs(base) do v[k] = x end
        v.id, v.nom, v.a_nous, v.civ = i, n, i == 1, 10 + i
        if i == 2 then v.etat, v.jours, v.risque = 'faite', 3, 8 elseif i == 3 then v.etat, v.avance, v.reste, v.risque = 'chantier', 0.4, 12, 15 elseif i == 4 then v.etat, v.sursis = 'faite', true end
        f.trajets[i] = v
    end
    f.trajet = f.trajets[f.n_trajet or 1]
    return f
end
