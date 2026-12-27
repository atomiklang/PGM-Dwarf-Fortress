--@module = true
-- TradFr - Quˆtes : petites quˆtes pour guider une forteresse (fran‡ais / anglais).
-- Projet d'Atomiklang avec Claude. Base de connaissances : projet ® df-quetes-base.md ¯.
-- Panneau DFHack (overlay) : coches automatiques, conseils, quˆtes d‚bloqu‚es par les d‚couvertes.
-- Une quˆte par page : [<] [>] pour changer, [-] r‚duire en bouton, [x] masquer, [D‚placer] = gui/overlay.
-- Mode Ais‚ : cadeaux prŠs de l'expedition leader + rang + astuces. Mode gloire : rang + astuces.
-- Commandes : tradfr-quetes mode aide|gloire ; tradfr-quetes reset
-- Activer / d‚sactiver : bouton [PGM] > Quˆtes. Commandes : tradfr-quetes [mode aide|gloire | langue fr|en|auto | reset]
-- Fran‡ais / anglais : suit la langue de TradFr (drapeau), sauf choix propre au journal.
local overlay = require('plugins.overlay')
local RG = reqscript('tradfr/socle/reglages')
local hote = reqscript('tradfr/socle/hote')
local json = require('json')
local gui = require('gui')

local CLE = 'tradfr-quetes'

local etat
local revision_interface = 0
local function anglais()
    if etat and etat.langue then return etat.langue == 'en' end
    return RG.langue() ~= 'fr'   -- Linux (F12), Windows (PGM_WINDOWS_FR) ; sans traduction install‚e : anglais
end
local function T(q, champ) return q[champ .. (anglais() and '_en' or '_fr')] or q[champ .. '_fr'] or '' end

-------------------------------------------------------------------------------- lecture du jeu (tout est prot‚g‚)
-- journal : <jeu>/tradfr/quetes.log (erreurs et ‚tapes, pour Claude)
local JOURNAL = dfhack.getDFPath() .. '/tradfr/quetes.log'
local nb_journal = 0
local function journal(msg)
    if nb_journal > 200 then return end
    nb_journal = nb_journal + 1
    local f = io.open(JOURNAL, 'a')
    if f then f:write(os.date('%H:%M:%S ') .. tostring(msg) .. '\n'); f:close() end
end
do local f = io.open(JOURNAL, 'w'); if f then f:write('tradfr-quetes : charg‚\n'); f:close() end end

local function sur(f, ...) local ok, r = pcall(f, ...); if ok then return r end return nil end

-- Read-only snapshot scoped to one verification pass; never reused next tick.
local lecture_cache
local function liste_citoyens()
    if lecture_cache and lecture_cache.citoyens then return lecture_cache.citoyens end
    local units = dfhack.units.getCitizens()
    if lecture_cache then lecture_cache.citoyens = units end
    return units
