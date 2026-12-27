-- Textes des fenêtres d'exemple pour la galerie du Workshop, en français et en anglais. Appelé par tests/apercu_fenetres.lua si GALERIE=1.
-- { clé dans tests/exemple_*.lua, français, anglais } ; seule la mise en scène change, les fenêtres sont celles du mod.
local L = [[
16 sortes|16 sortes|16 kinds
2 sans métier|2 sans métier|2 without a trade
3 bêtes|3 bêtes|3 beasts
Armes|Armes|Weapons
Armures|Armures|Armor
Autres|Autres|Other
Bois et pierre|Bois et pierre|Wood and stone
Boissons|Boissons|Drinks
Boissons (60)|Boissons (60)|Drinks (60)
Contenants|Contenants|Containers
Divers|Divers|Other
Enclume|Enclume|Anvil
Graines|Graines|Seeds
Graines à semer|Graines à semer|Seeds to plant
Hache pour le bois|Hache pour le bois|Axe for wood
Métaux|Métaux|Metals
Nourriture|Nourriture|Food
Nourriture (40)|Nourriture (40)|Food (40)
Outils|Outils|Tools
Pioches|Pioches|Picks
Sacs 1/3|Sacs 1/3|Bags 1/3
Seaux 0/2|Seaux 0/2|Buckets 0/2
Tissu et cuir|Tissu et cuir|Cloth, leather
Tout|Tout|All
ale naine|ale naine|dwarven ale
bloc de granite|bloc de granite|granite block
bouclier en chêne|bouclier en chêne|oak shield
carreaux en cuivre|carreaux en cuivre|copper bolts
casque en cuivre|casque en cuivre|copper helm
casques dodus|casques dodus|plump helmets
corde en queue-de-cochon|corde en queue-de-cochon|pig tail rope
corde en queue-de-porc|corde en queue-de-cochon|pig tail rope
cotte de mailles en bronze|cotte de mailles en bronze|bronze mail shirt
cuir de vache|cuir de vache|cow leather
enclume en fer|enclume en fer|iron anvil
fil de queue-de-cochon|fil de queue-de-cochon|pig tail thread
fromage de brebis|fromage de brebis|sheep cheese
hache d'armes en cuivre|hache d'armes en cuivre|copper battle axe
lingot de bronze|lingot de bronze|bronze bar
moules|moules|mussels
pioche en cuivre|pioche en cuivre|copper pick
rondin de chêne|rondin de chêne|oak log
sac en queue-de-cochon|sac en queue-de-cochon|pig tail bag
semences de casque dodu|semences de casque dodu|plump helmet spawn
spores de casque dodu|semences de casque dodu|plump helmet spawn
viande de poney|viande de poney|pony meat
12 cuir|12 cuirs|12 leather
3 armures|3 armures|3 armor
50 munitions|50 munitions|50 ammunition
8 etoffes|8 étoffes|8 cloth
lingots en or|lingots en or|gold bars
Casque en laiton au nickel|Casque en laiton au nickel|Nickel silver helm
Kadol Lanternebarbe|Kadol Lanternebarbe|Kadol Lanternbeard
Torvosaure|Torvosaure|Torvosaurus
Bomrek|Bomrek Brumepierre|Bomrek Miststone
Urist Pierretonnerre|Urist Pierretonnerre|Urist Thunderstone
Kadol Tunnelchant|Kadol Chantunnel|Kadol Tunnelsong
]]
local NOMS = { 'Iden', 'Limul', 'Logem', 'Nomal', 'Athel', 'Zefon', 'Erib', 'Astesh', 'Rakust', 'Fath', 'Mosus', 'Domas', 'Sodel', 'Tobul', 'Ingiz', 'Vabok', 'Edem', 'Kogan', 'Onul', 'Reg' }
local SUITE = { { 'Forgemontagne', 'Mountainforge' }, { 'Barbargent', 'Silverbeard' }, { 'Hachevive', 'Quickaxe' }, { 'Rochelune', 'Moonrock' }, { 'Cuivrepoing', 'Copperfist' } }
return function(vue, f, langue)
    local en, T = langue == 'en', {}
    for k, fr, a in L:gmatch('([^\n|]+)|([^\n|]+)|([^\n|]+)\n') do T[dfhack.utf2df(k)] = dfhack.utf2df(en and a or fr) end
    f.en = en
    local vus = {}
    local function va(t)
        if vus[t] then return end
        vus[t] = true
        for k, v in pairs(t) do
            if type(v) == 'string' and T[v] and k ~= 'icone' and k ~= 'cle' then t[k] = T[v] elseif type(v) == 'table' and not (v.fr and v.en) then va(v) end
        end
    end
    va(f)
    if vue == 'universite:universite' then
        for i, e in ipairs(f.eleves) do local s = SUITE[(i * 3) % #SUITE + 1]; e.nom = NOMS[i] .. ' ' .. s[en and 2 or 1] end
        f.titre = { fr = 'UNIVERSITÉ', en = 'UNIVERSITY' }
    elseif vue == 'quetes:panneau' then
        local Q = reqscript('tradfr/modules/interface/quetes-vues')
        local function c(fr, a) return dfhack.utf2df(en and a or fr) end
        f.nom, f.titre, f.a_valider = c('Survie', 'Survival'), c('Première ferme', 'First farm'), true
        f.lignes = Q.lignes_quete(f, { lettre = true, intro = c('Seigneur, les réserves du voyage vont baisser. Donnez-moi un lopin sous terre pour semer nos casques dodus.', 'My lord, our wagon supplies will dwindle. Set aside a plot underground where we can sow our plump helmets.'),
            etapes = { { texte = c('Trouvez de la terre ou de la boue sous terre.', 'Find soil or mud underground.'), faite = true }, { texte = c('Construisez un terrain agricole dessus.', 'Build a farm plot on it.'), faite = true }, { texte = c('Choisissez les casques dodus pour chaque saison.', 'Pick plump helmets for every season.') } },
            astuce = c("Le casque dodu (plump helmet) se cultive sous terre toute l'année.", 'Plump helmets grow underground in every season.'), recompense = c('Récompense : 2 tonneaux, +20 points', 'Reward: 2 barrels, +20 points') })
    elseif f.service then
        local PL, service = reqscript('tradfr/modules/contenu/postes-logique'), ({ ['routes:routes'] = 'travaux', ['missions:missions'] = 'missions', ['royaume:voisins'] = 'voisins' })[vue] or 'commerce'
        f.service, f.responsable.effectif, f.responsable.rang, f.responsable.efficacite, f.responsable.etats = PL.SERVICES[service], 7, 3, 110, { besoins = 10, moral = 0, bureau = 0 }
        f.ouvre = { maintenant = PL.OUVRE[service][3], ensuite = PL.OUVRE[service][4], seuil = (en and 'level ' or 'niveau ') .. 10 }
        f.menace = nil
    end
end
