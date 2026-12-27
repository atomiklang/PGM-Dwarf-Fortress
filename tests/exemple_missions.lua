-- Fausses données pour l'onglet Missions.
return function()
    local f = dofile('tests/exemple_royaume.lua')()
    f.contre, f.libre = -10, false
    f.missions = {
        { id = 1, sorte = 'camp', client = 11, nom_client = 'The Permanent Confederacy', nom_ville = 'Slidedives', nom_cible = 'Heavensadmires', force = 9, distance = 7, prime = 600, etat = 'offre', soldats = 6, niveau = 5, risque = 2, gain = 8, reste = 336 },
        { id = 2, sorte = 'taniere', client = 12, nom_client = 'The Lyrics of Whispering', nom_ville = 'Packsound', nom_cible = 'Stirredumbras', nom_bete = 'Torvosaure', force = 20, distance = 4, prime = 950, etat = 'acceptee', soldats = 12, niveau = 9, risque = 3, gain = 8, reste = 20 },
        { id = 3, sorte = 'mercenaire', client = 13, contre = 14, nom_client = 'The Prestigious Ring', nom_contre = 'The Windy Desert Confederacy', nom_ville = 'Oar', nom_cible = 'Cradleskins', force = 20, distance = 12, prime = 1550, etat = 'acceptee', en_route = true, soldats = 12, niveau = 9, risque = 3, gain = 3, reste = 200 },
        { id = 4, sorte = 'renfort', client = 11, contre = 14, nom_client = 'The Permanent Confederacy', nom_contre = 'The Windy Desert Confederacy', nom_ville = 'Oar', nom_cible = 'Cradleskins', force = 20, distance = 12, prime = 800, etat = 'offre', soldats = 12, niveau = 9, risque = 3, gain = 14, reste = 336 },
    }
    f.mission = f.missions[f.n_mission or 1]
    return f
end