end
local function citoyens() return sur(function() return #liste_citoyens() end) or 0 end

local function nom_type(enum, v) return sur(function() return enum[v] end) or '' end

-- compte les bƒtiments termin‚s qui v‚rifient test(b)
local function compte_batiments(test)
    if lecture_cache and lecture_cache.batiments[test] ~= nil then
        return lecture_cache.batiments[test]
    end
    local result = sur(function()
        local n = 0
        for _, b in ipairs(df.global.world.buildings.all) do
            if test(b) then
                local fini = sur(function() return b:getBuildStage() >= b:getMaxBuildStage() end)
                if fini ~= false then n = n + 1 end
            end
        end
        return n
    end) or 0
    if lecture_cache then lecture_cache.batiments[test] = result end
    return result
end
local predicats = {bat={}, atelier={}, four={}, piege={}}
local function predicat(groupe, nom, creer)
    local cache = predicats[groupe]
    if not cache[nom] then cache[nom] = creer() end
    return cache[nom]
end
local function bat(nom) return predicat('bat', nom, function() return function(b) return b:getType() == df.building_type[nom] end end) end
local function atelier(nom) return predicat('atelier', nom, function() return function(b) return b:getType() == df.building_type.Workshop and b.type == df.workshop_type[nom] end end) end
local function four(nom) return predicat('four', nom, function() return function(b) return b:getType() == df.building_type.Furnace and b.type == df.furnace_type[nom] end end) end
local function piege(nom) return predicat('piege', nom, function() return function(b) return b:getType() == df.building_type.Trap and b.trap_type == df.trap_type[nom] end end) end

local function dehors(x, y, z)
    return sur(function() local d = dfhack.maps.getTileFlags(x, y, z); return d.outside end) or false
end

-- zones (civzones) dont le nom de type contient un des mots
local function zones(mots, test)
    return sur(function()
        local n = 0
        for _, z in ipairs(df.global.world.buildings.other.ACTIVITY_ZONE) do
            local nom = string.lower(nom_type(df.civzone_type, z.type))
            for _, m in ipairs(mots) do
                if nom:find(m, 1, true) and (not test or test(z)) then n = n + 1; break end
            end
        end
        return n
    end) or 0
end

local function stock_nourriture_dedans()
    return (sur(function()
        for _, sp in ipairs(df.global.world.buildings.other.STOCKPILE) do
            if sp.settings.flags.food and not dehors(sp.centerx, sp.centery, sp.z) then return true end
        end
        return false
    end)) or false
end

local function stock_rebuts_dehors()                     -- v38 : un stock de d‚chets suffit (o— qu'il soit)
    return sur(function()
        for _, sp in ipairs(df.global.world.buildings.other.STOCKPILE) do
            local f = sp.settings and sp.settings.flags
            if f and f.refuse then return true end
        end
        return false
    end) or false
end

local function pont_relie()
    return compte_batiments(function(levier)
        if not piege('Lever')(levier) then return false end
        for _, mecanisme in ipairs(levier.linked_mechanisms) do
            local ref = dfhack.items.getGeneralRef(mecanisme, df.general_ref_type.BUILDING_HOLDER)
            local cible = ref and ref:getBuilding()
            if cible and cible:getType() == df.building_type.Bridge
                    and cible:getBuildStage() >= cible:getMaxBuildStage() then
                return true
            end
        end
        return false
    end) > 0
end

-- lieux (taverne, temple, h“pital...) du site
local function lieu(nom)
    return (sur(function()
        local site = dfhack.world.getCurrentSite()
        if not site then return false end
        for _, ab in ipairs(site.buildings) do
            if ab:getType() == df.abstract_building_type[nom] then return true end
        end
        return false
    end)) or false
end

-- minerai de m‚tal visible (comme locate-ore) : scan l‚ger, 1 fois par minute max, seulement avant le chapitre 5
local prochain_scan, bloc_minerai = 0, 0
local function minerai_visible()
    local maintenant = os.time()
    if maintenant < prochain_scan then return false end
    return (sur(function()
        local inorg = df.global.world.raws.inorganics.all
        local blocs = df.global.world.map.map_blocks
        local limite = math.min(bloc_minerai + 24, #blocs)
        while bloc_minerai < limite do
            local block = blocs[bloc_minerai]
            bloc_minerai = bloc_minerai + 1
            for _, ev in ipairs(block.block_events) do
                if ev:getType() == df.block_square_event_type.mineral then
                    local mat = inorg[ev.inorganic_mat]
                    if mat and #mat.metal_ore.mat_index > 0 then
                        for y = 0, 15 do for x = 0, 15 do
                            if math.floor(ev.tile_bitmask.bits[y] / 2 ^ x) % 2 == 1 then
                                local pos = xyz2pos(block.map_pos.x + x, block.map_pos.y + y, block.map_pos.z)
                                if dfhack.maps.isTileVisible(pos) then return true end
                            end
                        end end
                    end
                end
            end
        end
        if bloc_minerai >= #blocs then
            bloc_minerai, prochain_scan = 0, maintenant + 60
        end
        return false
    end)) or false
end

-- postes de nobles occup‚s
local function poste(code)
    return (sur(function()
        for _, u in ipairs(liste_citoyens()) do
            for _, p in ipairs(dfhack.units.getNoblePositions(u) or {}) do
                if p.position and p.position.code == code then return true end
            end
        end
        return false
    end)) or false
end

local function escouades()
    return sur(function()
        local ent = df.historical_entity.find(df.global.plotinfo.group_id)
        return ent and #ent.squads or 0
    end) or 0
end

-------------------------------------------------------------------------------- les quˆtes
-- chap : chapitre ; ok() : r‚ussite automatique (nil = … cocher … la main) ; visible() : condition d'apparition
local function terriers() return sur(function() return #df.global.plotinfo.burrows.list end) or 0 end

local QUETES = {
    { id='pause', chap=0, titre_fr="Regarder avant d'agir", titre_en="Look before you act",
      but_fr="Rep‚rer les dangers et choisir o— travailler avant de relancer le temps.", but_en="Spot threats and choose where to work before resuming.",
      p_fr="Seigneur, nous voil… arriv‚s. Donnez-moi un instant pour examiner les alentours du chariot avec vous.",
      p_en="My lord, we have arrived. Give me a moment to look over the ground around the wagon with you.",
      e_fr={ "Mettez le jeu en pause et rep‚rez vos 7 nains et le chariot.", "Dans Cr‚atures, regardez les autres ˆtres pr‚sents. Une bˆte sauvage n'est pas forc‚ment hostile : ouvrez sa fiche avant de d‚cider.", "Rep‚rez un endroit o— abriter les civils. Ne lancez pas vos premiers nains contre un monstre." },
      e_en={ "Pause and locate your seven dwarves and the wagon.", "In Creatures, inspect the other beings on the map. Wildlife is not necessarily hostile: open its details before deciding.", "Find somewhere to shelter civilians. Do not send your starting dwarves to fight a monster." },
      a_fr="Vous pouvez donner vos ordres pendant la pause.",
      a_en="You can issue orders while paused.",
      c={ { 'PLANT:NONE', 'PLANT_MAT:MUSHROOM_HELMET_PLUMP:STRUCTURAL', 10, "10 casques dodus", "10 plump helmets" } } },
    { id='chasse', chap=0, titre_fr="Prudence … la chasse", titre_en="Careful hunters",
      but_fr="Limiter les d‚placements isol‚s pendant l'installation.", but_en="Limit travel away from camp while setting up.",
      p_fr="Seigneur, nous sommes peu nombreux. Rappelez les chasseurs et les pˆcheurs le temps que je repŠre les abords du camp.",
      p_en="My lord, there are few of us. Call back the hunters and fishers while I survey the camp's surroundings.",
      e_fr={ "Ouvrez le menu du travail.", "Retirez la chasse et la pˆche … tous.", "Validez quand c'est fait." },
      e_en={ "Open the labor menu.", "Disable hunting and fishing for everyone.", "Click Done." },
      a_fr="",
      a_en="",
      c={ { 'BARREL:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 tonneaux", "2 barrels" } } },
    { id='nourriture', chap=0, titre_fr="Ranger la nourriture … l'int‚rieur", titre_en="Store food inside",
      but_fr="Rapprocher les provisions des ateliers et de la salle … manger.", but_en="Keep provisions near the workshops and dining hall.",
      p_fr="Seigneur, nos provisions sont encore prŠs du chariot. Faites tracer un stock de nourriture … l'abri. Nos porteurs pourront y ranger les vivres.",
      p_en="My lord, our supplies are still by the wagon. Mark out a food stockpile under cover. Our haulers can move the provisions there.",
      e_fr={ "Creusez une piŠce sous terre.", "Menu Stocks : choisissez Nourriture.", "Tracez le stock dans la piŠce." },
      e_en={ "Dig a room underground.", "Stockpiles menu: choose Food.", "Draw the stockpile in the room." },
      a_fr="",
      a_en="",
      c={ { 'SEEDS:NONE', 'PLANT_MAT:MUSHROOM_HELMET_PLUMP:SEED', 10, "10 graines de casque dodu", "10 plump helmet spawn" } } },
    { id='ferme', chap=1, titre_fr="PremiŠre ferme", titre_en="First farm",
      but_fr="Produire des plantes quand les provisions du voyage baissent.", but_en="Grow food as starting supplies run low.",
      p_fr="Seigneur, les r‚serves du voyage vont baisser. Donnez-moi un lopin sous terre pour semer nos casques dodus.",
      p_en="My lord, our wagon supplies will dwindle. Set aside a plot underground where we can sow our plump helmets.",
      e_fr={ "Trouvez de la terre ou de la boue sous terre.", "Construisez un terrain agricole dessus.", "Choisissez les casques dodus pour chaque saison." },
      e_en={ "Find soil or mud underground.", "Build a farm plot on it.", "Pick plump helmets for every season." },
      a_fr="Le casque dodu (plump helmet) se cultive sous terre toute l'ann‚e.",
      a_en="Plump helmets grow underground in every season.",
      c={ { 'BARREL:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 tonneaux", "2 barrels" } } },
    { id='cueillette', chap=1, titre_fr="Cueillette", titre_en="Gathering",
      but_fr="D‚signer une zone de cueillette et r‚cup‚rer des plantes.", but_en="Designate plants for gathering and bring some in.",
      p_fr="Seigneur, j'ai rep‚r‚ des plantes prŠs du camp. Nous pourrions les r‚colter pendant que les parcelles prennent.",
      p_en="My lord, I spotted plants near camp. We could gather them while our crops get established.",
      e_fr={ "Menu des ordres : Cueillir les plantes.", "S‚lectionnez une zone avec des buissons.", "Validez quand c'est fait." },
      e_en={ "Orders menu: Gather plants.", "Select an area with shrubs.", "Click Done." },
      a_fr="",
      a_en="",
      c={ { 'SEEDS:NONE', 'PLANT_MAT:MUSHROOM_HELMET_PLUMP:SEED', 5, "5 graines de casque dodu", "5 plump helmet spawn" } } },
    { id='alambic', chap=1, titre_fr="De la biŠre !", titre_en="Booze!",
      but_fr="Produire une boisson sur place avant d'‚puiser la r‚serve.", but_en="Brew a drink before the starting supply runs out.",
      p_fr="Seigneur, il nous faut de quoi boire quand les r‚serves du voyage seront ‚puis‚es. Gardez un contenant vide pour notre premiŠre fourn‚e.",
      p_en="My lord, we will need something to drink when the wagon supplies run out. Keep an empty container for our first batch.",
      e_fr={ "Construisez une distillerie (menu des ateliers).", "Gardez un tonneau ou une grande jarre vide.", "Brassez une premiŠre fourn‚e … partir de plantes, puis cliquez sur Valider." },
      e_en={ "Build a still (workshops menu).", "Keep an empty barrel or large pot.", "Brew a first batch from plants, then click Done." },
      a_fr="V‚rifiez les plantes … brasser et le r‚cipient vide si la tƒche ne d‚marre pas.",
      a_en="If brewing does not start, check for brewable plants and an empty container.",
      c={ { 'PLANT:NONE', 'PLANT_MAT:MUSHROOM_HELMET_PLUMP:STRUCTURAL', 10, "10 casques dodus … distiller", "10 plump helmets to brew" } } },
    { id='cuisine', chap=1, titre_fr="Des repas cuisin‚s", titre_en="Cooked meals",
      but_fr="Installer une cuisine et pr‚parer un repas.", but_en="Set up a kitchen and prepare a meal.",
      p_fr="Seigneur, les nains r‚clament un repas chaud. Gardons de quoi cuisiner sans entamer les semences et la r‚serve de brassage.",
      p_en="My lord, the dwarves want a hot meal. Let us cook without using up seed or brewing stock.",
      e_fr={ "Construisez une cuisine et assignez un cuisinier.", "Faites pr‚parer un repas simple.", "Validez quand le premier repas est prˆt." },
      e_en={ "Build a kitchen and assign a cook.", "Queue a simple meal.", "Click Done once the first meal is ready." },
      a_fr="Gardez les graines et les plantes … brasser … l'‚cart de la cuisine.",
      a_en="Keep seeds and brewing plants out of cooking.",
      c={ { 'PLANT:NONE', 'PLANT_MAT:MUSHROOM_HELMET_PLUMP:STRUCTURAL', 10, "10 casques dodus … cuisiner", "10 plump helmets to cook" } } },
    { id='sondage', chap=1,
      titre_fr="Descendre jusqu'… la pierre",
      titre_en="Dig down to stone",
      but_fr="Descendre jusqu'… la pierre.",
      but_en="Dig down to stone.",
      p_fr="La surface ne nous donnera pas toutes nos ressources. Pr‚parons un escalier de prospection sans ouvrir tout le sous-sol d'un coup.",
      p_en="The surface cannot supply everything. Let us prepare a prospecting stair without opening the entire underground at once.",
      e_fr={ "Prolongez un escalier vers le bas par petits tron‡ons ; gardez les cultures dans leur sol cultivable.", "· chaque palier, regardez les parois : pierre et minerais permettent d'autres ateliers. Gardez un accŠs que vous pouvez fermer.", "Pierre humide, pierre chaude ou brŠche : arrˆtez la d‚signation … cet endroit. On ne force pas le passage sans protection : le parcours S‚curit‚ du journal est d‚j… accessible." },
      e_en={ "Extend a stair downwards in short sections; keep crops on suitable farm soil.", "At each landing, inspect the walls: stone and ore support further workshops. Keep an access you can close.", "Damp stone, warm stone or a breach: stop digging there. Do not force a way through without protection: the Defense quest branch is already available." },
      a_fr="",
      a_en="" },
    { id='dechets', chap=1, titre_fr="Les d‚chets dehors", titre_en="Refuse outside",
      but_fr="Cr‚er un stock de d‚chets.", but_en="Create a refuse stockpile.",
      p_fr="Seigneur, les restes de repas et les cadavres pourrissent et d‚gagent du miasme. Donnons-leur un endroit … eux.",
      p_en="My lord, food scraps and corpses rot and give off miasma. Let us give them a place of their own.",
      e_fr={ "En bas de l'‚cran, bouton des stocks (pas ® Stocks ¯ en haut) : tracez un nouveau stock.", "Dans ses r‚glages, ne gardez que la cat‚gorie D‚chets.", "Validation automatique dŠs qu'il existe." },
      e_en={ "Bottom toolbar, stockpile button (not \"Stocks\" at the top): paint a new stockpile.", "In its settings, keep only the Refuse category.", "Completes as soon as it exists." },
      a_fr="Placez-le dehors et loin des entr‚es : le miasme reste alors … l'air libre.",
      a_en="Put it outside and away from entrances: the miasma then stays in the open air.",
      c={ { 'BED:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 3, "3 lits", "3 beds" } } },
    { id='lits', chap=1, titre_fr="Un dortoir pour le fort", titre_en="A dormitory for the fort",
      but_fr="Donner des lits aux nains dŠs la premiŠre saison.", but_en="Give the dwarves beds in their first season.",
      p_fr="Seigneur, les nains dorment encore par terre. Faites pr‚parer un dortoir commun pour les loger dŠs ce soir.",
      p_en="My lord, our dwarves are still sleeping on the floor. Have a shared dormitory prepared for them.",
      e_fr={ "Fabriquez des lits (atelier de charpentier).", "Posez-les, puis tracez une zone Dortoir sur la piŠce.", "Au moins 7, puis 8 pour 10 nains." },
      e_en={ "Make beds (carpenter's workshop).", "Place them, then mark the room as a Dormitory zone.", "At least 7, then 8 per 10 dwarves." },
      a_fr="",
      a_en="",
      c={ { 'TABLE:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 table", "1 table" },
          { 'CHAIR:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 chaise", "1 chair" } } },
    { id='refectoire', chap=1, titre_fr="Manger assis", titre_en="Dining hall",
      but_fr="Installer un endroit o— les nains peuvent manger assis.", but_en="Give dwarves a place to sit and eat.",
      p_fr="Seigneur, les porteurs mangent debout entre deux trajets. Installons des tables et des chaises prŠs des vivres.",
      p_en="My lord, the haulers are eating on their feet between trips. Let us set up tables and chairs near the supplies.",
      e_fr={ "Posez des tables et des chaises.", "Menu Zones : salle … manger sur ces meubles." },
      e_en={ "Place tables and chairs.", "Zones menu: dining hall over the furniture." },
      a_fr="",
      a_en="",
      c={ { 'WOOD:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 5, "5 rondins", "5 logs" } } },
    -- v33 : chapitre 16 ® Outils PGM ¯ : les aides DFHack visibles dans les ‚crans du jeu
    { id='pgm_aides', chap=16, titre_fr="Les aides de PGM", titre_en="PGM helpers",
      but_fr="Savoir ce que PGM fait d‚j… pour vous.", but_en="Know what PGM already does for you.",
      p_fr="Seigneur, des petites mains invisibles travaillent d‚j… pour nous. Voici ce qu'elles font, sans que vous ayez rien … r‚gler.",
      p_en="My lord, invisible helpers already work for us. Here is what they do, with nothing for you to set up.",
      e_fr={ "Les animaux bless‚s sont soign‚s … l'h“pital.", "Les chantiers bloqu‚s repartent tout seuls.", "Les vˆtements us‚s sont remplac‚s, et il reste toujours des graines … planter.", "Validez quand vous avez lu." },
      e_en={ "Injured animals are treated at the hospital.", "Stuck construction jobs restart by themselves.", "Worn clothes get replaced, and seeds are always kept for planting.", "Click Done when read." },
      a_fr="Ces aides viennent de DFHack. PGM les active dans chaque nouvelle forteresse.",
      a_en="These helpers come from DFHack. PGM enables them in every new fortress." },
    { id='pgm_plan', chap=16, titre_fr="Construire d'avance", titre_en="Plan ahead",
      but_fr="Placer un meuble que vous n'avez pas encore.", but_en="Place furniture you do not have yet.",
      p_fr="Seigneur, inutile d'attendre que le lit soit fabriqu‚ pour choisir sa place. Marquez-la maintenant, il sera pos‚ dŠs qu'il existera.",
      p_en="My lord, no need to wait for the bed to be made before choosing its spot. Mark it now; it will be placed as soon as it exists.",
      e_fr={ "Menu Construire : placez un lit, mˆme sans lit en stock.", "Le bƒtiment reste en attente (ic“ne d'horloge).", "Fabriquez un lit : il est install‚ tout seul.", "Validez quand c'est fait." },
      e_en={ "Build menu: place a bed, even with no bed in stock.", "The building waits (clock icon).", "Make a bed: it gets installed by itself.", "Click Done when done." },
      a_fr="Marche pour tous les bƒtiments : portes, tables, ateliers... C'est l'outil buildingplan de DFHack.",
      a_en="Works for every building: doors, tables, workshops... This is DFHack's buildingplan tool." },
    { id='pgm_stock_auto', chap=16, titre_fr="Des stocks qui trient seuls", titre_en="Self-sorting stockpiles",
      but_fr="Faire vendre ou fondre tout seul le contenu d'un stock.", but_en="Have a stockpile's contents traded or melted automatically.",
      p_fr="Seigneur, trier … la main ce qu'on vend aux caravanes prend des heures. Un stock peut le faire pour nous.",
      p_en="My lord, sorting by hand what we sell to caravans takes hours. A stockpile can do it for us.",
      e_fr={ "Cliquez sur un stock : de nouvelles cases apparaissent dans son panneau.", "Commerce : ce qui y est rang‚ part au d‚p“t quand une caravane arrive.", "Fonte : le m‚tal rang‚ ici est envoy‚ … la fonderie.", "Validez quand un stock est r‚gl‚." },
      e_en={ "Click a stockpile: new checkboxes appear in its panel.", "Trade: what is stored there goes to the depot when a caravan arrives.", "Melt: metal stored here is sent to the smelter.", "Click Done when a stockpile is set." },
      a_fr="Astuce : un stock ® butin gobelin ¯ en Fonte + Commerce vend ce qui n'a pas encore ‚t‚ fondu.",
      a_en="Tip: a goblin-loot stockpile set to Melt + Trade sells whatever was not melted yet." },
    { id='pgm_choix', chap=16, titre_fr="· vous de choisir", titre_en="Your call",
      but_fr="ConnaŒtre les aides que PGM laisse ‚teintes.", but_en="Know the helpers PGM leaves off.",
      p_fr="Seigneur, certaines aides d‚cident … votre place. PGM les laisse ‚teintes : … vous de voir si vous en voulez.",
      p_en="My lord, some helpers decide for you. PGM leaves them off: it is up to you.",
      e_fr={ "Fiche d'un champ : une case pour choisir les cultures tout seul.", "Abattage auto (autobutcher) : gardez un nombre fixe d'animaux.", "Coupe auto (autochop) : coupe des arbres quand le bois manque.", "Validez quand vous avez lu." },
      e_en={ "Farm plot sheet: a checkbox to pick crops automatically.", "Auto-butcher (autobutcher): keeps a fixed number of animals.", "Auto-chop (autochop): fells trees when wood runs low.", "Click Done when read." },
      a_fr="Pour les allumer : bouton DFHack > Panneau de contr“le > Automatisation.",
      a_en="To turn them on: DFHack button > Control panel > Automation." },
    { id='stocks', chap=15, titre_fr="Des stocks rang‚s", titre_en="Tidy stockpiles",
      but_fr="Cr‚er des stocks sp‚cialis‚s prŠs des ateliers concern‚s.", but_en="Place dedicated stockpiles near their workshops.",
      p_fr="Seigneur, les porteurs traversent le fort pour prendre une pierre. Rapprochons les r‚serves des postes qui en ont besoin.",
      p_en="My lord, haulers cross the fort to fetch one stone. Let us move supplies closer to where they are used.",
      e_fr={ "Faites des stocks sp‚cialis‚s prŠs des ateliers.", "Fabriquez des bacs et une ou deux brouettes … la charpenterie.", "Dans un stock de pierres ou de bois, autorisez au moins une brouette.", "Validez quand c'est rang‚." },
      e_en={ "Make specialized stockpiles near workshops.", "Make bins and one or two wheelbarrows at the carpenter's workshop.", "In a stone or wood stockpile, allow at least one wheelbarrow.", "Click Done when tidy." },
      a_fr="Avec une brouette, un porteur ramasse jusqu'… 10 objets proches du mˆme type en un trajet.",
      a_en="With a wheelbarrow, a hauler picks up to 10 nearby items of the same type in one trip.",
      c={ { 'BIN:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 bacs", "2 bins" } } },
    { id='admin', chap=15, titre_fr="Les administrateurs", titre_en="Administrators",
      but_fr="G‚rer les ordres, les stocks et les ‚changes.", but_en="Manage work orders, stock counts, and trade.",
      p_fr="Seigneur, je ne peux plus suivre seul les r‚serves et les commandes. Nommez les responsables du travail, des stocks et du commerce.",
      p_en="My lord, I can no longer track supplies and orders alone. Appoint officers for work orders, stocks, and trade.",
      e_fr={ "Posez une chaise, puis une zone Bureau dessus.", "Menu Nobles et administrateurs.", "Nommez gestionnaire, comptable et courtier." },
      e_en={ "Place a chair, then an Office zone on it.", "Nobles and administrators menu.", "Appoint manager, bookkeeper and broker." },
      a_fr="",
      a_en="",
      c={ { 'BLOCKS:NONE', 'INORGANIC:GRANITE', 5, "5 blocs de pierre", "5 stone blocks" } } },
    { id='ordres', chap=15, titre_fr="Ordres de travail", titre_en="Work orders",
      but_fr="Cr‚er un ordre et r‚gler la condition qui le d‚clenche.", but_en="Create a work order and set its trigger condition.",
      p_fr="Seigneur, je passe mes journ‚es … relancer les mˆmes commandes. Demandons au gestionnaire de suivre les r‚serves.",
      p_en="My lord, I spend my days reissuing the same jobs. Let us have the manager watch the supplies.",
      e_fr={ "Nommez un gestionnaire.", "Cr‚ez un ordre pour produire un objet utile.", "Ajoutez une condition de stock et validez." },
      e_en={ "Appoint a manager.", "Create an order for a useful item.", "Add a stock condition and click Done." },
      a_fr="",
      a_en="",
    },
    { id='reunion', chap=15, titre_fr="Point de rencontre", titre_en="Meeting area",
      but_fr="Pr‚voir un lieu o— les habitants peuvent se retrouver.", but_en="Set aside a place for dwarves to gather.",
      p_fr="Seigneur, les nains ont besoin d'un endroit o— se retrouver. R‚servons une salle prŠs du dortoir.",
      p_en="My lord, our dwarves need somewhere to gather. Let us set aside a room near the dormitory.",
      e_fr={ "Menu Zones : choisissez R‚union.", "Tracez-la dans une grande piŠce." },
      e_en={ "Zones menu: choose Meeting area.", "Draw it in a large room." },
      a_fr="",
      a_en="",
      c={ { 'CHAIR:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 chaise pour le bureau", "1 chair for the office" } } },
    { id='depot', chap=15, titre_fr="Prˆt pour la caravane", titre_en="Ready for trade",
      but_fr="Pr‚parer le d‚p“t et son accŠs avant le premier ‚change.", but_en="Prepare a depot and its access route before the first trade.",
      p_fr="Seigneur, pr‚voyons un d‚p“t avant la premiŠre caravane. Les marchands pourront nous apporter ce qui manque … la cit‚.",
      p_en="My lord, let us prepare a depot before the first caravan. The merchants can bring what our settlement lacks.",
      e_fr={ "Construisez un d‚p“t commercial (5x5).", "Gardez un chemin large de 3 cases jusqu'au bord." },
      e_en={ "Build a trade depot (5x5).", "Keep a 3-wide path to the map edge." },
      a_fr="",
      a_en="",
      c={ { 'DOOR:NONE', 'INORGANIC:GRANITE', 1, "1 porte", "1 door" } } },
    { id='porte', chap=2, titre_fr="Une porte … l'entr‚e", titre_en="A front door",
      but_fr="Pouvoir fermer l'accŠs principal du fort.", but_en="Make it possible to shut the main entrance.",
      p_fr="Seigneur, notre entr‚e est encore ouverte. Faites poser une porte pour que nous puissions fermer le passage.",
      p_en="My lord, our entrance is still open. Have a door fitted so we can shut the passage.",
      e_fr={ "Construisez une porte … l'entr‚e du fort." },
      e_en={ "Build a door at the fort entrance." },
      a_fr="V‚rifiez que la porte est autoris‚e au passage aprŠs sa pose.",
      a_en="After placing the door, check that passage is allowed.",
      c={ { 'TRAPPARTS:NONE', 'INORGANIC:GRANITE', 3, "3 m‚canismes", "3 mechanisms" } } },
    { id='pont', chap=2, titre_fr="Pont-levis et levier", titre_en="Drawbridge and lever",
      but_fr="Commander le pont depuis un levier dans le fort.", but_en="Operate the drawbridge from a lever inside the fort.",
      p_fr="Seigneur, je veux pouvoir fermer l'entr‚e depuis l'int‚rieur. Faites relier un pont-levis … un levier accessible depuis le fort.",
      p_en="My lord, I want to close the entrance from inside. Link a drawbridge to a lever we can reach from the fort.",
      e_fr={ "Construisez un pont devant l'entr‚e.", "Construisez un levier … l'int‚rieur.", "Reliez le levier au pont (m‚canismes)." },
      e_en={ "Build a bridge in front of the entrance.", "Build a lever inside.", "Link the lever to the bridge (mechanisms)." },
      a_fr="loignez les nains avant de tester le levier.",
      a_en="Move dwarves clear before testing the lever.",
      c={ { 'TRAPPARTS:NONE', 'INORGANIC:GRANITE', 2, "2 m‚canismes pour les piŠges", "2 mechanisms for traps" } } },
    { id='pieges', chap=2, titre_fr="Des piŠges", titre_en="Traps",
      but_fr="Prot‚ger un accŠs en pr‚servant le passage des chariots.", but_en="Protect an approach while keeping the wagon route clear.",
      p_fr="Seigneur, nos nains passent sans cesse par l'entr‚e. Faites poser un piŠge sur un accŠs que nous pouvons surveiller.",
      p_en="My lord, our dwarves keep passing through the entrance. Have a trap placed on an approach we can watch.",
      e_fr={ "Fabriquez une cage et un m‚canisme.", "Posez des piŠges cage dans le couloir d'entr‚e.", "Pas sur le chemin du d‚p“t." },
      e_en={ "Make a cage and a mechanism.", "Place cage traps in the entrance hall.", "Not on the depot path." },
      a_fr="Laissez un passage pour les chariots qui se rendent au d‚p“t.",
      a_en="Leave a route for wagons heading to the depot.",
      c={ { 'BLOCKS:NONE', 'INORGANIC:GRANITE', 5, "5 blocs de pierre", "5 stone blocks" } } },
    { id='humble', chap=2, titre_fr="Pas trop riche trop t“t", titre_en="Stay humble",
      but_fr="V‚rifier les accŠs avant d'agrandir le fort.", but_en="Review access routes before expanding the fort.",
      p_fr="Seigneur, la cit‚ prend forme. Avant de commander des ouvrages de luxe, passons en revue les accŠs et la route du d‚p“t.",
      p_en="My lord, the settlement is taking shape. Before ordering luxuries, let us check our entrances and the road to the depot.",
      e_fr={ "Rep‚rez l'accŠs principal, le levier et la route vers le d‚p“t.", "Validez quand vous avez compris." },
      e_en={ "Locate the main entrance, the lever, and the road to the depot.", "Click Done once understood." },
      a_fr="",
      a_en="",
      c={ { 'DOOR:NONE', 'INORGANIC:GRANITE', 2, "2 portes", "2 doors" } } },
    { id='terrier', chap=2, titre_fr="Un abri d'urgence", titre_en="An emergency burrow",
      but_fr="D‚finir un abri et v‚rifier les cases et habitants concern‚s.", but_en="Define a shelter and check its tiles and occupants.",
      p_fr="Seigneur, si l'alerte retentit, chacun doit savoir o— rentrer. Pr‚parons un terrier avec un accŠs aux r‚serves.",
      p_en="My lord, if the alarm sounds, everyone should know where to go. Let us mark a burrow with access to supplies.",
      e_fr={ "Menu Terriers : cr‚ez Abri avec les piŠces s–res, nourriture et boisson … l'int‚rieur du fort.", "Dans le lanceur DFHack, ouvrez gui/civ-alert et choisissez cet abri pour les civils.", "Quand tout est calme, testez l'alerte puis d‚sactivez-la. En danger, attendez le retour des civils avant de fermer les accŠs." },
      e_en={ "In Burrows, create Shelter covering safe rooms, food and drink inside the fort.", "In the DFHack launcher, open gui/civ-alert and choose this shelter for civilians.", "When safe, test the alert and then turn it off. During danger, wait for civilians to return before closing access." },
      a_fr="",
      a_en="" },
    { id='milice', chap=2, titre_fr="PremiŠre escouade", titre_en="First squad",
      but_fr="Former une premiŠre escouade autour d'un commandant.", but_en="Form a first squad under a militia commander.",
      p_fr="Seigneur, les volontaires attendent qu'on leur donne un chef. Je peux lib‚rer quelques nains du service des ateliers.",
      p_en="My lord, the volunteers are waiting for a leader. I can spare a few dwarves from the workshops.",
      e_fr={ "Dans Nobles et administrateurs, nommez un commandant de milice.", "Menu Escouades : Cr‚er une escouade, puis choisissez un uniforme de corps … corps adapt‚ au mat‚riel disponible.", "Affectez deux ou trois volontaires. Gardez des mineurs et producteurs de nourriture au travail ; retirez aux recrues minage, chasse et coupe du bois si leurs outils concurrencent les armes." },
      e_en={ "In Nobles and Administrators, appoint a militia commander.", "In Squads, create a squad and choose a melee uniform matching the equipment you have.", "Assign two or three volunteers. Keep miners and food workers available; remove mining, hunting and woodcutting from recruits if their tools conflict with weapons." },
      a_fr="",
      a_en="",
      c={ { 'ARMORSTAND:NONE', 'INORGANIC:GRANITE', 1, "1 pr‚sentoir d'armure", "1 armor stand" } } },
    { id='filon', chap=5, titre_fr="Un filon !", titre_en="Ore found!",
      but_fr="Extraire un minerai utile et pr‚parer son stockage.", but_en="Mine useful ore and prepare a place to store it.",
      p_fr="Seigneur, les mineurs ont marqu‚ un filon. Je voudrais garder les premiŠres pierres prŠs de la fonderie.",
      p_en="My lord, the miners marked a vein. I would like the first ore kept near the smelter.",
      e_fr={ "Minez le filon.", "Faites un stock de minerai prŠs des fours.", "Validez quand c'est fait." },
      e_en={ "Mine the vein.", "Make an ore stockpile near the furnaces.", "Click Done." },
      a_fr="",
      a_en="",
      c={ { 'WOOD:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 5, "5 rondins … br–ler", "5 logs to burn" } } },
    { id='symboles', chap=5, titre_fr="Les ‚tiquettes des matiŠres", titre_en="Material tags",
      but_fr="Lire les ‚tiquettes ajout‚es aprŠs le nom des matiŠres.", but_en="Read the tags added after material names.",
      p_fr="Seigneur, nos tailleurs ont not‚ l'usage de chaque pierre entre crochets. Apprenez-les, ils ‚vitent bien des erreurs.",
      p_en="My lord, our masons wrote the use of each stone in brackets. Learn them: they prevent many mistakes.",
      e_fr={ "[msafe] (magma safe) r‚siste au magma, [fondant] sert … l'acier, [combust.] donne du charbon ou du coke.", "[industrie] : pierre utile, ne la gaspille pas en blocs. [brassage], [cuisine], [comest.] : pour la nourriture.", "Dans un stock, tapez l'‚tiquette (par exemple ® fondant ¯) dans la recherche.", "Validez quand vous avez rep‚r‚ une pierre [fondant] ou [msafe] dans un stock." },
      e_en={ "[msafe] magma-safe, [flux] used for steel, [fuel] gives coal or coke.", "[eco]: useful stone, don't waste it on blocks. [brew], [cook], [edi]: for food.", "In a stockpile, type the tag (for example \"flux\") in the search.", "Click Done once you have found a [flux] or [msafe] stone in a stockpile." },
      a_fr="Le bouton [?] du panneau rappelle toutes les ‚tiquettes.",
      a_en="The [?] button of the panel lists every tag.",
      c={ { 'BLOCKS:NONE', 'INORGANIC:GRANITE', 10, "10 blocs de granite", "10 granite blocks" } } },
    { id='charbon', chap=5, titre_fr="Du combustible", titre_en="Fuel",
      but_fr="Mettre en place le four … bois et lancer la production de charbon.", but_en="Set up a wood furnace and start producing charcoal.",
      p_fr="Seigneur, il nous faut une r‚serve de combustible avant d'allumer les fours. Faites pr‚parer des rondins pour une premiŠre fourn‚e.",
      p_en="My lord, we need fuel before firing the furnaces. Have some logs set aside for a first batch.",
      e_fr={ "Construisez un four … bois.", "Lancez la production de charbon de bois.", "Validez aprŠs avoir obtenu du charbon." },
      e_en={ "Build a wood furnace.", "Queue a job to make charcoal.", "Click Done once you have charcoal." },
      a_fr="",
      a_en="",
      c={ { 'BAR:NONE', 'COAL:CHARCOAL', 5, "5 charbons de bois", "5 charcoal" } } },
    { id='fonderie', chap=5, titre_fr="Une fonderie", titre_en="A smelter",
      but_fr="Construire une fonderie et mettre un minerai … fondre.", but_en="Build a smelter and queue a job to smelt an ore.",
      p_fr="Seigneur, le minerai est arriv‚. Donnez-moi une fonderie et je pourrai faire livrer des lingots … la forge.",
      p_en="My lord, the ore is here. Give me a smelter and I can have bars sent to the forge.",
      e_fr={ "Construisez une fonderie.", "Cat‚gorie ® Fondre par m‚tal ¯ : choisissez le m‚tal voulu, la fonderie prend n'importe quel minerai qui en donne.", "Validez aprŠs avoir obtenu les premiers lingots." },
      e_en={ "Build a smelter.", "\"Smelt ores by product\" category: pick the metal you want, any ore that yields it will be used.", "Click Done once you have the first bars." },
      a_fr="Fondu par m‚tal, un minerai ne donne que ce m‚tal : la t‚tra‚drite ne donne plus d'argent.",
      a_en="Smelted by product, an ore yields only that metal: tetrahedrite gives no silver.",
      c={ { 'ANVIL:NONE', 'INORGANIC:IRON', 1, "1 enclume en fer", "1 iron anvil" } } },
    { id='forge', chap=5, titre_fr="Une forge", titre_en="A forge",
      but_fr="Construire une forge et rep‚rer les outils qu'elle peut produire.", but_en="Build a forge and inspect which tools it can make.",
      p_fr="Seigneur, les ateliers attendent leurs premiers outils en m‚tal. Il nous faut une enclume et un endroit pour travailler les lingots.",
      p_en="My lord, the workshops are waiting for metal tools. We need an anvil and somewhere to work our bars.",
      e_fr={ "Il faut une enclume.", "Construisez une forge.", "Commencez par des pioches et des haches." },
      e_en={ "You need an anvil.", "Build a metalsmith's forge.", "Start with picks and axes." },
      a_fr="",
      a_en="",
      c={ { 'BAR:NONE', 'INORGANIC:IRON', 5, "5 lingots de fer", "5 iron bars" } } },
    { id='acier', chap=5, titre_fr="L'acier", titre_en="Steel",
      but_fr="Produire de la fonte brute, puis une premiŠre fourn‚e d'acier.", but_en="Make pig iron, then your first batch of steel.",
      p_fr="Seigneur, avant que je promette de l'acier, v‚rifions nos lingots de fer, nos pierres fondantes et notre combustible.",
      p_en="My lord, before I promise steel, let us check our iron bars, flux stone, and fuel.",
      e_fr={ "R‚unissez du fer, un fondant et du charbon ou du coke.", "Faites de la fonte brute … la fonderie.", "Combinez fonte brute, fer, fondant et combustible pour produire de l'acier." },
      e_en={ "Gather iron, flux stone, and charcoal or coke.", "Make pig iron at the smelter.", "Combine pig iron, iron, flux and fuel to make steel." },
      a_fr="Mˆme au magma, ces recettes consomment encore du charbon ou du coke comme r‚actif.",
      a_en="Even with magma, these recipes still consume charcoal or coke as a reagent.",
      c={ { 'BAR:NONE', 'INORGANIC:STEEL', 2, "2 lingots d'acier", "2 steel bars" } } },
    { id='chambres', chap=3, titre_fr="Des chambres", titre_en="Bedrooms",
      but_fr="Remplacer progressivement le dortoir par des chambres.", but_en="Gradually move dwarves from the dormitory into bedrooms.",
      p_fr="Seigneur, le dortoir nous a bien servis. Pr‚parons des chambres individuelles … mesure que nous creusons de nouvelles salles.",
      p_en="My lord, the dormitory has served us well. Let us prepare private bedrooms as we dig out more rooms.",
      e_fr={ "Creusez des petites piŠces (2x2 suffit).", "Lit + porte dans chacune.", "Menu Zones : Chambre sur chaque lit." },
      e_en={ "Dig small rooms (2x2 is enough).", "Bed + door in each.", "Zones menu: Bedroom on each bed." },
      a_fr="",
      a_en="",
      c={ { 'BARREL:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 tonneaux pour la taverne", "2 barrels for the tavern" } } },
    { id='taverne', chap=3, titre_fr="Une taverne", titre_en="A tavern",
      but_fr="Cr‚er un lieu o— boire et se retrouver.", but_en="Create a place to drink and meet.",
      p_fr="Seigneur, nous avons les r‚serves pour ouvrir une taverne. Donnez-nous une salle o— partager un verre aprŠs le travail.",
      p_en="My lord, we have enough in reserve to open a tavern. Give us a hall where we can share a drink after work.",
      e_fr={ "Choisissez une zone de r‚union.", "Ajoutez-lui un lieu : Taverne.", "Vous pouvez nommer un tavernier et r‚gler l'accŠs des visiteurs." },
      e_en={ "Pick a meeting area.", "Add a location: Tavern.", "You can appoint a tavern keeper and set visitor access." },
      a_fr="",
      a_en="",
      c={ { 'STATUE:NONE', 'INORGANIC:GRANITE', 1, "1 statue pour le temple", "1 statue for the temple" } } },
    { id='temple', chap=3, titre_fr="Un temple", titre_en="A temple",
      but_fr="Donner aux nains un lieu de priŠre.", but_en="Give dwarves a place to worship.",
      p_fr="Seigneur, plusieurs nains me demandent une salle de priŠre. Une premiŠre salle ouverte … toutes les confessions leur donnera un lieu o— se recueillir.",
      p_en="My lord, several dwarves have asked for a place to pray. A first temple open to all faiths will give them somewhere to worship.",
      e_fr={ "Choisissez une piŠce avec une zone de r‚union.", "Ajoutez un lieu : Temple (toutes religions)." },
      e_en={ "Pick a room with a meeting area.", "Add a location: Temple (all religions)." },
      a_fr="",
      a_en="",
      c={ { 'SPLINT:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 attelles", "2 splints" },
          { 'CRUTCH:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 b‚quille", "1 crutch" } } },
    { id='hopital', chap=3, titre_fr="Un h“pital", titre_en="A hospital",
      but_fr="Pr‚parer une salle de soins avant les premiers bless‚s.", but_en="Prepare a hospital before the first injuries.",
      p_fr="Seigneur, je voudrais pr‚parer les soins avant le premier accident. R‚servez une salle pour les bless‚s et nommez un responsable m‚dical.",
      p_en="My lord, I want us ready before the first accident. Set aside a room for patients and appoint a chief medical dwarf.",
      e_fr={ "Lieu H“pital dans une piŠce avec des lits.", "Nommez un chef m‚dical.", "Ensuite, pr‚voyez du fil, du tissu, des attelles, des seaux et du savon." },
      e_en={ "Hospital location in a room with beds.", "Appoint a chief medical dwarf.", "Then supply thread, cloth, splints, buckets, and soap." },
      a_fr="",
      a_en="",
      c={ { 'COFFIN:NONE', 'INORGANIC:GRANITE', 2, "2 cercueils", "2 coffins" } } },
    { id='puits', chap=3, titre_fr="De l'eau pour l'h“pital", titre_en="Water for the hospital",
      but_fr="Un puits prŠs de l'h“pital, pour laver et faire boire les bless‚s.", but_en="A well near the hospital, to wash and water the wounded.",
      p_fr="Seigneur, les bless‚s ont besoin d'eau propre. S'il y a un ruisseau ou une riviŠre, un puits se fait vite.",
      p_en="My lord, the wounded need clean water. If there is a brook or river, a well is quick to make.",
      e_fr={ "PrŠs d'un ruisseau : d‚signez UNE case … canaliser juste au-dessus de l'eau.", "Construisez le puits sur ce trou (bloc, m‚canisme, seau, corde ou chaŒne)." },
      e_en={ "Next to a brook: designate ONE tile to channel right above the water.", "Build the well over that hole (block, mechanism, bucket, rope or chain)." },
      a_fr="Pas d'eau prŠs du fort ? Ce n'est pas press‚ : l'alcool suffit au d‚but. Plus tard : une citerne remplie par un canal, ou l'eau d'une caverne.",
      a_en="No water near the fort? No hurry: booze is enough early on. Later: a cistern filled by a channel, or cavern water.",
      c={ { 'SEEDS:NONE', 'PLANT_MAT:GRASS_TAIL_PIG:SEED', 10, "10 graines de queue-de-porc", "10 pig tail seeds" } } },
    { id='adieux', chap=3, titre_fr="Pr‚parer les adieux", titre_en="Prepare for loss",
      but_fr="Pr‚voir des tombes et de quoi comm‚morer les disparus.", but_en="Prepare tombs and a way to memorialize the missing.",
      p_fr="Seigneur, il nous faut un endroit pour veiller sur nos morts. Pr‚parez des tombes et gardez quelques dalles pour les absents.",
      p_en="My lord, we need a place to lay our dead to rest. Prepare some tombs and keep a few slabs for those we cannot recover.",
      e_fr={ "Construisez 3 cercueils ou dalles en tout.", "Menu Zones : Tombe sur chaque cercueil." },
      e_en={ "Build 3 coffins or slabs in total.", "Zones menu: Tomb on each coffin." },
      a_fr="Si le corps est introuvable, une dalle comm‚morative grav‚e peut apaiser le fant“me.",
      a_en="If the body is missing, an engraved memorial slab can put the ghost to rest.",
      c={ { 'BUCKET:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 seau", "1 bucket" },
          { 'CHAIN:NONE', 'PLANT_MAT:GRASS_TAIL_PIG:THREAD', 1, "1 corde", "1 rope" } } },
    { id='vetements', chap=3, titre_fr="S'habiller", titre_en="Clothing",
      but_fr="Pr‚parer les ateliers qui remplaceront les habits us‚s.", but_en="Set up workshops to replace worn clothing.",
      p_fr="Seigneur, les vˆtements du voyage commencent … s'user. Pr‚parez de quoi tisser et habiller la cit‚.",
      p_en="My lord, our travel clothes are starting to wear out. Set up workshops to weave cloth and dress the settlement.",
      e_fr={ "Cultivez de la queue-de-porc.", "Construisez un m‚tier … tisser.", "Construisez un atelier de tailleur." },
      e_en={ "Grow pig tails.", "Build a loom.", "Build a clothier's shop." },
      a_fr="",
      a_en="",
      c={ { 'WEAPON:ITEM_WEAPON_AXE_BATTLE', 'INORGANIC:COPPER', 2, "2 haches de guerre en cuivre", "2 copper battle axes" } } },
    { id='equiper', chap=13, titre_fr="quiper les soldats", titre_en="Equip the soldiers",
      but_fr="V‚rifier l'‚quipement port‚ dans le menu de l'escouade.", but_en="Check what the soldiers are actually wearing in the squad menu.",
      p_fr="Seigneur, j'ai vu des recrues arriver sans casque. Faisons l'appel avec leur ‚quipement sous les yeux.",
      p_en="My lord, I saw recruits report without helmets. Let us inspect their gear at muster.",
      e_fr={ "S‚lectionnez l'escouade, puis quipement : choisissez une arme de corps … corps et un bouclier disponibles. Achetez les objets manquants ou fabriquez-les avec le parcours M‚tallurgie.", "Comparez les objets r‚ellement port‚s aux objets assign‚s. Une ligne vide ou un objet inaccessible ne protŠge personne.", "Laissez-les s'‚quiper avant tout combat. Si n‚cessaire, utilisez le diagnostic de Military Reequip ; ce mod ne fabrique pas les objets manquants." },
      e_en={ "Select the squad, then Equipment: choose an available melee weapon and shield. Buy missing items or make them with the Metal quest branch.", "Compare what each soldier actually wears with the assigned gear. An empty slot or unreachable item offers no protection.", "Give them time to equip before fighting. Use Military Reequip's diagnostics if needed; it does not manufacture missing items." },
      a_fr="",
      a_en="",
      c={ { 'CHAIN:NONE', 'INORGANIC:IRON', 1, "1 chaŒne en fer", "1 iron chain" } } },
    { id='caserne', chap=13, titre_fr="Une caserne", titre_en="Barracks",
      but_fr="Cr‚er une zone Caserne, puis y affecter l'escouade pour l'entraŒnement.", but_en="Create a barracks zone and assign the squad to train there.",
      p_fr="Seigneur, nos recrues n'ont encore aucun endroit o— s'exercer. R‚servons-leur une salle prŠs de leur poste.",
      p_en="My lord, our recruits have nowhere to drill. Let us give them a room near their station.",
      e_fr={ "Menu Zones : tracez une Caserne dans une piŠce prot‚g‚e et accessible.", "Cliquez la caserne, puis l'ic“ne d'affectation des escouades. Affectez la v“tre et activez son usage EntraŒnement.", "Les lits et pr‚sentoirs ne sont pas n‚cessaires pour commencer. Le lieu est prˆt ; la prochaine ‚tape donne l'ordre de s'entraŒner." },
      e_en={ "In Zones, draw a Barracks in a safe, reachable room.", "Select the barracks and its squad assignment icon. Assign your squad and enable its Training use.", "Beds and racks are not needed to start. The location is ready; the next step gives the training order." },
      a_fr="",
      a_en="",
      c={ { 'HELM:ITEM_HELM_HELM', 'INORGANIC:COPPER', 2, "2 casques en cuivre", "2 copper helms" } } },
    { id='entrainement', chap=13,
      titre_fr="Faire r‚ellement entraŒner les recrues",
      titre_en="Get recruits actually training",
      but_fr="Faire r‚ellement entraŒner les recrues.",
      but_en="Get recruits actually training.",
      p_fr="Une caserne vide ne forme personne. Donnons une consigne et v‚rifions ce que font les soldats.",
      p_en="An empty barracks trains nobody. Let us issue an order and check what the soldiers actually do.",
      e_fr={ "Menu Escouades : cochez votre escouade et activez l'ordre EntraŒnement (ic“ne de hache).", "Laissez passer du temps. Regardez les tƒches des recrues : entraŒnement individuel ou d‚monstration, et non seulement leur pr‚sence dans la piŠce.", "Si rien ne d‚marre, v‚rifiez l'affectation de la caserne et annulez les ordres de d‚placement ou d'attaque encore actifs." },
      e_en={ "In Squads, check your squad and enable the Training order (axe icon).", "Let time pass. Inspect recruits' tasks: individual training or demonstrations, not just standing in the room.", "If training does not start, check barracks assignment and cancel any remaining move or attack orders." },
      a_fr="",
      a_en="" },
    { id='ordre_defense', chap=13,
      titre_fr="D‚placer puis rappeler une escouade",
      titre_en="Move a squad and call it back",
      but_fr="D‚placer puis rappeler une escouade.",
      but_en="Move a squad and call it back.",
      p_fr="Apprenons les ordres prŠs du fort avant de risquer nos recrues dehors.",
      p_en="Let us practise orders near the fort before risking recruits outside.",
      e_fr={ "En temps calme, cochez l'escouade dans Escouades. Choisissez Stationner/D‚placer et cliquez un point s–r prŠs de l'entr‚e.", "V‚rifiez que les membres rejoignent ce point. Cet ordre remplace leur activit‚ d'entraŒnement.", "Annulez l'ordre actif et remettez l'entraŒnement. Le terrier des civils ne remplace pas les ordres militaires." },
      e_en={ "When safe, check the squad in Squads. Choose Station/Move and select a safe spot near the entrance.", "Check that members reach the position. This order takes precedence over their training activity.", "Cancel the active order and resume training. A civilian burrow does not replace military orders." },
      a_fr="",
      a_en="" },
    { id='choisir_combat', chap=13,
      titre_fr="Agir contre une menace locale",
      titre_en="Deal with a local threat",
      but_fr="Agir contre une menace locale.",
      but_en="Deal with a local threat.",
      p_fr="On ne nettoie pas toute la carte avec des d‚butants. Choisissons ce qui peut ˆtre combattu et ce qui doit rester dehors.",
      p_en="Recruits cannot clear the whole map. Let us distinguish a manageable fight from a threat to keep outside.",
      e_fr={ "Mettez en pause. Ouvrez la fiche de la cr‚ature : o— est-elle, est-elle hostile, et quel chemin mŠne … elle ? Mettez les civils … l'abri.", "Pour une cible accessible et raisonnable, s‚lectionnez l'escouade ‚quip‚e et entraŒn‚e, puis Attaquer/Tuer et la cr‚ature vis‚e. V‚rifiez l'ordre avant de relancer.", "Surveillez le combat. Si la situation se d‚grade, annulez l'attaque et donnez un repli vers le fort ; ce n'est pas une t‚l‚portation.", "Gros monstre, groupe nombreux ou cible inaccessible : gardez les accŠs ferm‚s. AprŠs l'action, annulez les ordres, soignez les bless‚s et reprenez l'entraŒnement. Sans cible s–re, validez aprŠs lecture." },
      e_en={ "Pause. Inspect the creature: where is it, is it hostile, and what route reaches it? Shelter civilians.", "For a reachable, manageable target, select the equipped, trained squad, then Attack/Kill and the intended creature. Check the order before resuming.", "Watch the fight. If it goes badly, cancel the attack and order a retreat towards the fort; this does not teleport soldiers.", "For a huge monster, a large group or an unreachable target, keep access closed. Afterwards, cancel orders, treat injuries and resume training. With no safe target, confirm after reading." },
      a_fr="",
      a_en="" },
    { id='progression_militaire', chap=13,
      titre_fr="Faire progresser ses soldats",
      titre_en="Improve your soldiers",
      but_fr="Faire progresser ses soldats.",
      but_en="Improve your soldiers.",
      p_fr="Notre premier groupe sert … apprendre. Faisons-en une troupe fiable avant de chercher des adversaires plus dangereux.",
      p_en="Our first group is for learning. Let us make it reliable before seeking more dangerous opponents.",
      e_fr={ "Ouvrez la fiche d'un soldat et regardez ses comp‚tences d'arme, de bouclier et d'armure. L'entraŒnement r‚gulier les d‚veloppe.", "Choisissez ensuite un programme adapt‚ : EntraŒnement constant pour des soldats disponibles, ou altern‚ pour m‚nager le travail civil. Dans un programme personnalis‚, le minimum demand‚ ne doit pas d‚passer votre effectif.", "Am‚liorez l'‚quipement disponible progressivement : casque, protection du corps et des membres, puis meilleurs mat‚riaux. V‚rifiez ce qui est port‚ aprŠs chaque changement." },
      e_en={ "Inspect a soldier's weapon, shield and armor skills. Regular training improves them.", "Choose a suitable routine: Constant Training for available soldiers, or staggered training to preserve civilian work. In a custom schedule, do not require more trainees than the squad has.", "Improve available equipment gradually: helmet, body and limb protection, then better materials. Check what is actually worn after each change." },
      a_fr="",
      a_en="" },
    { id='pret80', chap=13, titre_fr="Une deuxiŠme escouade", titre_en="A second squad",
      but_fr="Former une deuxiŠme escouade quand le fort peut s'en charger.", but_en="Form a second squad when the fort can support one.",
      p_fr="Seigneur, une seule escouade ne peut pas toujours assurer la garde et l'entraŒnement en mˆme temps.",
      p_en="My lord, one squad cannot always cover guard duty and training at the same time.",
      e_fr={ "Cr‚ez une deuxiŠme escouade.", "R‚glez ses p‚riodes d'entraŒnement quand l'effectif le permet." },
      e_en={ "Create a second squad.", "Set its training periods once you have enough dwarves." },
      a_fr="",
      a_en="",
      visible=function() return citoyens() >= 50 end,
      c={ { 'WEAPON:ITEM_WEAPON_PICK', 'INORGANIC:COPPER', 1, "1 pioche en cuivre", "1 copper pick" } } },
    { id='archers', chap=13, titre_fr="Des arbal‚triers", titre_en="Crossbow dwarves",
      but_fr="Pr‚parer l'‚quipement et un terrain de tir affect‚ … l'escouade.", but_en="Prepare ranged gear and a range assigned to the squad.",
      p_fr="Seigneur, les arbal‚triers ont besoin de carreaux et d'un endroit o— s'exercer. Pr‚parons les deux avant de les poster.",
      p_en="My lord, the marksdwarves need bolts and somewhere to practice. Let us prepare both before stationing them.",
      e_fr={ "Escouade avec arbalŠtes et carreaux.", "Posez une cible de tir pour s'entraŒner.", "Construisez des fortifications … l'entr‚e." },
      e_en={ "Squad with crossbows and bolts.", "Place an archery target to train.", "Build fortifications at the entrance." },
      a_fr="",
      a_en="",
      ok=function() return compte_batiments(bat('ArcheryTarget')) > 0 end,
      c={ { 'AMMO:ITEM_AMMO_BOLTS', 'PLANT_MAT:NETHER_CAP:WOOD', 20, "20 carreaux en bois", "20 wooden bolts" } } },
    { id='armure', chap=13, titre_fr="Armure complŠte", titre_en="Full armor",
      but_fr="quiper une escouade avec l'armure pr‚vue par son uniforme.", but_en="Equip a squad with the armor assigned in its uniform.",
      p_fr="Seigneur, j'ai demand‚ la liste des piŠces manquantes. Faisons v‚rifier l'uniforme et ce que chacun porte.",
      p_en="My lord, I asked which pieces were missing. Let us check the uniform and what each dwarf is wearing.",
      e_fr={ "Fabriquez toutes les piŠces en fer ou acier.", "Uniforme de l'escouade : armure complŠte.", "Validez quand ils sont tous ‚quip‚s." },
      e_en={ "Make every piece in iron or steel.", "Squad uniform: full armor.", "Click Done when all are equipped." },
      a_fr="",
      a_en="" },
    { id='profondeur_sure', chap=6,
      titre_fr="Pr‚parer une descente plus profonde",
      titre_en="Prepare to go deeper",
      but_fr="Pr‚parer une descente plus profonde.",
      but_en="Prepare to go deeper.",
      p_fr="Nous pouvons prolonger la prospection, mais une nouvelle cavit‚ ne doit pas devenir une seconde entr‚e incontr“l‚e.",
      p_en="We can extend prospecting, but a new opening must not become an uncontrolled second entrance.",
      e_fr={ "Depuis l'escalier de prospection, descendez par petits tron‡ons et gardez les accŠs reli‚s … un chemin de repli.", "Pr‚voyez un passage que vous pouvez fermer avant de percer une cavit‚ ; ne comptez pas sur une simple porte contre tout monstre.", "· la d‚couverte d'une caverne, pause et arrˆt des d‚signations au-del… de la brŠche. Isolez l'accŠs et lisez la quˆte Caverne avant d'y envoyer civils ou soldats." },
      e_en={ "Continue down from the prospecting stair in short sections, keeping access connected to a retreat route.", "Plan a passage you can close before opening a cavity; a simple door does not stop every monster.", "On discovering a cavern, pause and cancel designations beyond the breach. Isolate access and read the Cavern quest before sending civilians or soldiers inside." },
      a_fr="",
      a_en="" },
    { id='caverne', chap=6, titre_fr="Une caverne !", titre_en="A cavern!",
      but_fr="Isoler la brŠche pour contr“ler l'accŠs … la caverne.", but_en="Seal the breach so cavern access stays under your control.",
      p_fr="Seigneur, les mineurs ont ouvert sur un vide immense. J'ai arrˆt‚ les all‚es et venues le temps de s‚curiser le passage.",
      p_en="My lord, the miners opened onto a vast cavern. I have stopped traffic while we secure the opening.",
      e_fr={ "Fermez la brŠche : mur, porte ou pont.", "Validez quand c'est ferm‚." },
      e_en={ "Seal the breach: wall, door or bridge.", "Click Done once sealed." },
      a_fr="",
      a_en="",
      c={ { 'BLOCKS:NONE', 'INORGANIC:GRANITE', 5, "5 blocs pour murer", "5 blocks to wall off" } } },
    { id='betes', chap=6, titre_fr="Bˆtes oubli‚es", titre_en="Forgotten beasts",
      but_fr="Contr“ler l'accŠs aux cavernes et pr‚voir un repli.", but_en="Control cavern access and plan where dwarves can retreat.",
      p_fr="Seigneur, les ‚claireurs ont vu des traces en bas. Fixons un point de repli avant de reprendre l'exploration.",
      p_en="My lord, the scouts saw tracks below. Let us establish a fallback point before we explore again.",
      e_fr={ "Gardez un seul accŠs … la caverne, avec un pont.", "Validez quand c'est prˆt." },
      e_en={ "Keep a single cavern access, with a bridge.", "Click Done when ready." },
      a_fr="",
      a_en="",
      c={ { 'CAGE:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 cages", "2 cages" } } },
    { id='magma', chap=6, titre_fr="Le magma", titre_en="Magma",
      but_fr="Installer un atelier … magma prŠs d'une source accessible.", but_en="Install a magma workshop near an accessible source.",
      p_fr="Seigneur, la pierre est chaude. Si du magma est accessible, r‚servons-lui des ateliers adapt‚s.",
      p_en="My lord, the stone is warm. If we can reach magma, let us set aside suitable workshops for it.",
      e_fr={ "Rep‚rez une source de magma accessible.", "Installez une fonderie ou une forge … magma … proximit‚.", "V‚rifiez que l'atelier a accŠs au magma avant de lui confier une tƒche." },
      e_en={ "Find an accessible magma source.", "Build a magma smelter or forge nearby.", "Verify that the workshop can draw magma before assigning a job." },
      a_fr="V‚rifiez les mat‚riaux expos‚s au magma avant d'ouvrir un passage.",
      a_en="Check the materials exposed to magma before opening a passage.",
      c={ { 'BOX:NONE', 'INORGANIC:GRANITE', 1, "1 coffre", "1 chest" },
          { 'CABINET:NONE', 'INORGANIC:GRANITE', 1, "1 armoire", "1 cabinet" } } },
    { id='boucherie', chap=9, titre_fr="Boucher et tanneur", titre_en="Butcher and tanner",
      but_fr="Mettre en place la boucherie et la tannerie.", but_en="Set up a butcher's shop and a tannery.",
      p_fr="Seigneur, quand la boucherie travaille, les peaux ne doivent pas attendre. Donnez au tanneur un atelier … c“t‚.",
      p_en="My lord, when the butcher works, hides should not sit around. Give the tanner a workshop nearby.",
      e_fr={ "Construisez une boucherie.", "Construisez une tannerie … c“t‚.", "Les peaux deviennent du cuir pour armures et sacs." },
      e_en={ "Build a butcher's shop.", "Build a tanner's shop next to it.", "Hides become leather for armor and bags." },
      a_fr="",
      a_en="",
      ok=function() return compte_batiments(atelier('Butchers')) > 0 and compte_batiments(atelier('Tanners')) > 0 end,
      c={ { 'BARREL:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 tonneaux pour la viande", "2 barrels for meat" } } },
    { id='paturage', chap=9, titre_fr="Un pƒturage", titre_en="A pasture",
      but_fr="Cr‚er un pƒturage et y affecter les animaux qui en ont besoin.", but_en="Create a pasture and assign the animals that need it.",
      p_fr="Seigneur, nos bˆtes se pressent autour du chariot. R‚servons une zone o— les brouteurs trouveront de l'herbe.",
      p_en="My lord, our animals are crowding the wagon. Let us set aside grass for the grazers.",
      e_fr={ "Menu Zones : Enclos / pƒturage sur de l'herbe.", "Assignez vos animaux … la zone." },
      e_en={ "Zones menu: Pen / pasture on grass.", "Assign your animals to it." },
      a_fr="",
      a_en="",
      ok=function() return zones({ 'pen', 'pasture' }) > 0 end,
      c={ { 'CAGE:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 cage", "1 cage" } } },
    { id='nichoirs', chap=9, titre_fr="Des oeufs", titre_en="Eggs",
      but_fr="Poser un poulailler accessible … une pondeuse.", but_en="Place a nest box a laying bird can reach.",
      p_fr="Seigneur, il y a du mouvement dans l'enclos des volailles. Pr‚parez quelques poulaillers et d‚cidons quels oeufs serviront aux repas.",
      p_en="My lord, the poultry pen is busy. Set out some nest boxes and let us decide which eggs are for meals.",
      e_fr={ "Fabriquez des poulaillers … l'atelier d'artisanat.", "Posez-les dans l'enclos des volailles." },
      e_en={ "Make nest boxes at a craftsdwarf's workshop.", "Place them in the poultry pen." },
      a_fr="Pour des poussins, pr‚voyez un mƒle et laissez les oeufs f‚cond‚s dans le poulailler.",
      a_en="For chicks, provide a male and leave fertilized eggs in the nest box.",
      ok=function() return compte_batiments(bat('NestBox')) > 0 end,
      c={ { 'BARREL:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 tonneau", "1 barrel" } } },
    { id='peche', chap=9, titre_fr="Pˆche", titre_en="Fishing",
      but_fr="Pr‚parer le traitement du poisson puis organiser la pˆche.", but_en="Set up fish processing and organize fishing.",
      p_fr="Seigneur, le bord de l'eau est enfin accessible. Avec une poissonnerie, les prises pourront ˆtre pr‚par‚es dŠs leur retour.",
      p_en="My lord, we can reach the water now. With a fishery, the catch can be cleaned as soon as it comes in.",
      e_fr={ "Construisez une poissonnerie.", "Activez le travail de pˆche pour 1 ou 2 nains." },
      e_en={ "Build a fishery.", "Enable fishing for 1 or 2 dwarves." },
      a_fr="",
      a_en="",
      ok=function() return compte_batiments(atelier('Fishery')) > 0 end,
      c={ { 'BIN:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 bac", "1 bin" } } },
    { id='moulin', chap=9, titre_fr="Moulin … bras", titre_en="Quern",
      but_fr="Installer un moulin … bras et lui fournir une plante adapt‚e.", but_en="Install a quern and bring it a suitable plant.",
      p_fr="Seigneur, nous avons du grain et d'autres plantes … moudre. Une meule … bras suffira pour les premiŠres fourn‚es.",
      p_en="My lord, we have grain and other plants to grind. A hand mill will do for our first batches.",
      e_fr={ "Fabriquez une meule (ma‡on).", "Construisez un moulin … bras.", "Moulin … eau plus tard : plus rapide." },
      e_en={ "Make a millstone (mason).", "Build a quern.", "Water mill later: faster." },
      a_fr="",
      a_en="",
      ok=function() return compte_batiments(atelier('Quern')) + compte_batiments(atelier('Millstone')) > 0 end,
      c={ { 'SEEDS:NONE', 'PLANT_MAT:GRASS_TAIL_PIG:SEED', 5, "5 graines de queue-de-porc", "5 pig tail seeds" } } },
    { id='ruches', chap=9, titre_fr="Abeilles et miel", titre_en="Bees and honey",
      but_fr="Installer une colonie dans une ruche construite.", but_en="Populate a built hive with a colony.",
      p_fr="Seigneur, on m'a signal‚ des abeilles sauvages. Si nous trouvons une colonie, r‚servons-lui un coin tranquille.",
      p_en="My lord, someone spotted wild bees. If we find a colony, let us give it a quiet spot.",
      e_fr={ "· l'atelier d'artisanat, fabriquez une ruche en pierre ou en bois. Posez-la via Construire, Ateliers, Agriculture, Ruche, prŠs d'une case de surface.", "Menu Travail : autorisez l'apiculture. Cliquez la ruche construite et activez Installer une colonie ; un apiculteur ira chercher une colonie sauvage accessible sans danger.", "D‚sactivez la r‚colte sur cette premiŠre ruche pour conserver une colonie mŠre. Validez seulement quand des abeilles vivantes y apparaissent." },
      e_en={ "At the craftsdwarf's workshop, make a stone or wooden hive. Place it via Build, Workshops, Farming, Hive, near an above-ground tile.", "In Labors, allow beekeeping. Select the built hive and enable Install colony; a beekeeper will fetch a safely accessible wild colony.", "Disable harvesting on this first hive to keep a breeding colony. Confirm only once live bees appear inside." },
      a_fr="",
      a_en="",
      c={ { 'TOOL:ITEM_TOOL_JUG', 'INORGANIC:GRANITE', 1, "1 cruche", "1 jug" } } },
    { id='ruches_recolte', chap=9,
      titre_fr="R‚colter sans perdre ses abeilles",
      titre_en="Harvest without losing your bees",
      but_fr="R‚colter sans perdre ses abeilles.",
      but_en="Harvest without losing your bees.",
      p_fr="Gardons une colonie mŠre pour peupler les ruches de production.",
      p_en="Let us keep a breeding colony to populate production hives.",
      e_fr={ "Posez une seconde ruche et autorisez l'installation d'une colonie. La colonie mŠre pourra l'approvisionner quand elle sera prˆte … se diviser.", "Sur la ruche de production, autorisez la r‚colte et gardez une cruche vide accessible. La production prend plusieurs mois ; la r‚colte d‚truit cette colonie.", "Pour obtenir du miel, pressez le rayon … la presse … vis avec une autre cruche vide. Ne r‚coltez pas la colonie mŠre." },
      e_en={ "Place a second hive and allow colony installation. The breeding colony can populate it once ready to split.", "Enable harvesting on the production hive and keep an empty jug accessible. Production takes several months; harvesting destroys this colony.", "To obtain honey, press the honeycomb at a screw press with another empty jug. Do not harvest the breeding colony." },
      a_fr="",
      a_en="" },
    { id='artisan', chap=10, titre_fr="Objets … vendre", titre_en="Goods to sell",
      but_fr="Installer un atelier d'artisan et lancer une production … vendre.", but_en="Set up a craftsdwarf's workshop and start making goods to sell.",
      p_fr="Seigneur, le d‚p“t se remplit mieux avec des objets finis qu'avec nos surplus de roche. L'artisan peut s'en charger.",
      p_en="My lord, the depot fills better with finished goods than spare rock. A craftsdwarf can see to that.",
      e_fr={ "Construisez un atelier d'artisan.", "Ordre de travail : figurines ou gobelets en pierre." },
      e_en={ "Build a craftsdwarf's workshop.", "Work order: stone figurines or mugs." },
      a_fr="",
      a_en="",
      ok=function() return compte_batiments(atelier('Craftsdwarfs')) > 0 end,
      c={ { 'BOULDER:NONE', 'INORGANIC:GRANITE', 5, "5 pierres", "5 stones" } } },
    { id='joaillier', chap=10, titre_fr="Les gemmes", titre_en="Gems",
      but_fr="Installer un atelier de joaillier et tailler une gemme.", but_en="Set up a jeweler's workshop and cut a gem.",
      p_fr="Seigneur, les mineurs me remettent des gemmes brutes. R‚servons-en quelques-unes, puis donnons le reste au joaillier.",
      p_en="My lord, the miners brought me rough gems. Let us keep a few in reserve and give the rest to the jeweler.",
      e_fr={ "Construisez un atelier de joaillier.", "Taillez les gemmes, puis sertissez-les dans des objets." },
      e_en={ "Build a jeweler's workshop.", "Cut gems, then encrust items with them." },
      a_fr="Gardez quelques gemmes brutes pour les humeurs ‚tranges.",
      a_en="Keep a few rough gems for strange moods.",
      ok=function() return compte_batiments(atelier('Jewelers')) > 0 end },
    { id='verre', chap=10, titre_fr="Le verre", titre_en="Glass",
      but_fr="Pr‚parer une source de sable et un four de verrier.", but_en="Prepare a source of sand and a glass furnace.",
      p_fr="Seigneur, si le site fournit du sable, nous pouvons le transformer en r‚cipients utiles. Pr‚voyez des sacs pour le transport.",
      p_en="My lord, if the site has sand, we can turn it into useful containers. Set aside bags to carry it.",
      e_fr={ "Trouvez du sable (couche de sable).", "Construisez un four de verrier.", "Ramassez le sable dans des sacs." },
      e_en={ "Find sand (sand layer).", "Build a glass furnace.", "Collect sand into bags." },
      a_fr="",
      a_en="",
      ok=function() return compte_batiments(four('GlassFurnace')) + compte_batiments(four('MagmaGlassFurnace')) > 0 end },
    { id='poterie', chap=10, titre_fr="Argile et poterie", titre_en="Clay and pottery",
      but_fr="Pr‚parer la collecte d'argile et construire un four.", but_en="Prepare clay collection and build a kiln.",
      p_fr="Seigneur, le bois commence … manquer pour les tonneaux. Si nous avons de l'argile, lan‡ons la fabrication de jarres.",
      p_en="My lord, wood is running short for barrels. If we have clay, let us start making pots.",
      e_fr={ "Trouvez de l'argile.", "Construisez un four … c‚ramique.", "R‚coltez l'argile, puis cuisez-la." },
      e_en={ "Find clay.", "Build a kiln.", "Collect clay, then fire it." },
      a_fr="Les r‚cipients en argile doivent ˆtre cuits avant utilisation.",
      a_en="Clay containers must be fired before use.",
      ok=function() return compte_batiments(four('Kiln')) + compte_batiments(four('MagmaKiln')) > 0 end },
    { id='savon', chap=10, titre_fr="Le savon", titre_en="Soap",
      but_fr="Pr‚parer de la lessive et une graisse utilisable pour fabriquer du savon.", but_en="Prepare lye and a suitable fat to manufacture soap.",
      p_fr="Seigneur, l'h“pital m'a demand‚ du savon. Il faut d'abord pr‚parer ce que le savonnier devra m‚langer.",
      p_en="My lord, the hospital asked me for soap. First we need to prepare what the soap maker will combine.",
      e_fr={ "Fabriquez de la cendre, puis de la lessive avec de l'eau … la cendrerie.", "Pr‚parez du suif … partir de graisse ou r‚cup‚rez de l'huile adapt‚e.", "Fabriquez du savon … la savonnerie, puis validez." },
      e_en={ "Make ash, then use water at the ashery to make lye.", "Render fat into tallow or obtain suitable oil.", "Make soap at the soap maker's workshop, then click Done." },
      a_fr="",
      a_en="",
      c={ { 'BUCKET:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 seau", "1 bucket" } } },
    { id='gravure', chap=10, titre_fr="Lisser et graver", titre_en="Smooth and engrave",
      but_fr="Lisser puis graver une partie de la salle.", but_en="Smooth and then engrave part of the room.",
      p_fr="Seigneur, la grande salle est encore brute. Demandons aux graveurs de l'am‚nager avant d'y recevoir les habitants.",
      p_en="My lord, the main hall is still rough. Let us ask the engravers to finish it before we open it to the residents.",
      e_fr={ "Menu Creuser : Lisser les murs et le sol.", "Puis Graver.", "Validez quand une piŠce est grav‚e." },
      e_en={ "Dig menu: Smooth walls and floor.", "Then Engrave.", "Click Done when a room is engraved." },
      a_fr="",
      a_en="" },
    { id='energie', chap=11, titre_fr="L'‚nergie", titre_en="Power",
      but_fr="Assembler une source d'‚nergie et observer la transmission.", but_en="Build a power source and observe the transmission.",
      p_fr="Seigneur, la pompe demandera de la force. Commen‡ons par une source d'‚nergie et un trajet pour les axes.",
      p_en="My lord, the pump will need power. Let us start with a power source and a route for the axles.",
      e_fr={ "Construisez une roue … eau sur une riviŠre (ou un moulin … vent).", "Reliez-la avec des axes et engrenages." },
      e_en={ "Build a water wheel on a river (or a windmill).", "Connect it with axles and gears." },
      a_fr="",
      a_en="",
      ok=function() return compte_batiments(bat('WaterWheel')) + compte_batiments(bat('Windmill')) > 0 end,
      c={ { 'TRAPPARTS:NONE', 'INORGANIC:GRANITE', 2, "2 m‚canismes", "2 mechanisms" } } },
    { id='pompe', chap=11, titre_fr="Une pompe", titre_en="A pump",
      but_fr="Construire une pompe et v‚rifier son sens de fonctionnement.", but_en="Build a pump and check which way it moves water.",
      p_fr="Seigneur, nous pourrions remonter l'eau pour les ateliers. Testons une pompe sur un petit volume avant de la raccorder.",
      p_en="My lord, we could lift water to the workshops. Let us test a pump on a small volume before connecting it.",
      e_fr={ "Construisez une pompe … vis au-dessus de l'eau.", "Donnez-lui un nain ou de l'‚nergie." },
      e_en={ "Build a screw pump above water.", "Power it with a dwarf or a wheel." },
      a_fr="Testez avec une petite quantit‚ d'eau avant d'ouvrir l'arriv‚e principale.",
      a_en="Test with a small amount of water before opening the main supply.",
      ok=function() return compte_batiments(bat('ScrewPump')) > 0 end },
    { id='citerne', chap=11, titre_fr="Une citerne", titre_en="A cistern",
      but_fr="Cr‚er une r‚serve d'eau et v‚rifier la fermeture de son arriv‚e.", but_en="Build a reservoir and test its shutoff.",
      p_fr="Seigneur, le puits serait plus pratique avec une r‚serve proche. Pr‚parons la fermeture de l'arriv‚e avant de laisser couler l'eau.",
      p_en="My lord, the well would be more useful with a nearby reservoir. Let us prepare a shutoff before introducing water.",
      e_fr={ "Creusez une salle sous le puits.", "Remplissez-la par un canal avec une vanne.", "Validez quand elle est pleine." },
      e_en={ "Dig a room under the well.", "Fill it through a channel with a floodgate.", "Click Done when full." },
      a_fr="Pr‚voyez un moyen de couper l'arriv‚e avant de remplir la citerne.",
      a_en="Provide a way to shut off the inlet before filling the cistern." },
    { id='vendre', chap=12, titre_fr="Bien vendre", titre_en="Trade well",
      but_fr="Conclure un ‚change en tenant compte du b‚n‚fice des marchands.", but_en="Complete a trade that leaves the merchants a profit.",
      p_fr="Seigneur, le courtier a ‚tabli ses prix. Regardons ce que la caravane demande en ‚change des fournitures qui nous manquent.",
      p_en="My lord, the broker has assessed the goods. Let us see what the caravan wants for the supplies we need.",
      e_fr={ "Ouvrez l'‚cran d'‚change avec le courtier.", "Composez un ‚change qui laisse un b‚n‚fice aux marchands.", "Validez quand l'‚change a ‚t‚ accept‚." },
      e_en={ "Open the trade screen with your broker.", "Offer a deal that leaves the merchants a profit.", "Click Done once the deal is accepted." },
      a_fr="",
      a_en="" },
    { id='commander', chap=12, titre_fr="Passer commande", titre_en="Place requests",
      but_fr="Demander des marchandises lors de l'entretien commercial.", but_en="Request goods during the trade meeting.",
      p_fr="Seigneur, la personne de liaison est arriv‚e. J'ai not‚ ce qui manque … nos ateliers pour l'an prochain.",
      p_en="My lord, the liaison has arrived. I listed what our workshops will need next year.",
      e_fr={ "Attendez l'entretien avec la personne de liaison.", "Demandez des marchandises dont la cit‚ a besoin, si l'entretien le permet.", "Validez aprŠs avoir pass‚ commande." },
      e_en={ "Wait for the meeting with the liaison.", "Request supplies for the settlement if the meeting allows it.", "Click Done after placing requests." },
      a_fr="",
      a_en="" },
    { id='diplomatie', chap=12, titre_fr="Un messager pour la cit‚", titre_en="A messenger for the settlement",
      but_fr="Envoyer une mission diplomatique depuis la carte du monde.", but_en="Send a diplomatic mission from the world map.",
      p_fr="Seigneur, la cit‚ peut prendre contact avec ses voisins. Donnons … un messager une mission dont nous pourrons suivre le r‚sultat.",
      p_en="My lord, the settlement can contact its neighbors. Let us send a messenger on a mission whose outcome we can follow.",
      e_fr={ "Ouvrez la carte du monde en bas … droite. Survolez les sites voisins pour rep‚rer leur peuple et leur civilisation.", "Pour une d‚marche diplomatique, nommez un messager dans Nobles et administrateurs.", "S‚lectionnez un site et lisez les actions propos‚es. Si une prise de contact est disponible, choisissez-la et affectez votre messager … la mission.", "Consultez la liste des missions et les rapports pour suivre la r‚ponse." },
      e_en={ "Open the world map at the lower right. Hover over nearby sites to identify their people and civilization.", "For diplomacy, appoint a messenger in Nobles and Administrators.", "Select a site and read the available actions. If making contact is offered, select it and assign your messenger.", "Check the mission list and reports for the outcome." },
      a_fr="",
      a_en="" },
    { id='noble', chap=7, titre_fr="Accueillir un noble", titre_en="Room for a noble",
      but_fr="Am‚nager les piŠces indiqu‚es dans le menu des nobles.", but_en="Prepare the rooms listed in the nobles screen.",
      p_fr="Seigneur, on me demande de pr‚parer des piŠces pour un noble. V‚rifions d'abord la liste de ses exigences.",
      p_en="My lord, I have been asked to prepare rooms for a noble. Let us check the list of requirements first.",
      e_fr={ "Bureau, chambre et salle … manger bien meubl‚s.", "Gravez les murs.", "Ajoutez coffre et armoire." },
      e_en={ "Well-furnished office, bedroom and dining room.", "Engrave the walls.", "Add a chest and cabinet." },
      a_fr="",
      a_en="",
      c={ { 'TOOL:ITEM_TOOL_BOOKCASE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 ‚tagŠre", "1 bookcase" } } },
    { id='justice', chap=7, titre_fr="Justice", titre_en="Justice",
      but_fr="Cr‚er une prison et y installer des moyens de d‚tention.", but_en="Set up a dungeon and furnish it for detention.",
      p_fr="Seigneur, les plaintes s'accumulent sur mon bureau. Il nous faut un lieu d‚sign‚ pour les d‚tentions.",
      p_en="My lord, complaints are piling up on my desk. We need a designated place for detention.",
      e_fr={ "Menu Zones : Prison.", "Pose cages ou chaŒnes dedans (1 pour 10 nains).", "Nommez un capitaine de la garde." },
      e_en={ "Zones menu: Dungeon.", "Place cages or chains in it (1 per 10 dwarves).", "Appoint a captain of the guard." },
      a_fr="",
      a_en="",
      c={ { 'SHIELD:ITEM_SHIELD_SHIELD', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 boucliers", "2 shields" } } },
    { id='bibliotheque', chap=7, titre_fr="Une bibliothŠque", titre_en="A library",
      but_fr="Cr‚er un lieu BibliothŠque o— ‚crire, lire et ranger les ouvrages.", but_en="Create a library for writing, reading, and storing books.",
      p_fr="Seigneur, les scribes me r‚clament des ‚tagŠres et des tables. Nous pouvons leur offrir une bibliothŠque.",
      p_en="My lord, the scribes keep asking for shelves and tables. We can give them a library.",
      e_fr={ "Posez ‚tagŠres et tables.", "Ajoutez un lieu : BibliothŠque." },
      e_en={ "Place bookcases and tables.", "Add a location: Library." },
      a_fr="",
      a_en="",
      c={ { 'STATUE:NONE', 'INORGANIC:GRANITE', 1, "1 statue", "1 statue" } } },
    { id='guilde', chap=7, titre_fr="Une guilde", titre_en="A guildhall",
      but_fr="Cr‚er une salle de guilde pour le m‚tier choisi.", but_en="Create a guildhall for the chosen profession.",
      p_fr="Seigneur, les gens d'un mˆme m‚tier cherchent un endroit o— se retrouver. Gardons une salle pour leur guilde.",
      p_en="My lord, workers of the same trade want somewhere to meet. Let us reserve a hall for their guild.",
      e_fr={ "Attendez la demande de la guilde.", "Ajoutez un lieu : Salle de guilde." },
      e_en={ "Wait for the guild's request.", "Add a location: Guildhall." },
      a_fr="",
      a_en="",
      c={ { 'BLOCKS:NONE', 'INORGANIC:GRANITE', 5, "5 blocs de pierre", "5 stone blocks" } } },
    { id='soleil', chap=7, titre_fr="Prendre l'air", titre_en="Get some sun",
      but_fr="Am‚nager un lieu ext‚rieur accessible depuis le fort.", but_en="Create an outdoor gathering place reachable from the fort.",
      p_fr="Seigneur, nous passons l'ann‚e sous terre. Une cour … ciel ouvert ferait du bien aux habitants.",
      p_en="My lord, we spend the year below ground. An open courtyard would do the residents good.",
      e_fr={ "Cr‚ez une zone de r‚union dehors, prot‚g‚e.", "Validez quand c'est fait." },
      e_en={ "Make a protected outdoor meeting area.", "Click Done." },
      a_fr="",
      a_en="",
      c={ { 'STATUE:NONE', 'INORGANIC:GRANITE', 1, "1 statue", "1 statue" } } },
    { id='siege', chap=14, titre_fr="Engins de siŠge", titre_en="Siege engines",
      but_fr="Mettre un engin de siŠge en service dans la forteresse.", but_en="Set up a working siege engine in the fortress.",
      p_fr="Seigneur, l'atelier a de la place pour pr‚parer un engin. Il nous faudra ensuite un emplacement et des munitions.",
      p_en="My lord, the workshop has room to make an engine. We will then need a place for it and ammunition.",
      e_fr={ "Construisez un atelier d'engins de siŠge.", "Fabriquez les piŠces, puis montez un engin et pr‚voyez ses munitions.", "Validez quand l'engin est prˆt pour un exercice." },
      e_en={ "Build a siege workshop.", "Make the parts, install an engine, and stock its ammunition.", "Click Done once it is ready for practice." },
      a_fr="",
      a_en="",
    },
    { id='mission', chap=14, titre_fr="Une mission dans le monde", titre_en="A world mission",
      but_fr="Pr‚parer et lancer une premiŠre mission sur la carte du monde.", but_en="Prepare and launch a first mission on the world map.",
      p_fr="Seigneur, les ‚claireurs veulent connaŒtre les alentours. Choisissons une destination et lisons les ordres avant leur d‚part.",
      p_en="My lord, the scouts want to know what lies nearby. Let us choose a destination and read their orders before they leave.",
      e_fr={ "Ouvrez la carte du monde et choisissez un site o— le bouton propose Explorer.", "Cr‚ez la mission, puis affectez une escouade ‚quip‚e. Gardez des d‚fenseurs au fort.", "Laissez passer du temps en jeu et v‚rifiez le d‚part dans la liste des missions. Lisez le rapport au retour." },
      e_en={ "Open the world map and select a site whose button offers Explore.", "Create the mission and assign an equipped squad. Keep defenders at home.", "Unpause and check the mission list for departure. Read the report once the squad returns." },
      a_fr="Un raid est une action hostile : lisez le type de mission avant de confirmer.",
      a_en="A raid is hostile: read the mission type before confirming." },
    { id='baronnie', chap=14, titre_fr="Une baronnie", titre_en="A barony",
      but_fr="Accueillir un baron et consulter les exigences de son poste.", but_en="Welcome a baron and consult the office's requirements.",
      p_fr="Seigneur, on parle d'‚lever la cit‚ au rang de baronnie. Pr‚parons les piŠces que demandera la personne nomm‚e.",
      p_en="My lord, there is talk of raising the settlement to a barony. Let us prepare the rooms its new noble will require.",
      e_fr={ "Exporte beaucoup aux caravanes.", "Acceptez la proposition du liaison.", "Pr‚parez les piŠces du baron." },
      e_en={ "Export a lot to caravans.", "Accept the liaison's offer.", "Prepare the baron's rooms." },
      a_fr="Le menu des nobles indique les piŠces et meubles r‚ellement demand‚s.",
      a_en="The nobles screen lists the rooms and furnishings actually required.",
      ok=function() return poste('BARON') end },
    { id='comte', chap=14, titre_fr="Un comt‚", titre_en="A county",
      but_fr="Atteindre le rang de comt‚ et consulter les nouvelles exigences.", but_en="Reach county status and check the new requirements.",
      p_fr="Seigneur, les exigences ont augment‚ avec le rang de la cit‚. V‚rifions quelles piŠces doivent ˆtre am‚lior‚es.",
      p_en="My lord, the settlement's new rank comes with higher requirements. Let us check which rooms need improvement.",
      e_fr={ "Continuez d'exporter et de grandir.", "Pr‚parez des piŠces encore plus belles." },
      e_en={ "Keep exporting and growing.", "Prepare even finer rooms." },
      a_fr="Consultez les besoins affich‚s du noble avant d'agrandir ses appartements.",
      a_en="Check the noble's listed needs before expanding their quarters.",
      ok=function() return poste('COUNT') end },
    { id='duche', chap=14, titre_fr="Un duch‚", titre_en="A duchy",
      but_fr="Accueillir un duc et pr‚parer les piŠces requises.", but_en="Welcome a duke and prepare the required rooms.",
      p_fr="Seigneur, la cit‚ prend de l'importance. R‚servons des piŠces … la hauteur du rang ducal annonc‚.",
      p_en="My lord, the settlement is growing in importance. Let us set aside rooms fit for the expected duchy.",
      e_fr={ "Grandissez jusqu'au rang de ville.", "Pr‚parez salle du tr“ne, grande chambre, grande salle … manger." },
      e_en={ "Grow to City rank.", "Prepare a throne room, grand bedroom, grand dining room." },
      a_fr="Am‚liorez les piŠces demand‚es plut“t que de construire au hasard.",
      a_en="Improve the requested rooms instead of building at random.",
      ok=function() return poste('DUKE') end },
    { id='capitale', chap=14, titre_fr="La capitale", titre_en="The capital",
      but_fr="Accueillir le monarque et v‚rifier les exigences royales.", but_en="Welcome the monarch and check the royal requirements.",
      p_fr="Seigneur, la cour envisage de s'installer ici. Je dois savoir o— loger le monarque et o— recevoir le reste de sa suite.",
      p_en="My lord, the court may settle here. I need to know where the monarch will live and where to receive the retinue.",
      e_fr={ "Gardez le fort heureux.", "Pr‚parez les piŠces royales.", "Accueillez le monarque et sa garde." },
      e_en={ "Keep the fort happy.", "Prepare royal rooms.", "Welcome the monarch and guards." },
      a_fr="V‚rifiez les exigences affich‚es pour le monarque et sa suite.",
      a_en="Check the listed requirements for the monarch and their retinue.",
      ok=function() return poste('MONARCH') end },
    { id='adamantine', chap=14, evt='adamantine', titre_fr="Le m‚tal des profondeurs", titre_en="The deep metal",
      but_fr="ReconnaŒtre l'adamantine et contr“ler les accŠs du chantier.", but_en="Recognize adamantine and control access to the dig.",
      p_fr="Seigneur, les mineurs ont trouv‚ un m‚tal singulier. Arrˆtons le chantier le temps de d‚cider quoi pr‚lever.",
      p_en="My lord, the miners found an unusual metal. Let us halt work while we decide what to extract.",
      e_fr={ "Minez-la avec prudence, sans tout creuser.", "Ne creusez jamais plus bas sans arm‚e.", "Validez quand vous avez compris." },
      e_en={ "Mine it carefully, without digging it all.", "Never dig deeper without an army.", "Click Done once understood." },
      a_fr="",
      a_en="" },
    { id='ev_caravane', chap=8, evt='caravane', titre_fr="Une caravane arrive", titre_en="A caravan arrives",
      but_fr="Effectuer un ‚change avant le d‚part des marchands.", but_en="Complete a trade before the merchants leave.",
      p_fr="Seigneur, la caravane est l…. Je peux faire apporter les marchandises pendant que le courtier rejoint le d‚p“t.",
      p_en="My lord, the caravan is here. I can have goods hauled over while the broker goes to the depot.",
      e_fr={ "Envoyez votre courtier au d‚p“t (menu du d‚p“t).", "Apportez des objets … vendre au d‚p“t.", "changez, puis validez." },
      e_en={ "Send your broker to the depot (depot menu).", "Bring goods to sell to the depot.", "Trade, then click Done." },
      a_fr="",
      a_en="",
      c={ { 'BIN:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 bacs", "2 bins" } } },
    { id='ev_migrants', chap=8, evt='migrants', titre_fr="Des migrants !", titre_en="Migrants!",
      but_fr="Faire le point sur les lits et les comp‚tences des nouveaux venus.", but_en="Check beds and skills for the new arrivals.",
      p_fr="Seigneur, un groupe vient d'arriver. J'aimerais savoir qui sait travailler la pierre et combien de lits il nous manque.",
      p_en="My lord, a group has arrived. I would like to know who can work stone and how many beds we are short.",
      e_fr={ "Pr‚voyez un lit pour chacun.", "Regardez leurs comp‚tences et donnez-leur un travail.", "Validez quand c'est fait." },
      e_en={ "Prepare a bed for each.", "Check their skills and give them jobs.", "Click Done." },
      a_fr="",
      a_en="",
      c={ { 'BED:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 3, "3 lits", "3 beds" } } },
    { id='ev_humeur', chap=8, evt='humeur', titre_fr="Une humeur ‚trange", titre_en="A strange mood",
      but_fr="Satisfaire les demandes de l'artisan pour qu'il termine son objet.", but_en="Meet the craftsdwarf's requests so they can finish their work.",
      p_fr="Seigneur, un artisan a quitt‚ son poste pour r‚clamer un atelier. Allons voir les mat‚riaux qu'il demande.",
      p_en="My lord, a craftsdwarf left their post and claimed a workshop. Let us see which materials they want.",
      e_fr={ "Laissez-le prendre un atelier libre.", "Regardez ce qu'il demande (pierre, bois, os, tissu, gemmes...).", "Validez quand l'objet est fini." },
      e_en={ "Let him take a free workshop.", "Check what he asks for (stone, wood, bone, cloth, gems...).", "Click Done when the item is finished." },
      a_fr="",
      a_en="",
      c={ { 'WOOD:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 5, "5 rondins", "5 logs" } } },
    { id='ev_siege', chap=8, evt='attaque', titre_fr="On nous attaque !", titre_en="We're under attack!",
      but_fr="Mettre les habitants … l'abri et v‚rifier les accŠs.", but_en="Get residents under cover and check the entrances.",
      p_fr="Seigneur, on a donn‚ l'alerte. Je veux d'abord savoir o— sont nos civils et si les accŠs se ferment.",
      p_en="My lord, the alarm has sounded. First I want to know where our civilians are and whether the entrances can be shut.",
      e_fr={ "Pause. Activez l'alerte civile vers l'Abri avec gui/civ-alert.", "Faites rentrer les civils quand le trajet est encore s–r, puis fermez le pont et les autres accŠs menac‚s.", "N'engagez que des soldats ‚quip‚s et entraŒn‚s contre une cible raisonnable ; sinon, restez … l'abri." },
      e_en={ "Pause. Activate the civilian alert towards Shelter using gui/civ-alert.", "Bring civilians inside while the route remains safe, then close the bridge and other threatened access routes.", "Only engage equipped, trained soldiers against a manageable target; otherwise stay under cover." },
      a_fr="",
      a_en="",
      c={ { 'TRAPPARTS:NONE', 'INORGANIC:GRANITE', 2, "2 m‚canismes pour des piŠges", "2 mechanisms for traps" } } },
    { id='ev_bete', chap=8, evt='bete', titre_fr="Un monstre approche", titre_en="A monster approaches",
      but_fr="Identifier le danger et mettre les habitants … l'abri.", but_en="Identify the danger and get the residents under cover.",
      p_fr="Seigneur, les guetteurs ont rep‚r‚ une cr‚ature inhabituelle. Lisons son rapport avant d'envoyer des nains dehors.",
      p_en="My lord, the lookouts spotted an unusual creature. Let us read its report before sending dwarves outside.",
      e_fr={ "Lisez sa description (feu, poison, vol...).", "Fermez les accŠs, gardez tout le monde dedans.", "Combattez seulement si l'arm‚e est prˆte, puis validez." },
      e_en={ "Read its description (fire, poison, flying...).", "Seal access, keep everyone inside.", "Fight only if your army is ready, then click Done." },
      a_fr="",
      a_en="",
      c={ { 'CAGE:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 cages", "2 cages" } } },
    { id='ev_mandat', chap=8, evt='mandat', titre_fr="Un ordre du noble", titre_en="A noble's mandate",
      but_fr="Consulter le mandat et traiter la demande ou la restriction.", but_en="Read the mandate and deal with its order or restriction.",
      p_fr="Seigneur, le bureau des nobles me transmet un nouveau mandat. Regardez avec moi ce qu'il exige et son ‚ch‚ance.",
      p_en="My lord, the nobles' office sent me a new mandate. Check its requirements and deadline with me.",
      e_fr={ "Regardez le mandat (menu Justice ou Nobles).", "Fabriquez l'objet demand‚, ou ne vendez pas l'objet interdit.", "Validez quand c'est fait." },
      e_en={ "Check the mandate (Justice or Nobles menu).", "Make the item, or don't sell the banned one.", "Click Done." },
      a_fr="",
      a_en="",
      c={ { 'BLOCKS:NONE', 'INORGANIC:GRANITE', 5, "5 blocs de pierre", "5 stone blocks" } } },
    { id='ev_chefdoeuvre', chap=8, evt='chefdoeuvre', titre_fr="Un chef-d'oeuvre !", titre_en="A masterpiece!",
      but_fr="Retrouver le chef-d'oeuvre et d‚cider de son usage.", but_en="Find the masterpiece and decide what to do with it.",
      p_fr="Seigneur, on m'annonce un ouvrage exceptionnel. J'aimerais voir qui l'a fait et o— on l'a rang‚.",
      p_en="My lord, I hear an exceptional piece has been made. I would like to see who made it and where it is stored.",
      e_fr={ "Regardez l'objet dans le rapport.", "Gardez-le ou vendez-le cher.", "Validez." },
      e_en={ "Look at the item in the report.", "Keep it or sell it dearly.", "Click Done." },
      a_fr="",
      a_en="" },
}

-- conditions automatiques (sans condition : la quˆte se valide avec le bouton)
local CONDITIONS = {
    nourriture = stock_nourriture_dedans,
    ferme = function() return compte_batiments(function(b) return b:getType() == df.building_type.FarmPlot and not dehors(b.centerx, b.centery, b.z) end) > 0 end,
    dechets = stock_rebuts_dehors,
    lits = function()
        return zones({'dormitory'}) > 0 and compte_batiments(bat('Bed')) >= math.max(7, math.floor(citoyens() * 0.8))
    end,
    refectoire = function() return zones({'dining'}) > 0 and compte_batiments(bat('Table')) > 0 and compte_batiments(bat('Chair')) > 0 end,
    reunion = function() return zones({'meeting'}) > 0 end,
    admin = function() return poste('MANAGER') and poste('BOOKKEEPER') and poste('BROKER') end,
    depot = function() return compte_batiments(bat('TradeDepot')) > 0 end,
    porte = function() return compte_batiments(bat('Door')) > 0 end,
    pont = pont_relie,
    pieges = function() return compte_batiments(piege('CageTrap')) + compte_batiments(piege('StoneFallTrap')) > 0 end,
    chambres = function() return zones({'bedroom'}) >= math.max(5, math.floor(citoyens() / 2)) end,
    taverne = function() return lieu('INN_TAVERN') end,
    temple = function() return lieu('TEMPLE') end,
    hopital = function() return lieu('HOSPITAL') and poste('CHIEF_MEDICAL_DWARF') end,
    adieux = function() return compte_batiments(bat('Coffin')) + compte_batiments(bat('Slab')) >= 3 end,
    puits = function() return compte_batiments(bat('Well')) > 0 end,
    vetements = function() return compte_batiments(atelier('Loom')) > 0 and compte_batiments(atelier('Clothiers')) > 0 end,
    justice = function() return zones({'dungeon'}) > 0 and compte_batiments(bat('Cage')) + compte_batiments(bat('Chain')) >= math.max(1, math.floor(citoyens() / 10)) end,
    pret80 = function() return escouades() >= 2 end,
    forge = function() return compte_batiments(atelier('MetalsmithsForge')) + compte_batiments(atelier('MagmaForge')) > 0 end,
    magma = function() return compte_batiments(four('MagmaSmelter')) + compte_batiments(atelier('MagmaForge')) > 0 end,
    bibliotheque = function() return lieu('LIBRARY') end,
    guilde = function() return lieu('GUILDHALL') end,
}
-- volet 20 : quˆtes des nouveaut‚s (PGM et mods du pack), ajout‚es en fin de chapitre
local N = reqscript('tradfr/modules/interface/quetes-nouveautes')
for _, q in ipairs(N.QUETES) do table.insert(QUETES, q) end
N.acces.faite = function(id) return etat ~= nil and etat.faites[id] == true end
N.acces.evenement = function(nom)
    if not etat then return false end
    if nom == 'caverne' then return etat.faites.caverne ~= nil end
    return etat.evts[nom] == true
end
N.acces.escouades = escouades
N.acces.taverne = function() return lieu('INN_TAVERN') end
N.acces.temple = function() return lieu('TEMPLE') end
for _, q in ipairs(QUETES) do q.ok = CONDITIONS[q.id] or q.ok end

-- … quoi sert chaque cadeau (pour apprendre le jeu)
local CADEAU_INFO = {
    pause      = { "Casque dodu : le champignon de base. Il se mange cru, se cuisine et se distille.", "Plump helmet: the basic mushroom. Eaten raw, cooked or brewed." },
    chasse     = { "Tonneau : stocke nourriture et boisson. L'alambic en a besoin pour la biŠre.", "Barrel: stores food and drink. The still needs them for booze." },
    nourriture = { "Graines de casque dodu : se plantent sous terre, toute l'ann‚e.", "Plump helmet spawn: planted underground, all year round." },
    ferme      = { "Tonneaux : la distillerie remplit un tonneau vide … chaque fourn‚e.", "Barrels: the still fills one empty barrel per batch." },
    alambic    = { "Casques dodus … distiller : 1 plante donne 5 boissons.", "Plump helmets to brew: 1 plant gives 5 drinks." },
    dechets    = { "Lits : fabriqu‚s … l'atelier de charpentier avec 1 rondin chacun.", "Beds: made at the carpenter's from 1 log each." },
    lits       = { "Table et chaise : le minimum d'une salle … manger. En pierre chez le ma‡on.", "Table and chair: the minimum dining hall. Stone ones at the mason's." },
    refectoire = { "Rondins : bois pour lits, tonneaux, charbon. Les arbres repoussent dehors.", "Logs: wood for beds, barrels, charcoal. Trees regrow outside." },
    reunion    = { "Chaise : une chaise + une zone Bureau = un bureau pour vos administrateurs.", "Chair: a chair + an Office zone = an office for your administrators." },
    admin      = { "Blocs : pierre taill‚e au ma‡on, plus l‚gŠre. Id‚ale pour construire murs et d‚p“t.", "Blocks: cut stone from the mason, lighter. Great for walls and the depot." },
    depot      = { "Porte : la d‚fense la plus simple contre les animaux. Pierre ou bois.", "Door: the simplest defense against animals. Stone or wood." },
    porte      = { "M‚canismes : fabriqu‚s chez le m‚canicien. Servent aux leviers et aux piŠges.", "Mechanisms: made by the mechanic. Used for levers and traps." },
    pont       = { "M‚canismes : 1 par piŠge cage, en plus d'une cage.", "Mechanisms: 1 per cage trap, plus a cage." },
    pieges     = { "Blocs : pour murer une entr‚e ou bƒtir un couloir de d‚fense.", "Blocks: to wall an entrance or build a defense corridor." },
    humble     = { "Portes : une par chambre, pour l'intimit‚.", "Doors: one per bedroom, for privacy." },
    chambres   = { "Tonneaux : une taverne boit beaucoup, gardez des r‚serves.", "Barrels: a tavern drinks a lot, keep reserves." },
    taverne    = { "Statue : objet de valeur qui rend une piŠce plus belle. Faite par un tailleur de pierre.", "Statue: valuable item that improves a room. Made by a stone crafter." },
    temple     = { "Attelles et b‚quille : soignent les os cass‚s. Faites chez le charpentier.", "Splints and crutch: treat broken bones. Made at the carpenter's." },
    hopital    = { "Cercueils : chez le ma‡on. Une zone Tombe dessus pour enterrer.", "Coffins: at the mason's. Put a Tomb zone on them to bury." },
    adieux     = { "Seau + corde : les deux piŠces d'un puits. Corde = fibre de queue-de-porc.", "Bucket + rope: the two parts of a well. Rope = pig tail fiber." },
    puits      = { "Graines de queue-de-porc : donne fibre (tissu, corde) et boisson.", "Pig tail seeds: gives fiber (cloth, rope) and drink." },
    vetements  = { "Haches de guerre : arme simple et efficace pour une premiŠre escouade.", "Battle axes: a simple, effective weapon for a first squad." },
    milice     = { "Pr‚sentoir d'armure : une caserne se pose dessus. Chez le ma‡on.", "Armor stand: a barracks goes on it. At the mason's." },
    caserne    = { "Casques : la piŠce d'armure la plus importante. Forge + barres de m‚tal.", "Helms: the most important armor piece. Forge + metal bars." },
    equiper    = { "ChaŒne : attache un prisonnier dans la prison. Forge, 1 barre.", "Chain: holds a prisoner in the dungeon. Forge, 1 bar." },
    justice    = { "Boucliers : bloquent les coups. En bois chez le charpentier, en m‚tal … la forge.", "Shields: block hits. Wood at the carpenter's, metal at the forge." },
    pret80     = { "Pioche : creuser plus vite avec un 2e mineur. Forge, 1 barre de cuivre ou fer.", "Pick: dig faster with a second miner. Forge, 1 copper or iron bar." },
    filon      = { "Rondins … br–ler : le four … bois en fait du charbon de bois.", "Logs to burn: the wood furnace turns them into charcoal." },
    symboles   = { "Blocs de granite : la pierre ^ & sert aussi prŠs du magma.", "Granite blocks: ^ & stone that is safe near magma." },
    charbon    = { "Charbon de bois : le combustible de la fonderie et de la forge.", "Charcoal: fuel for the smelter and the forge." },
    fonderie   = { "Enclume : obligatoire pour construire une forge.", "Anvil: required to build a forge." },
    forge      = { "Lingots de fer : armes, armures et outils solides.", "Iron bars: strong weapons, armor and tools." },
    acier      = { "Lingots d'acier : le meilleur m‚tal courant, gardez-le pour les armes.", "Steel bars: the best common metal, keep it for weapons." },
    caverne    = { "Blocs : murer une brŠche vers la caverne.", "Blocks: wall off a cavern breach." },
    betes      = { "Cages : mettre un piŠge cage devant l'accŠs de la caverne.", "Cages: put a cage trap at the cavern entrance." },
    magma      = { "Coffre et armoire : les nobles en veulent dans leur chambre.", "Chest and cabinet: nobles want them in their bedroom." },
    noble      = { "tagŠre : le coeur d'une bibliothŠque. Chez le charpentier.", "Bookcase: the heart of a library. At the carpenter's." },
    bibliotheque = { "Statue : embellit le hall d'une guilde.", "Statue: decorates a guildhall." },
    guilde     = { "Blocs : pour bƒtir la cour … ciel ouvert.", "Blocks: to build the open-air courtyard." },
    ev_caravane = { "Bacs : rangent beaucoup d'objets. Pratiques pour porter les marchandises au d‚p“t.", "Bins: hold many items. Handy to carry goods to the depot." },
    ev_migrants = { "Lits : un par nouveau venu, sinon ils dorment par terre.", "Beds: one per newcomer, or they sleep on the floor." },
    ev_humeur   = { "Rondins : un des mat‚riaux qu'un nain poss‚d‚ demande souvent.", "Logs: one material a possessed dwarf often asks for." },
    ev_siege    = { "M‚canismes : un par piŠge, dans le couloir d'entr‚e.", "Mechanisms: one per trap, in the entrance hall." },
    ev_bete     = { "Cages : avec un m‚canisme, ‡a fait un piŠge cage.", "Cages: with a mechanism, they make a cage trap." },
    ev_mandat   = { "Blocs : mat‚riau de base pour beaucoup d'objets demand‚s.", "Blocks: basic material for many demanded items." },
    soleil     = { "Statue : un souvenir pour votre cour. Bravo, toutes les quˆtes sont faites !", "Statue: a keepsake for your courtyard. All quests done, well done!" },
}
for _, q in ipairs(QUETES) do local i = CADEAU_INFO[q.id]; if i then q.ci_fr, q.ci_en = i[1], i[2] end end

local CHAPITRES_FR = { [0]='Arriv‚e', 'Survie', 'S‚curit‚', 'Confort', 'D‚fense', 'M‚tallurgie', 'Profondeurs', 'Croissance', 'v‚nements', 'Vivres', 'Artisanat', 'M‚canique', 'Commerce', 'Arm‚e', 'Gloire', 'Organisation', 'Outils PGM' }
local CHAPITRES_EN = { [0]='Arrival', 'Survival', 'Safety', 'Comfort', 'Defense', 'Metal', 'Depths', 'Growth', 'Events', 'Provisions', 'Crafts', 'Machines', 'Trade', 'Army', 'Glory', 'Organization', 'PGM tools' }

for c, n in pairs(N.CHAPITRES) do CHAPITRES_FR[c], CHAPITRES_EN[c] = n.fr, n.en end

-- annonces du jeu qui d‚bloquent un chapitre ou donnent un conseil
local EVENEMENTS = {
    STRUCK_ECONOMIC_MINERAL = { chap=5 },
    FEATURE_DISCOVERY = { chap=6 },
    DIG_CANCEL_WARM = { chap=6, fr="Pierre chaude : du magma est proche. Creusez avec prudence.", en="Warm stone: magma is near. Dig carefully." },
    DIG_CANCEL_DAMP = { fr="Pierre humide : eau ou aquifŠre juste … c“t‚. Laissez un mur.", en="Damp stone: water or aquifer next to it. Leave a wall." },
    CARAVAN_ARRIVAL = { fr="Caravane : envoyez votre courtier au d‚p“t et apportez des objets … vendre. Pas de bois aux elfes !", en="Caravan: send your broker to the depot with goods to sell. No wood to elves!" },
    MIGRANT_ARRIVAL = { fr="Migrants : pr‚voyez des lits et du travail pour eux.", en="Migrants: prepare beds and jobs for them." },
    D_MIGRANTS_ARRIVAL = { fr="Migrants : pr‚voyez des lits et du travail pour eux.", en="Migrants: prepare beds and jobs for them." },
}
local CONSEIL_HUMEUR = { fr="Humeur ‚trange : laissez un atelier libre et gardez des mat‚riaux vari‚s (pierre, bois, os, cuir, tissu, gemmes).",
                        en="Strange mood: keep a workshop free and varied materials in stock (stone, wood, bone, leather, cloth, gems)." }
local DANGERS = { 'AMBUSH', 'SIEGE', 'THIEF', 'MEGABEAST', 'FORGOTTEN', 'INVASION', 'MISCHIEF' }

-------------------------------------------------------------------------------- ‚tat (enregistr‚ avec la partie)
local function charger_etat()
    N.oublier()
    etat = dfhack.persistent.getSiteData(CLE, { faites = {}, chapitres = {}, dernier_rapport = -1, reduit = false, page = 1 })
    etat.faites = etat.faites or {}
    etat.chapitres = etat.chapitres or {}
    etat.evts = etat.evts or {}
    etat.dernier_rapport = etat.dernier_rapport or -1
end

-- ‚v‚nements du chapitre 8 : mot-cl‚ dans le nom de l'annonce -> ‚v‚nement
local EVTS = {
    { 'CARAVAN_ARRIVAL', 'caravane' }, { 'MIGRANT', 'migrants' }, { 'MOOD', 'humeur' },
    { 'SIEGE', 'attaque' }, { 'AMBUSH', 'attaque' }, { 'INVASION', 'attaque' },
    { 'MEGABEAST', 'bete' }, { 'FORGOTTEN', 'bete' },
    { 'MASTERPIECE', 'chefdoeuvre' }, { 'STRUCK_DEEP_METAL', 'adamantine' },
}
local function noter_evt(nom)
    for _, e in ipairs(EVTS) do
        if nom:find(e[1], 1, true) and not etat.evts[e[2]] then
            etat.evts[e[2]] = true; etat.chapitres['8'] = true
            journal('‚v‚nement : ' .. e[2] .. ' (' .. nom .. ')')
        end
    end
end
local function sauver()
    if etat then
        dfhack.persistent.saveSiteData(CLE, etat)
        revision_interface = revision_interface + 1
    end
end

-------------------------------------------------------------------------------- tutoriel du jeu et astuces (03/12/2026)
-- contextes d'aide du jeu : 3..10 = etapes du tutoriel, 11 = fin du tutoriel, 12..21 = astuces POPUP_* (Zones, Stocks...)
local TUTO_DEBUT, TUTO_FIN, POPUP_MIN, POPUP_MAX = 3, 11, 12, 21
local DELAI_TUTO = 67200          -- 2 mois de jeu : au-dela, on n'attend plus le tutoriel
local function tick_absolu() return (df.global.cur_year or 0) * 403200 + (df.global.cur_year_tick or 0) end
local function vu(ctx)
    local ok, r = pcall(function()
        for _, c in ipairs(df.global.plotinfo.tutorial_seen) do if c == ctx then return true end end
        return false
    end)
    return ok and r
end
function tutoriel_en_cours()
    local ok, ctx = pcall(function() return df.global.game.main_interface.help.context end)
    ctx = ok and ctx or -1
    local actif = ctx == 1 or (ctx >= TUTO_DEBUT and ctx < TUTO_FIN)   -- 1 = choix du tutoriel a l'arrivee or (vu(TUTO_DEBUT) and not vu(TUTO_FIN))
    if not actif then return false end
    if etat then
        etat.t_tuto = etat.t_tuto or tick_absolu()
        if tick_absolu() - etat.t_tuto > DELAI_TUTO then return false end
    end
    return true
end
function astuces_jeu_actives()
    local ok, r = pcall(function()
        local cache = {}
        for _, c in ipairs(df.global.plotinfo.tutorial_hide) do cache[c] = true end
        for c = POPUP_MIN, POPUP_MAX do if not cache[c] then return true end end
        return false
    end)
    return not ok or r
end
function couper_astuces_jeu(couper)
    local v = df.global.plotinfo.tutorial_hide
    for c = POPUP_MIN, POPUP_MAX do
        local i = nil
        for k, x in ipairs(v) do if x == c then i = k end end
        if couper and not i then v:insert('#', c) elseif not couper and i then v:erase(i) end
    end
    journal('astuces du jeu ' .. (couper and 'coupees' or 'gardees'))
end

local function annonce(texte, couleur)
    sur(function() dfhack.gui.showAnnouncement(texte, couleur or COLOR_LIGHTCYAN, true) end)
end

-- chapitres 4, 5 et 6 : d‚bloqu‚s par la population ou par les annonces
local function lire_annonces()
    local silencieux = etat.dernier_rapport < 0      -- 1er passage : anciennes annonces, pas de messages
    sur(function()
        local reports = df.global.world.status.reports
        -- Reprend l'historique du commerce sans rejouer les anciennes alertes.
        if not etat.historique_commerce then
            for _, rapport in ipairs(reports) do
                local nom = nom_type(df.announcement_type, rapport.type)
                if nom:find('CARAVAN_ARRIVAL', 1, true) then
                    noter_evt(nom)
                    break
                end
            end
            etat.historique_commerce = true
        end
        local premier = #reports
        while premier > 0 and reports[premier - 1].id > etat.dernier_rapport do
            premier = premier - 1
        end
        for i = premier, #reports - 1 do
            local r = reports[i]
            if r.id > etat.dernier_rapport then
                etat.dernier_rapport = r.id
                local nom = nom_type(df.announcement_type, r.type)
                local ev = EVENEMENTS[nom == 'FIRST_CARAVAN_ARRIVAL' and 'CARAVAN_ARRIVAL' or nom]
                if ev then
                    if ev.chap and not etat.chapitres[tostring(ev.chap)] then
                        etat.chapitres[tostring(ev.chap)] = true      -- d‚clencheur not‚ ; le chapitre s'ouvre quand ses pr‚requis sont faits
                    end
                    if ev.fr and not silencieux then annonce(anglais() and ev.en or ev.fr, COLOR_YELLOW) end
                end
                if nom:find('MOOD', 1, true) and not silencieux then annonce(anglais() and CONSEIL_HUMEUR.en or CONSEIL_HUMEUR.fr, COLOR_YELLOW) end
                if not silencieux then noter_evt(nom) end         -- 1er passage : les vieux ‚v‚nements ne comptent pas
                for _, d in ipairs(DANGERS) do
                    if nom:find(d, 1, true) and not etat.evts.danger then
                        etat.evts.danger = true                         -- un danger ouvre la D‚fense tout de suite
                        if not silencieux then annonce(anglais() and 'Danger! See the Safety quests.' or 'Danger ! Regardez les quˆtes de S‚curit‚.', COLOR_LIGHTRED) end
                    end
                end
            end
        end
    end)
    if etat.dernier_rapport < 0 then etat.dernier_rapport = 0 end
end

-------------------------------------------------------------------------------- rang et r‚compenses
local RANGS = {
    { 0,    'Colon',            'Settler' },
    { 50,   'Pionnier',         'Pioneer' },
    { 150,  'Bƒtisseur',        'Builder' },
    { 300,  'MaŒtre artisan',   'Master crafter' },
    { 500,  'Gardien',          'Warden' },
    { 750,  'Seigneur du fort', 'Fort lord' },
    { 1000, 'L‚gende',          'Legend' },
}
local DEBUT = { [0] = true, [1] = true, [15] = true, [2] = true }
local function points_quete(q) return DEBUT[q.chap] and 10 or 20 end
local function points()
    local p = 0
    for _, q in ipairs(QUETES) do if etat.faites[q.id] == true then p = p + points_quete(q) end end
    return p
end
local function rang()
    local r, p = RANGS[1], points()
    for _, x in ipairs(RANGS) do if p >= x[1] then r = x end end
    return anglais() and r[3] or r[2]
end

-- quˆtes par chapitre, dans l'ordre
local PAR_CHAP = {}
local PAR_ID = {}
for _, q in ipairs(QUETES) do PAR_ID[q.id] = q; PAR_CHAP[q.chap] = PAR_CHAP[q.chap] or {}; table.insert(PAR_CHAP[q.chap], q) end

local function chapitre_fini(c)
    for _, q in ipairs(PAR_CHAP[c] or {}) do
        if not q.bonus and not etat.faites[q.id] and (not q.visible or q.visible()) then return false end
    end
    return true
end
-- chapitres 0-3 : l'un aprŠs l'autre ; 4 et plus : d‚bloqu‚s par un ‚v‚nement
-- Progression (demande d'Atomiklang) : au d‚but une seule quˆte ; chaque chapitre s'ouvre quand
-- le chapitre ® parent ¯ est fini ET que son d‚clencheur (population, d‚couverte, ‚v‚nement) est arriv‚.
-- v25 : 15 Organisation aprŠs Survie ; Arm‚e (13) aprŠs M‚tallurgie ; S‚curit‚ (2) s'ouvre aussi sur danger.
local PREREQ = { [1] = 0, [15] = 1, [2] = 1, [3] = 2, [9] = 1, [4] = 0, [5] = 1, [6] = 2, [7] = 3,
                 [10] = 3, [11] = 3, [12] = 1, [13] = 5, [14] = 7, [16] = 1,
                 [N.ROYAUME] = 1, [N.LEGENDES] = 5 }
local DECLENCHEUR = {
    [5]  = function() return etat.chapitres['5'] == true end,             -- minerai trouv‚
    [6]  = function() return etat.chapitres['6'] == true end,             -- caverne ou pierre chaude
    [7]  = function() return citoyens() >= 40 end,
    [11] = function() return citoyens() >= 15 end,
    [12] = function() return etat.evts.caravane == true end,
    [N.ROYAUME] = function() return etat.evts.caravane == true end,
    [14] = function() return citoyens() >= 60 or poste('BARON') end,
}
local function chapitre_debloque(c)
    if c == 0 then return true end
    etat.ouverts = etat.ouverts or {}
    local cle = tostring(c)
    if etat.ouverts[cle] then return true end                     -- une fois ouvert, il reste ouvert
    local p = PREREQ[c]
    if c == 8 then p = 0 end
    local danger = (c == 2 and etat.evts.danger == true)          -- attaque : la D‚fense s'ouvre tout de suite
    if p and not danger and not chapitre_fini(p) then return false end
    local d = DECLENCHEUR[c]
    if d and not d() then return false end
    if c == 8 then return false end                               -- v‚nements : seulement par ses quˆtes
    etat.ouverts[cle] = true
    return true
end
local EVT_URGENTS = { attaque = true, bete = true }
-- une quˆte apparaŒt quand la pr‚c‚dente du mˆme chapitre est finie
local function quete_debloquee(q)
    if etat.faites[q.id] then return true end
    if q.evt then return etat.evts[q.evt] == true and (EVT_URGENTS[q.evt] or chapitre_fini(0)) end
    if not chapitre_debloque(q.chap) then return false end
    if q.visible and not q.visible() then return false end
    local liste = PAR_CHAP[q.chap]
    for k, x in ipairs(liste) do
        if x == q then
            for previous=k-1,1,-1 do
                local candidate=liste[previous]
                if not candidate.visible or candidate.visible() then return not not etat.faites[candidate.id] end
            end
            return true
        end
    end
    return false
end
local function quetes_du_chapitre(c)
    local a_faire, faites = {}, {}
    local ouvert = chapitre_debloque(c)
    for _, q in ipairs(PAR_CHAP[c] or {}) do
        -- chapitre pas encore ouvert : on ne montre rien (sauf les quˆtes d'‚v‚nement), mˆme les quˆtes d‚j… faites
        if (ouvert or q.evt) and quete_debloquee(q) then table.insert(etat.faites[q.id] and faites or a_faire, q) end
    end
    for _, q in ipairs(faites) do table.insert(a_faire, q) end
    return a_faire
end

-- qui re‡oit les cadeaux : expedition leader, sinon maire, sinon un citoyen
local function receveur()
    return sur(function()
        local cit = dfhack.units.getCitizens(true)
        for _, code in ipairs({ 'EXPEDITION_LEADER', 'MAYOR' }) do
            for _, u in ipairs(cit) do
                for _, p in ipairs(dfhack.units.getNoblePositions(u) or {}) do
                    if p.position and p.position.code == code then return u end
                end
            end
        end
        return cit[1]
    end)
end

-- cadeau ® cher ¯ : m‚tal (sauf granite), statue, enclume -> donn‚ seulement si le fort n'en a pas
local function est_cher(c)
    return (c[2]:find('INORGANIC:', 1, true) == 1 and c[2] ~= 'INORGANIC:GRANITE')
        or c[1] == 'STATUE:NONE' or c[1] == 'ANVIL:NONE'
end
local function fort_possede(it_type, it_sub, mat, meme_matiere)
    return (sur(function()
        for _, it in ipairs(df.global.world.items.other.IN_PLAY) do
            if it:getType() == it_type and (it_sub < 0 or it:getSubtype() == it_sub)
               and not it.flags.foreign and not it.flags.trader
               and (not meme_matiere or (it:getMaterial() == mat.type and it:getMaterialIndex() == mat.index)) then
                return true
            end
        end
        return false
    end)) or false
end

-- cr‚e les objets de la r‚compense aux pieds du receveur (mode aid‚ seulement)
local function donner_cadeaux(q)
    local u = receveur()
    if not u or not q.c then return nil end
    local donnes, deja = {}, {}
    for _, c in ipairs(q.c) do
        local ok, err = pcall(function()
            local it_type = dfhack.items.findType(c[1])
            local it_sub = dfhack.items.findSubtype(c[1])
            local mat = dfhack.matinfo.find(c[2]) or dfhack.matinfo.find((c[2]:gsub('^PLANT_MAT:', 'PLANT:')))
            if it_type < 0 then error('objet inconnu : ' .. c[1]) end
            if not mat then error('mat‚riau inconnu : ' .. c[2]) end
            if est_cher(c) and fort_possede(it_type, it_sub, mat, c[1] == 'BAR:NONE') then error('DEJA') end
            local en_tas = (c[1] == 'SEEDS:NONE' or c[1] == 'PLANT:NONE' or c[1]:find('^AMMO:') ~= nil)
            local fois = en_tas and 1 or c[3]
            for _ = 1, fois do
                local items = dfhack.items.createItem(u, it_type, it_sub, mat.type, mat.index)
                if not items or not items[1] then error('aucun objet cr‚‚ : ' .. c[1]) end
                if en_tas then items[1]:setStackSize(c[3]) end
            end
        end)
        if ok then table.insert(donnes, anglais() and c[5] or c[4])
        elseif tostring(err):find('DEJA', 1, true) then table.insert(deja, anglais() and c[5] or c[4])
        else journal('cadeau rat‚ (' .. q.id .. ') : ' .. tostring(err)) end
    end
    local qui = sur(dfhack.units.getReadableName, u) or (anglais() and 'the expedition leader' or "le chef d'exp‚dition")
    return (#donnes > 0 and table.concat(donnes, ', ') or nil), qui, (#deja > 0 and table.concat(deja, ', ') or nil)
end

-- une quˆte est finie : points, cadeau, astuce de la suivante
local function terminer(q, silencieux)
    etat.faites[q.id] = true
    if silencieux then return end
    local en = anglais()
    annonce((en and 'Quest done: ' or 'Quˆte accomplie : ') .. T(q, 'titre') .. '  (+' .. points_quete(q) .. ' pts)', COLOR_LIGHTGREEN)
    local cadeau, qui, deja
    if etat.mode == 'aide' then cadeau, qui, deja = donner_cadeaux(q) end
    if cadeau then annonce((en and 'Reward near ' or 'R‚compense prŠs de ') .. qui .. ' : ' .. cadeau, COLOR_LIGHTGREEN) end
    if deja then annonce((en and 'You already have: ' or 'Vous avez d‚j… : ') .. deja .. (en and ' (no gift)' or ' (pas de cadeau)'), COLOR_YELLOW) end
    journal('quˆte finie : ' .. q.id .. ' cadeau=' .. tostring(cadeau) .. ' deja=' .. tostring(deja))
end

local function verifier_sans_cache()
    if not etat then return end
    local rapport, historique = etat.dernier_rapport, etat.historique_commerce
    lire_annonces()
    local modifie = rapport ~= etat.dernier_rapport or historique ~= etat.historique_commerce
    if etat.mode and not etat.chapitres['5'] and minerai_visible() then
        etat.chapitres['5'] = true
        modifie = true
        if etat.demarre then annonce(anglais() and 'Metal ore spotted!' or 'Minerai de m‚tal rep‚r‚ !', COLOR_YELLOW) end
    end
    if not etat.evts.mandat then
        local n = sur(function() return #df.global.world.mandates.all end) or sur(function() return #df.global.world.mandates end) or 0
        if n > 0 then modifie = true; etat.evts.mandat = true; etat.chapitres['8'] = true; journal('‚v‚nement : mandat') end
    end
    local silencieux = not etat.demarre                -- 1er passage : pas de rafale ni de cadeaux
    if not etat.mode then
        if modifie then sauver() end
        return
    end         -- on attend le choix du mode
    etat.vues = etat.vues or {}
    for _, q in ipairs(QUETES) do
        if not etat.faites[q.id] and quete_debloquee(q) then
            if not etat.vues[q.id] then
                etat.vues[q.id] = true
                modifie = true
                if not silencieux then annonce((anglais() and 'New quest: ' or 'Nouvelle quˆte : ') .. T(q, 'titre'), COLOR_YELLOW) end
            end
            if q.ok and q.ok() then
                terminer(q, silencieux)
                modifie = true
            end
        end
    end
    etat.demarre = true
    if modifie or silencieux then sauver() end
end

-- Clear even after an exception. Rewards/inventory are deliberately not cached.
local function verifier()
    local previous = lecture_cache
    lecture_cache = {batiments={}}
    local ok, err = xpcall(verifier_sans_cache, debug.traceback)
    lecture_cache = previous
    if not ok then error(err, 0) end
end

-------------------------------------------------------------------------------- panneau
-- appel‚es par la commande ® tradfr-quetes mode ... / reset ¯ (mˆme environnement que le panneau)
function changer_mode(m)
    if not dfhack.isMapLoaded() then return false end
    if not etat then charger_etat() end
    etat.mode = m; sauver(); return true
end
function changer_langue(langue)
    if not dfhack.isMapLoaded() then return false end
    if not etat then charger_etat() end
    etat.langue = langue ~= 'auto' and langue or nil
    sauver()
    return true
end

function ouvrir_panneau()
    if etat then etat.reduit = false; sauver() end
end
function remettre_a_zero()
    dfhack.persistent.deleteSiteData(CLE); etat = nil
end

local LARG = 62
local HAUT = 28
local ORDRE_CHAP = { 0, 1, 15, 16, 2, 5, 3, 13, 6, 9, 10, 11, 12, N.ROYAUME, N.LEGENDES, 7, 14, 8 }   -- v25 : ordre d'une vraie partie (4 D‚fense est vide)
local function prochaine_quete(chapitre)
    local function chercher(c)
        for _, q in ipairs(PAR_CHAP[c] or {}) do
            if not etat.faites[q.id] and quete_debloquee(q) then return q end
        end
    end
    local q = chercher(chapitre)
    if q then return q end
    for _, c in ipairs(ORDRE_CHAP) do
        q = chercher(c)
        if q then return q end
    end
end

-- v25 : ‚tapes v‚rifiables par le jeu -> coch‚es automatiquement (les autres gardent ® Valider ¯)
local function brouette_autorisee()
    return (sur(function()
        for _, sp in ipairs(df.global.world.buildings.other.STOCKPILE) do
            if (sp.max_wheelbarrows or 0) > 0 then return true end
        end
        return false
    end)) or false
end
local ETAPES = {
    nourriture = { [3] = stock_nourriture_dedans },
    ferme      = { [2] = function() return compte_batiments(bat('FarmPlot')) > 0 end },
    alambic    = { [1] = function() return compte_batiments(atelier('Still')) > 0 end },
    dechets    = { [2] = stock_rebuts_dehors },
    lits       = { [2] = function() return compte_batiments(bat('Bed')) > 0 end,
                   [3] = function() return compte_batiments(bat('Bed')) >= 7 end },
    refectoire = { [1] = function() return compte_batiments(bat('Table')) > 0 and compte_batiments(bat('Chair')) > 0 end,
                   [2] = function() return zones({ 'dining' }) > 0 end },
    reunion    = { [2] = function() return zones({ 'meeting' }) > 0 end },
    depot      = { [1] = function() return compte_batiments(bat('TradeDepot')) > 0 end },
    stocks     = { [3] = brouette_autorisee },
    porte      = { [1] = function() return compte_batiments(bat('Door')) > 0 end },
    pont       = { [1] = function() return compte_batiments(bat('Bridge')) > 0 end,
                   [2] = function() return compte_batiments(piege('Lever')) > 0 end,
                   [3] = pont_relie },
    charbon    = { [1] = function() return compte_batiments(four('WoodFurnace')) > 0 end },
    fonderie   = { [1] = function() return compte_batiments(four('Smelter')) > 0 end },
    forge      = { [2] = function() return compte_batiments(atelier('MetalsmithsForge')) > 0 end },
    cuisine    = { [1] = function() return compte_batiments(atelier('Kitchen')) > 0 end },
    terrier    = { [1] = function() return terriers() > 0 end },
    milice     = { [2] = function() return escouades() > 0 end },
    caserne    = { [1] = function() return zones({ 'barracks' }) > 0 end },
    chambres   = { [3] = function() return zones({ 'bedroom' }) > 0 end },
}
for _, q in ipairs(N.QUETES) do ETAPES[q.id] = q.etapes end
local function etape_faite(q, k)
    local f = ETAPES[q.id] and ETAPES[q.id][k]
    return f and sur(f) == true or false
end
local function signature_etapes(q)
    local t = {}
    for k in pairs(ETAPES[q.id] or {}) do t[#t + 1] = k .. (etape_faite(q, k) and '1' or '0') end
    table.sort(t); return table.concat(t)
end
local function progression_chap(c)
    local total, faites = 0, 0
    for _, q in ipairs(QUETES) do
        if q.chap == c and (not q.bonus or etat and etat.faites[q.id] or q.visible()) then total = total + 1; if etat and etat.faites[q.id] then faites = faites + 1 end end
    end
    return faites, total
end
local function nom_chap(c, court)
    local n = court and N.CHAPITRES[c]
    n = n and (anglais() and n.court_en or not anglais() and n.court_fr)
    if n then return n end
    return (anglais() and CHAPITRES_EN or CHAPITRES_FR)[c] or ('?' .. c)
end

local V = reqscript('tradfr/socle/vitrine')
local vues = reqscript('tradfr/modules/interface/quetes-vues')

QuetesWidget = defclass(QuetesWidget, overlay.OverlayWidget)
QuetesWidget.ATTRS{
    desc = 'tradfr : quˆtes et conseils pour guider la forteresse (FR/EN).',
    default_pos = { x = 1, y = 6 },
    default_enabled = true,
    viewscreens = 'dwarfmode/Default',
    frame = { w = LARG, h = HAUT },
    overlay_onupdate_max_freq_seconds = 5,
}

function QuetesWidget:init()
    self.liste = {}
    self.defilements = {}      -- jusqu'o— chaque liste est descendue
    journal('panneau cr‚‚')
end

FenetreAstuces = defclass(FenetreAstuces, V.Fenetre)
FenetreAstuces.ATTRS{ titre = { fr = 'ASTUCES DU JEU', en = 'GAME TIPS' }, frame = { w = 64, h = 16 }, en = false, fin = DEFAULT_NIL }
function FenetreAstuces:repondre(couper) self.fin(couper); self:fermer() end
function FenetreAstuces:dessiner(p) vues.astuces(self, p) end
EcranQuestion = defclass(EcranQuestion, gui.ZScreen)
EcranQuestion.ATTRS{ focus_path = 'tradfr-quetes/astuces', en = false, fin = DEFAULT_NIL }
function EcranQuestion:init()
    self:addviews{ FenetreAstuces{ en = self.en, fin = function(couper) self.repondu = true; self.fin(couper) end } }
end
function EcranQuestion:onDismiss() if not self.repondu then self.fin(false) end end   -- Echap ou clic droit = garder

function QuetesWidget:demander_astuces()
    if self.question then return end
    self.question = true
    ECRAN_ASTUCES = EcranQuestion{ en = anglais(), fin = function(couper)
        self.question = false
        if not etat then return end
        if couper then pcall(couper_astuces_jeu, true) end
        etat.astuces = couper and 'coupees' or 'gardees'; sauver()
        self:rafraichir()
    end }:show()
end

function QuetesWidget:choisir(m, rester)   -- rester : chang‚ depuis le sommaire, on y reste
    if not etat then return end
    etat.mode = m; sauver(); journal('mode choisi : ' .. m)
    annonce(m == 'aide' and (anglais() and 'Quests: assisted mode.' or 'Quˆtes : mode ais‚.')
                         or (anglais() and 'Quests: glory mode.' or 'Quˆtes : mode gloire.'), COLOR_YELLOW)
    if rester then self:rafraichir() else self:reprendre() end
end

function QuetesWidget:reprendre()
    local q = prochaine_quete(self.chap)
    if not q then self:rafraichir(); return end
    self.chap, self.page, self.quete_id, self.confirmer = q.chap, 1, q.id, nil
    self:rafraichir()
end

function QuetesWidget:reduire(oui)
    if not etat then return end
    etat.reduit = oui; sauver(); self:rafraichir()
end

function QuetesWidget:basculer_lexique() self.lexique = not self.lexique; self:rafraichir() end

function QuetesWidget:ouvrir_chap(c)
    self.lexique = false
    self.chap, self.page, self.quete_id, self.confirmer = c, 1, nil, nil
    self:rafraichir()
end

function QuetesWidget:tourner(d)
    local n = #self.liste
    if self.chap == nil or n == 0 then return end
    self.page = ((self.page or 1) - 1 + d) % n + 1
    self.quete_id = self.liste[self.page].id
    self.confirmer = nil
    self:rafraichir()
end

function QuetesWidget:valider()
    local q = self.chap ~= nil and self.liste[self.page or 1]
    if not q or q.ok or etat.faites[q.id] then return end
    terminer(q, false); sauver()
    verifier()                                   -- d‚bloque tout de suite la quˆte suivante
    self:avancer()                               -- v32 : on passe directement … la suivante (plus de [Continuer])
end

-- v32 : aprŠs une quˆte finie, ouvre la suivante du chapitre ; chapitre fini -> sommaire
function QuetesWidget:avancer()
    local q = prochaine_quete(self.chap)
    if q and q.chap ~= self.chap then q = nil end   -- chapitre fini -> sommaire (on y voit les nouvelles quˆtes)
    if q then
        self.chap, self.page, self.quete_id = q.chap, 1, q.id
    else
        self.chap, self.quete_id = nil, nil
    end
    self.confirmer = nil
    self:rafraichir()
end

-- [Passer] : pour une quˆte qui ne se valide pas (bug). 1er clic = demande, 2e clic = pass‚e (sans cadeau).
function QuetesWidget:passer()
    local q = self.chap ~= nil and self.liste[self.page or 1]
    if not q or etat.faites[q.id] then return end
    if self.confirmer ~= q.id then self.confirmer = q.id; self:rafraichir(); return end
    self.confirmer = nil
    etat.faites[q.id] = 'passee'; sauver()
    journal('quˆte pass‚e : ' .. q.id)
    annonce((anglais() and 'Quest skipped: ' or 'Quˆte pass‚e : ') .. T(q, 'titre'), COLOR_GREY)
    verifier()
    self:rafraichir()
end

function QuetesWidget:fermer()          -- [x] ferme ; pour rouvrir : lanceur DFHack > tradfr-quetes
    journal('panneau ferm‚')
    annonce(anglais() and 'Quest panel closed. To reopen: [PGM] button > Quests'
                       or 'Panneau de quˆtes ferm‚. Pour le rouvrir : bouton [PGM] > Quˆtes', COLOR_YELLOW)
    dfhack.timeout(1, 'frames', function() RG.module_choisir('quetes', false) end)
end

local QUALITES = { 15, 10, 9, 11, 13, 14, 12 }   -- ordinaire … artefact : couleurs du jeu
local function lexique()
    local en = anglais()
    local txt = {}
    local function titre(t) txt[#txt + 1] = { titre = t } end
    local function ligne(a, b) txt[#txt + 1] = { a, b } end
    titre(en and 'Material tags' or 'tiquettes des matiŠres')
    ligne(en and '[\26iron]' or '[\26fer]', en and 'ore: metal it gives at the smelter' or 'minerai : m‚tal obtenu … la fonderie')
    ligne(en and '[magma-safe]' or '[magma]', en and 'safe near magma' or 'r‚siste au magma')
    ligne(en and '[flux]' or "[pour l'acier]", en and 'flux stone: needed to make steel' or "pierre … garder : sert … faire l'acier")
    ligne(en and '[fuel]' or '[combustible]', en and 'fuel (coal, coke)' or 'combustible (charbon, coke)')
    ligne(en and '[brewable]' or '[brassable]', en and 'can be brewed' or 'peut ˆtre brass‚')
    ligne(en and '[cookable]' or '[… cuire]', en and 'can be cooked' or 'peut ˆtre cuisin‚')
    ligne(en and '[edible]' or '[comestible]', en and 'edible raw' or 'se mange cru')
    ligne(en and '[millable]' or '[… moudre]', en and 'can be milled' or 'peut ˆtre moulu')
    titre(en and 'Item quality' or "Qualit"..string.char(130).." d'un objet")
    for i, n in ipairs(en and { 'ordinary', 'well-crafted', 'finely-crafted', 'superior', 'exceptional', 'masterwork', 'artifact' }
        or { 'ordinaire', 'bien fait', 'finement ouvrag‚', 'sup‚rieur', 'exceptionnel', "chef-d'oeuvre", 'artefact' }) do txt[#txt + 1] = { n, jeu = QUALITES[i] } end
    if not en then          -- l'unification des noms n'existe qu'en fran‡ais
            titre('Un objet, un seul nom')
        ligne('chaise', 'aussi ® throne ¯ (tr“ne) en anglais')
        ligne('cercueil', 'aussi ® sarcophagus ¯ (sarcophage)')
        ligne('poulailler', 'tous les nichoirs')
    end
    titre(en and 'Ores and metals (smelter)' or 'Minerais et m‚taux (fonderie)')
    ligne(en and 'iron' or 'fer', en and 'hematite, magnetite, limonite' or 'h‚matite, magn‚tite, limonite')
    ligne(en and 'copper' or 'cuivre', en and 'malachite, native copper, tetrahedrite' or 'malachite, cuivre natif, t‚tra‚drite')
    ligne(en and 'tin' or '‚tain', en and 'cassiterite' or 'cassit‚rite')
    ligne(en and 'silver' or 'argent', en and 'native silver, horn silver (+ galena, tetrahedrite)' or 'argent natif, chlorargyrite (+ galŠne, t‚tra‚drite)')
    ligne(en and 'lead' or 'plomb', en and 'galena' or 'galŠne')
    ligne(en and 'zinc' or 'zinc', en and 'sphalerite' or 'sphal‚rite')
    ligne(en and 'nickel' or 'nickel', en and 'garnierite' or 'garni‚rite')
    ligne(en and 'gold' or 'or', en and 'native gold' or 'or natif')
    ligne(en and 'platinum' or 'platine', en and 'native platinum' or 'platine natif')
    ligne(en and 'bismuth' or 'bismuth', en and 'bismuthinite' or 'bismuthinite')
    ligne(en and 'aluminum' or 'aluminium', en and 'native aluminum' or 'aluminium natif')
    ligne(en and 'fuel' or 'combustible', en and 'charcoal (wood furnace), coke (bituminous coal, lignite)' or 'charbon de bois (four … bois), coke (charbon bitumineux, lignite)')
    ligne(en and 'bronze' or 'bronze', en and 'copper + tin' or 'cuivre + ‚tain')
    ligne(en and 'brass' or 'laiton', en and 'copper + zinc' or 'cuivre + zinc')
    ligne(en and 'steel' or 'acier', en and 'iron + flux stone (limestone...) + 2 fuel' or 'fer + pierre fondant (calcaire...) + 2 combustibles')
    titre(en and 'Useful commands' or 'Commandes utiles')
    ligne('F12', en and 'French / English' or 'fran‡ais / anglais')
    ligne('Ctrl+F6', en and 'quests' or 'quˆtes')
    ligne(en and 'Middle click' or 'Clic molette', en and 'move the world map' or 'd‚placer la carte du monde')
    return txt
end

-- La quˆte telle que la vue l'attend.
local function donnees_quete(q)
    local en, faite = anglais(), etat.faites[q.id]
    local intro = T(q, 'p')
    local lettre = intro:match('^Seigneur, (.+)') or intro:match('^My lord, (.+)')
    local d = { lettre = lettre ~= nil, intro = lettre and lettre:sub(1, 1):upper() .. lettre:sub(2) or intro, etapes = {} }
    for k, e in ipairs((en and q.e_en or q.e_fr) or {}) do d.etapes[k] = { texte = e, faite = faite == true or etape_faite(q, k) } end
    local conseil = en and q.a_en or q.a_fr
    if conseil and conseil:match('%S') then d.astuce = conseil end
    if not faite then
        local gain = '+' .. points_quete(q) .. ' points'
        if etat.mode == 'aide' and q.c then
            local noms = {}
            for _, c in ipairs(q.c) do table.insert(noms, en and c[5] or c[4]) end
            gain = table.concat(noms, ', ') .. ', ' .. gain
        end
        d.recompense = (en and 'Reward: ' or 'R‚compense : ') .. gain
    end
    return d
end

local function resume_chapitre(c)
    local faites, total = 0, 0
    for _, q in ipairs(PAR_CHAP[c]) do
        local f = etat.faites[q.id]
        if f then faites = faites + 1 end
        if f or (q.evt and etat.evts[q.evt]) or (not q.evt and (not q.visible or q.visible())) then total = total + 1 end
    end
    return { id = c, nom = nom_chap(c, true), faites = faites, total = total }
end

-- Pr‚pare la page … montrer (self.vue) et la taille du panneau ; le dessin est dans quetes-vues.lua.
function QuetesWidget:construire_page()
    if not etat then return end
    -- 03/12/2026 : nouvelle partie -> on attend la fin du tutoriel, puis on propose de couper les astuces du jeu
    self.attente = false
    if not etat.mode then
        if tutoriel_en_cours() then self.attente = true; return end
        if etat.astuces == nil then self.attente = true; self:demander_astuces(); return end
    end
    local v = { en = anglais() }
    if etat.reduit then
        v.page, v.reste = 'reduit', 0
        for _, q in ipairs(QUETES) do if not etat.faites[q.id] and quete_debloquee(q) then v.reste = v.reste + 1 end end
    elseif not etat.mode then v.page = 'mode'
    elseif self.lexique then v.page, v.lexique = 'lexique', lexique()
    else
        if self.chap ~= nil then
            self.liste = quetes_du_chapitre(self.chap)
            if #self.liste == 0 then self.chap = nil end
        end
        if self.chap == nil then
            v.page, v.rang, v.points, v.mode, v.chapitres = 'sommaire', rang(), points(), etat.mode, {}
            local q = prochaine_quete()
            v.suite = q and T(q, 'titre')
            for _, c in ipairs(ORDRE_CHAP) do if #quetes_du_chapitre(c) > 0 then table.insert(v.chapitres, resume_chapitre(c)) end end
        else
            self.page = math.max(1, math.min(self.page or 1, #self.liste))
            for i, x in ipairs(self.liste) do if x.id == self.quete_id then self.page = i; break end end
            local q = self.liste[self.page]
            if self.quete_id ~= q.id or self.montree ~= q.id then self.defilements.corps = 0 end
            self.quete_id, self.montree = q.id, q.id
            v.page, v.nom, v.titre, v.etat = 'quete', nom_chap(self.chap), T(q, 'titre'), etat.faites[q.id]
            v.faites, v.total = progression_chap(self.chap)
            v.plusieurs, v.sur = #self.liste > 1, self.confirmer == q.id
            v.suivante = v.etat and prochaine_quete(self.chap) ~= nil
            v.a_valider = not v.etat and not q.ok
            v.lignes = vues.lignes_quete(v, donnees_quete(q))
        end
    end
    for _, action in ipairs({ 'choisir', 'reprendre', 'reduire', 'basculer_lexique', 'ouvrir_chap', 'tourner', 'valider', 'passer', 'fermer' }) do
        v[action] = function(_, ...) return self[action](self, ...) end
    end
    self.vue = v
    local w, h = vues.mesurer(v, df.global.gps.dimy - (self.frame.t or 6) - 6)   -- la barre du bas du jeu reste libre
    if self.frame.w ~= w or self.frame.h ~= h then self.frame.w, self.frame.h = w, h; self:updateLayout() end
end

local function cle_interface(self)
    return table.concat({tostring(revision_interface), tostring(anglais()),
        tostring(etat and etat.reduit), tostring(self.chap), tostring(self.page),
        tostring(self.quete_id), tostring(self.confirmer), tostring(self.lexique),
        tostring(etat and not etat.mode and tutoriel_en_cours()), tostring(etat and etat.astuces), tostring(self.question), df.global.gps.dimy,
        etat and self.montree and signature_etapes(PAR_ID[self.montree]) or ''}, ':')
end

function QuetesWidget:rafraichir()
    if not etat then return end
    local cle = cle_interface(self)
    if self.cle_interface == cle then return end
    self:construire_page()
    self.cle_interface = cle_interface(self)
end

function QuetesWidget:overlay_onupdate()
    if not dfhack.isMapLoaded() then return end
    local ok, err = xpcall(function()
        if not etat then charger_etat(); journal('‚tat charg‚') end
        local vue = self.chap ~= nil and not self.lexique and self.quete_id
        local avant = vue and etat.faites[vue]
        verifier()
        if vue and not avant and etat.faites[vue] then self:avancer() end   -- v32 : quˆte coch‚e toute seule -> suivante
        self:rafraichir()
    end, debug.traceback)
    if not ok then
        journal('ERREUR : ' .. tostring(err))
    elseif not self.premier then
        self.premier = true
        journal(('1re mise … jour OK : chapitre %s, %d citoyens, %d pts'):format(tostring(self.chap), citoyens(), points()))
    end
end

-- v40 : une alerte ouverte passe devant le panneau (d‚fini avant onInput et render)
local function alerte_ouverte()
    local ok, v = pcall(function()
        local mi = df.global.game.main_interface
        return mi.announcement_alert.open or mi.diplomacy.open
    end)
    if ok and v == true then return true end
    -- PGM : fenetre du jeu au milieu de l'ecran (texte d'arrivee, messages importants) : le panneau s'efface
    local ok2, n = pcall(function() return #df.global.world.status.popups end)
    return ok2 and n > 0
end
function QuetesWidget:onInput(keys)
    if self.attente then return false end
    if alerte_ouverte() then return false end
    local p, r = self.peinte, self.frame_rect
    local mx, my = dfhack.screen.getMousePos()
    if not (p and r and mx and mx >= r.x1 and mx <= r.x2 and my >= r.y1 and my <= r.y2) then return false end
    local x, y = mx - r.x1, my - r.y1
    if keys._MOUSE_L then
        if self.glisse then return true end
        local ok, clic = xpcall(function() return V.cliquer(p, x, y) end, debug.traceback)
        if not ok then journal('ERREUR clic : ' .. tostring(clic))
        elseif not clic and y < 3 then self.glisse = { mx = mx, my = my, l = r.x1, t = r.y1 } end   -- on tire le panneau par la planche du haut
        return true
    end
    if (keys.CONTEXT_SCROLL_UP or keys.CONTEXT_SCROLL_DOWN) and p.h > 3 then
        V.rouler(p, x, y, keys.CONTEXT_SCROLL_UP and -2 or 2)
        return true
    end
    return false
end

function QuetesWidget:onRenderBody()
    if not etat or not self.vue then return end
    local r = self.frame_rect
    local p = V.sur_jeu(r.x1, r.y1, r.width, r.height)
    p.etat = self.defilements
    vues.panneau(self.vue, p)
    self.peinte = p
end

-- v40 : une alerte ouverte (colonne de gauche) passe devant : le panneau s'efface, puis revient … sa fermeture
function QuetesWidget:render(dc)
    if self.attente then return end
    if alerte_ouverte() then return end
    QuetesWidget.super.render(self, dc)
end

function QuetesWidget:onRenderFrame(dc, rect)
    if self.glisse then
        local g = self.glisse
        local mx, my = dfhack.screen.getMousePos()
        if df.global.enabler.mouse_lbut == 0 then
            self.glisse = nil
            sauver_position(self.frame.l, self.frame.t)
        elseif mx then
            local l, t = math.max(0, g.l + mx - g.mx), math.max(0, g.t + my - g.my)
            if l ~= self.frame.l or t ~= self.frame.t then
                self.frame = { l = l, t = t, w = self.frame.w, h = self.frame.h }
                self:updateLayout(self.frame_parent_rect)
            end
        end
    end
    if etat and self.langue ~= anglais() then self.langue = anglais(); self:rafraichir() end
    QuetesWidget.super.onRenderFrame(self, dc, rect)
end

-- Position du panneau choisie par le joueur (glisser) : dfhack-config/tradfr/quetes-position.json
local POSITION = dfhack.getDFPath() .. '/dfhack-config/tradfr/quetes-position.json'
function sauver_position(l, t)
    dfhack.filesystem.mkdir_recursive(dfhack.getDFPath() .. '/dfhack-config/tradfr')
    pcall(json.encode_file, { l = l, t = t }, POSITION)
end
local function lire_position()
    local ok, p = pcall(json.decode_file, POSITION)
    if ok and type(p) == 'table' and tonumber(p.l) and tonumber(p.t) then return p end
end

hote.heberger({
    id = 'quetes', volet = 'interface', remplace = { 'tradfr-quetes.quetes' },
    nom = { fr = 'Qu\xc3\xaates de la forteresse', en = 'Fortress quests' },   -- UTF-8 (fichier en cp850)
    classe = QuetesWidget, focus = { 'dwarfmode/Default' }, intervalle = 300,
    demarrer = function(w)
        local p = lire_position()
        if p then w.frame = { l = p.l, t = p.t, w = w.frame.w, h = w.frame.h } end
    end,
    arreter = function()
        if ECRAN_ASTUCES and ECRAN_ASTUCES.isActive and ECRAN_ASTUCES:isActive() then pcall(function() ECRAN_ASTUCES:dismiss() end) end
        ECRAN_ASTUCES = nil
    end,
    evenement = function(code)
        -- changement de partie : on oublie l'‚tat en m‚moire
        if code == SC_MAP_UNLOADED then
            etat = nil
            revision_interface = revision_interface + 1
            bloc_minerai, prochain_scan = 0, 0
        end
    end,
})

-- Commande tradfr-quetes (appel‚e par le script du mˆme nom).
function commande(args)
    if args[1] == 'reset' then
        remettre_a_zero()
        print('tradfr-quetes : quˆtes remises … z‚ro (le mode sera redemand‚)')
    elseif args[1] == 'mode' and (args[2] == 'aide' or args[2] == 'gloire') then
        if changer_mode(args[2]) then print('tradfr-quetes : mode ' .. args[2]) else print("tradfr-quetes : chargez une forteresse d'abord") end
    elseif args[1] == 'langue' and (args[2] == 'fr' or args[2] == 'en' or args[2] == 'auto') then
        if changer_langue(args[2]) then print('tradfr-quetes : ' .. args[2]) else print("tradfr-quetes : chargez une forteresse d'abord") end
    elseif args[1] == nil or args[1] == 'ouvrir' then
        RG.module_choisir('quetes', true)
        ouvrir_panneau()
        print('tradfr-quetes : panneau ouvert')
    else
        print('  tradfr-quetes              -> ouvrir le panneau')
        print('  tradfr-quetes mode aide    -> cadeaux + rang + astuces')
        print('  tradfr-quetes mode gloire  -> rang + astuces seulement')
        print('  tradfr-quetes langue fr|en|auto -> choisir la langue du journal')
        print('  tradfr-quetes reset        -> tout remettre … z‚ro')
    end
end
