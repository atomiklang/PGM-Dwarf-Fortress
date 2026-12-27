--@module = true
-- Quêtes des nouveautés (volet 20) : ce que PGM et les mods du pack ajoutent au jeu.
-- Une quête n'existe que si son bâtiment, sa recette ou son module existe dans la partie chargée.
-- Toutes sont en « bonus » : elles ne retiennent jamais l'ouverture d'un autre chapitre.

ROYAUME, LEGENDES = 17, 18
CHAPITRES = {
    [ROYAUME] = { fr = 'Royaume', en = 'Realm' },
    [LEGENDES] = { fr = 'Métaux de légende', en = 'Legendary metals', court_fr = 'Métaux rares', court_en = 'Rare metals' },
}

-------------------------------------------------------------------------------- lecture du jeu (remplacée dans les tests)
acces = {}
local connus = {}
function oublier() connus = {} end
local function memo(cle, f)
    if connus[cle] == nil then
        local ok, v = pcall(f)
        connus[cle] = ok and v or false
    end
    return connus[cle]
end

-- id du bâtiment de mod dans ce monde (false s'il n'y est pas)
function acces.modele(code)
    return memo('bat:' .. code, function()
        for _, d in ipairs(df.global.world.raws.buildings.all) do if d.code == code then return { id = d.id } end end
    end)
end
function acces.recette(code)
    return memo('rec:' .. code, function()
        for _, r in ipairs(df.global.world.raws.reactions.reactions) do if r.code == code then return true end end
    end)
end
-- bâtiments terminés d'un modèle ; motif = début du code (« DFL_ » pour toutes nos lumières)
function acces.construit(motif)
    local ids = memo('ids:' .. motif, function()
        local t = {}
        for _, d in ipairs(df.global.world.raws.buildings.all) do if d.code:sub(1, #motif) == motif then t[d.id] = true end end
        return t
    end) or {}
    if not next(ids) then return false end
    for _, liste in ipairs({ 'WORKSHOP_CUSTOM', 'FURNACE_CUSTOM' }) do
        for _, b in ipairs(df.global.world.buildings.other[liste]) do
            if ids[b:getCustomType()] and b:getBuildStage() >= b:getMaxBuildStage() then return true end
        end
    end
    return false
end
function acces.fini(genre, nom)
    for _, b in ipairs(df.global.world.buildings.other[genre == 'four' and 'FURNACE_ANY' or 'WORKSHOP_ANY']) do
        local types = genre == 'four' and df.furnace_type or df.workshop_type
        if b.type == types[nom] and b:getBuildStage() >= b:getMaxBuildStage() then return true end
    end
    return false
end
-- un objet fait par le fort (pas acheté) ; test(objet)
function acces.objet(genre, test)
    for _, it in ipairs(df.global.world.items.other[genre]) do
        if not it.flags.foreign and not it.flags.garbage_collect and (not test or test(it)) then return true end
    end
    return false
end
function acces.lingot(code)
    local m = memo('metal:' .. code, function() local i = dfhack.matinfo.find('INORGANIC:' .. code); return i and { t = i.type, i = i.index } end)
    if not m then return false end
    return acces.objet('BAR', function(it) return it:getMaterial() == m.t and it:getMaterialIndex() == m.i end)
end
function acces.objet_nomme(genre, motif)
    return acces.objet(genre, function(it) local d = dfhack.items.getSubtypeDef(it:getType(), it:getSubtype()); return d and d.id:find(motif) ~= nil end)
end
function acces.graine(motif)
    return acces.objet('SEEDS', function(it) local i = dfhack.matinfo.decode(it); return i and i.plant and i.plant.id:find(motif) ~= nil or false end)
end
function acces.actif(id) return reqscript('tradfr/socle/registre').etat(id) == 'actif' end
function acces.eleve()
    local U = reqscript('tradfr/modules/contenu/universite')
    for id in pairs(U.acces.universites()) do if next(U.places(id)) then return true end end
    return false
end
function acces.villes()   -- loyauté de chaque ville tenue
    local V, r = reqscript('tradfr/modules/contenu/villes'), {}
    for id in pairs(V.acces.villes()) do if not V.revoltee(id) then r[#r + 1] = V.loyaute(id) end end
    return r
end
-- fournis par le journal des quêtes
function acces.faite() return false end
function acces.evenement() return false end
function acces.escouades() return 0 end
function acces.taverne() return false end
function acces.temple() return false end

local function A(nom, a, b) return function() return acces[nom](a, b) end end   -- pas de unpack : DFHack est en Lua 5.3
local function tenue() return acces.actif('royaume') and #acces.villes() > 0 end
local FONDUE, NIEMST = 'PURIFY_MITHRIL_FFF', 'NT_GRIND_BONES_WITH_QUERN'
LOYAUTE_VISEE = 60

-------------------------------------------------------------------------------- les quêtes
QUETES = {
    { id = 'pgm_torches', chap = 16, titre_fr = "De la lumière", titre_en = "Let there be light",
      but_fr = "Fabriquer des torches et en poser une.", but_en = "Make torches and place one.",
      p_fr = "Seigneur, on ne voit plus ses pieds dans les couloirs. Le charpentier dit qu'un simple rondin suffit pour deux torches.",
      p_en = "My lord, we cannot see our own feet in the halls. The carpenter says a single log makes two torches.",
      e_fr = { "Atelier de charpentier : fabriquez des torches.", "Menu Construire, parmi les ateliers : posez une torche dans un couloir ou contre un mur." },
      e_en = { "Carpenter's workshop: make torches.", "Build menu, among the workshops: place a torch in a hall or against a wall." },
      a_fr = "L'effet se voit surtout la nuit et sous terre.", a_en = "The effect shows best at night and underground.",
      c = { { 'WOOD:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 5, "5 rondins", "5 logs" } },
      visible = A('modele', 'DFL_STAND_TORCH'), ok = A('construit', 'DFL_'),
      etapes = { [1] = A('objet_nomme', 'TOOL', 'DFL_TORCH'), [2] = A('construit', 'DFL_') } },

    { id = 'pgm_escouades', chap = 13, titre_fr = "Commander sur la carte", titre_en = "Command on the map",
      but_fr = "Diriger vos soldats directement sur la carte.", but_en = "Lead your soldiers directly on the map.",
      p_fr = "Seigneur, au combat, crier un ordre vaut mieux que l'écrire. Montrez du doigt, nos soldats iront.",
      p_en = "My lord, in battle a shouted order beats a written one. Point, and our soldiers will go.",
      e_fr = { "Maintenez le clic gauche et entourez vos soldats, ou cliquez le bouton de l'escouade à droite.", "Clic droit sur le sol : ils y vont. Clic droit sur un ennemi : ils attaquent.", "Dans la barre du bas, choisissez Fin de service pour les rendre à leur vie, puis validez." },
      e_en = { "Hold left click and draw a box around your soldiers, or click the squad's button on the right.", "Right-click the ground: they go there. Right-click an enemy: they attack.", "In the bottom bar, pick the end of duty to let them go, then click Done." },
      a_fr = "Seuls les nains enrôlés obéissent.", a_en = "Only enlisted dwarves obey.",
      c = { { 'SHIELD:ITEM_SHIELD_SHIELD', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 boucliers", "2 shields" } },
      visible = function() return acces.actif('escouades') and acces.escouades() > 0 end },

    { id = 'pgm_universite', chap = 7, titre_fr = "L'université", titre_en = "The university",
      but_fr = "Ouvrir une université et y inscrire un élève.", but_en = "Open a university and enroll a student.",
      p_fr = "Seigneur, nos meilleurs artisans vieillissent. Donnons aux jeunes un lieu où apprendre un métier.",
      p_en = "My lord, our best crafters are getting old. Let us give the young a place to learn a trade.",
      e_fr = { "Menu Construire, parmi les ateliers : bâtissez l'université. Il faut 10 blocs, 5 tables et 5 chaises.", "Sélectionnez-la et cliquez Gérer les cours.", "Choisissez un élève, puis son métier." },
      e_en = { "Build menu, among the workshops: build the university. It takes 10 blocks, 5 tables and 5 chairs.", "Select it and click the button that manages its classes.", "Choose a student, then a trade." },
      a_fr = "Un jour de cours, un jour de travail : l'élève reste utile au fort.", a_en = "One day of class, one day of work: the student stays useful.",
      c = { { 'TOOL:ITEM_TOOL_BOOKCASE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 étagère", "1 bookcase" } },
      visible = function() return acces.actif('universite') and acces.modele('PGM_UNIVERSITY') end, ok = A('eleve'),
      etapes = { [1] = A('construit', 'PGM_UNIVERSITY'), [3] = A('eleve') } },

    { id = 'pgm_os', chap = 10, titre_fr = "Rien ne se perd", titre_en = "Waste not",
      but_fr = "Tirer des os ou des coquilles de quoi faire de l'acier.", but_en = "Turn bones or shells into a steelmaking flux.",
      p_fr = "Seigneur, le tas de déchets déborde d'os. Moulus fins, ils remplacent la pierre qui manque à nos aciéries.",
      p_en = "My lord, the refuse pile overflows with bones. Ground fine, they replace the stone our steelworks lack.",
      e_fr = { "Construisez un moulin à bras et gardez un sac vide.", "Faites-y moudre des coquilles ou des os.", "Poudre d'os : passez-la au four à céramique avec du charbon. La poudre de coquilles est déjà prête.", "La fonderie propose alors l'acier à partir de poudre. Validez." },
      e_en = { "Build a quern and keep an empty bag.", "Grind shells or bones in it.", "Bone powder: refine it at the kiln with coal. Shell powder is ready as it is.", "The smelter now offers steel made with powder. Click Done." },
      a_fr = "Utile quand la carte n'a ni calcaire, ni dolomite, ni marbre.", a_en = "Handy when the map has no limestone, dolomite or marble.",
      c = { { 'BAR:NONE', 'COAL:CHARCOAL', 5, "5 charbons de bois", "5 charcoal" } },
      visible = A('recette', NIEMST), etapes = { [1] = A('fini', 'atelier', 'Quern') } },

    { id = 'pgm_instrument', chap = 10, titre_fr = "La musique de la montagne", titre_en = "Music of the mountain",
      but_fr = "Fabriquer un instrument de musique.", but_en = "Craft a musical instrument.",
      p_fr = "Seigneur, on chante faux à la taverne. Avec un vrai instrument, au moins, on chanterait faux en rythme.",
      p_en = "My lord, they sing off-key in the tavern. With a real instrument they would at least do it in time.",
      e_fr = { "Regardez les instruments proposés à l'atelier d'artisanat, au four à céramique ou à la verrerie.", "Le plus simple est l'ocarina, d'une seule pièce. Les autres demandent plusieurs pièces, puis un assemblage." },
      e_en = { "See which instruments the craftsdwarf's workshop, the kiln or the glass furnace offer.", "The ocarina is the simplest: a single piece. Others need several parts, then assembly." },
      a_fr = "Rangez l'instrument dans un coffre de la taverne pour qu'on en joue.", a_en = "Keep it in a tavern chest so patrons can play it.",
      c = { { 'STATUE:NONE', 'INORGANIC:GRANITE', 1, "1 statue", "1 statue" } },
      visible = A('taverne'), ok = A('objet', 'INSTRUMENT'), etapes = { [2] = A('objet', 'INSTRUMENT') } },

    { id = 'pgm_emporium', chap = 10, titre_fr = "Un fort qui a de l'allure", titre_en = "A fort with style",
      but_fr = "Fabriquer un objet de décoration.", but_en = "Make a decoration.",
      p_fr = "Seigneur, un marchand a pris notre grande salle pour une carrière. Il est temps de décorer.",
      p_en = "My lord, a merchant mistook our great hall for a quarry. It is time to decorate.",
      e_fr = { "Construisez le Decoration Emporium avec 2 blocs.", "Fabriquez-y une enseigne, un tapis, un miroir ou une torchère.", "Posez l'objet dans une pièce, puis validez." },
      e_en = { "Build the Decoration Emporium with 2 blocks.", "Make a sign, a rug, a mirror or a standing torch in it.", "Place it in a room, then click Done." },
      a_fr = "", a_en = "",
      c = { { 'BLOCKS:NONE', 'INORGANIC:GRANITE', 5, "5 blocs de pierre", "5 stone blocks" } },
      visible = A('modele', 'DECORATION_EMPORIUM'), etapes = { [1] = A('construit', 'DECORATION_EMPORIUM') } },

    { id = 'pgm_carte', chap = ROYAUME, titre_fr = "Lire la carte du monde", titre_en = "Read the world map",
      but_fr = "Repérer qui vous entoure.", but_en = "See who surrounds you.",
      p_fr = "Seigneur, les marchands parlent de villes que je ne saurais pas montrer du doigt. Déplions la carte.",
      p_en = "My lord, the merchants speak of towns I could not point to. Let us unfold the map.",
      e_fr = { "Ouvrez la carte du monde, en bas à droite.", "Les boutons Noms, Troupes et Habitants ajoutent chacun une information. Allumez Habitants.", "Trouvez votre fort et la ville la plus proche, puis validez." },
      e_en = { "Open the world map, at the lower right.", "The Names, Troops and People buttons each add information. Turn People on.", "Find your fort and the nearest town, then click Done." },
      a_fr = "Une troupe ennemie en rouge marche vers vous.", a_en = "An enemy troop shown in red is marching on you.",
      visible = A('actif', 'carte') },

    { id = 'pgm_voisins', chap = ROYAUME, titre_fr = "Vos voisins", titre_en = "Your neighbors",
      but_fr = "Savoir qui vous apprécie, et pourquoi.", but_en = "Learn who likes you, and why.",
      p_fr = "Seigneur, un allié d'aujourd'hui peut être l'ennemi de demain. Tenons le compte de nos amitiés.",
      p_en = "My lord, today's ally may be tomorrow's enemy. Let us keep track of our friendships.",
      e_fr = { "Sur la carte du monde, cliquez le bouton Royaume.", "Onglet Voisins : choisissez un peuple. La note va de -100 à +100, et ses raisons sont écrites dessous.", "Regardez une proposition : avant de confirmer, l'écran dit qui se rapproche et qui s'éloigne. Validez." },
      e_en = { "On the world map, click the Realm button.", "Neighbors tab: pick a people. The score runs from -100 to +100, with its reasons below.", "Look at a proposal: before you confirm, the screen shows who moves closer and who moves away. Click Done." },
      a_fr = "Un voisin tombé sous -60 peut vous déclarer la guerre. Une menace l'annonce, et un émissaire peut l'éviter.", a_en = "A neighbor below -60 may declare war. A threat comes first, and an envoy can prevent it.",
      visible = A('actif', 'royaume') },

    { id = 'pgm_ville', chap = ROYAUME, titre_fr = "Prendre une ville", titre_en = "Take a town",
      but_fr = "Conquérir et occuper une ville voisine.", but_en = "Conquer and occupy a nearby town.",
      p_fr = "Seigneur, une ville mal défendue nourrirait notre fort toute l'année. Mais ceux qui la prendront n'en reviendront pas : ils devront la tenir.",
      p_en = "My lord, a poorly defended town could feed our fort all year. But those who take it will not come back: they must hold it.",
      e_fr = { "Dans Royaume, ouvrez la fiche d'un voisin et comparez ses villes : distance et habitants.", "Cliquez Attaquer, puis cochez une escouade bien équipée. Gardez-en une autre au fort.", "Attendez le rapport de la mission." },
      e_en = { "In Realm, open a neighbor's page and compare its towns: distance and population.", "Click the attack button, then pick a well-equipped squad. Keep another one at the fort.", "Wait for the mission report." },
      a_fr = "Vos soldats restent dans la ville, et cette prise vous met en guerre avec son peuple.", a_en = "Your soldiers stay in the town, and taking it puts you at war with its people.",
      visible = function() return acces.actif('royaume') and (acces.escouades() >= 2 or #acces.villes() > 0) end, ok = tenue },

    { id = 'pgm_loyaute', chap = ROYAUME, titre_fr = "Garder une ville", titre_en = "Hold a town",
      but_fr = "Amener une ville à 60 de loyauté.", but_en = "Bring a town to 60 loyalty.",
      p_fr = "Seigneur, la ville est à nous, mais ses habitants nous regardent de travers. Si nous leur prenons trop, nous la perdrons.",
      p_en = "My lord, the town is ours, but its people glare at us. If we take too much, we will lose it.",
      e_fr = { "Royaume, onglet Vos villes : regardez la loyauté et ce qui la fait bouger.", "Choisissez ce que le convoi rapporte à chaque saison. Rien laisse tout à la ville, qui s'apaise plus vite.", "Faites la paix avec son ancien peuple quand c'est possible." },
      e_en = { "Realm, towns tab: check loyalty and what moves it.", "Choose what the seasonal convoy brings. Nothing leaves it all to the town, which calms down faster.", "Make peace with its former people when you can." },
      a_fr = "Sous 25, la ville gronde et peut se révolter. Dès 75, ses convois sont plus gros.", a_en = "Below 25 the town grumbles and may revolt. From 75 its convoys grow.",
      visible = tenue, ok = function() for _, l in ipairs(acces.villes()) do if l >= LOYAUTE_VISEE then return true end end return false end },

    { id = 'pgm_mithril', chap = LEGENDES, titre_fr = "Le mithril", titre_en = "Mithril",
      but_fr = "Fondre un premier lingot de mithril impur.", but_en = "Smelt a first bar of impure mithril.",
      p_fr = "Seigneur, les anciens parlaient d'une veine claire qui chante sous la pioche. Si elle court ici, trouvons-la.",
      p_en = "My lord, the elders spoke of a pale vein that sings under the pick. If it runs here, let us find it.",
      e_fr = { "Cherchez du mithril brut en creusant profond, surtout dans le granite, le gneiss et les filons des autres roches.", "Fondez le minerai à la fonderie : il donne du mithril impur." },
      e_en = { "Look for raw mithril by digging deep, mostly in granite, gneiss and the veins of other rocks.", "Smelt the ore at the smelter: it yields impure mithril." },
      a_fr = "Toutes les cartes n'en ont pas. Les caravanes peuvent aider ; sinon, passez cette quête.", a_en = "Not every map has some. Caravans may help; otherwise skip this quest.",
      c = { { 'BAR:NONE', 'COAL:CHARCOAL', 5, "5 charbons de bois", "5 charcoal" } },
      visible = A('recette', FONDUE), ok = function() return acces.lingot('IMPURE_MITHRIL_FFF') or acces.lingot('MITHRIL_MEPH') end,
      etapes = { [2] = A('lingot', 'IMPURE_MITHRIL_FFF') } },

    { id = 'pgm_haut_fourneau', chap = LEGENDES, titre_fr = "Le haut fourneau", titre_en = "The blast furnace",
      but_fr = "Purifier le mithril au feu de la terre.", but_en = "Purify mithril with the fire of the earth.",
      p_fr = "Seigneur, notre fonderie est trop tiède pour ce métal. Il lui faut la chaleur du magma.",
      p_en = "My lord, our smelter is too cool for this metal. It needs the heat of magma.",
      e_fr = { "Construisez un haut fourneau sur du magma. Il faut 5 lingots et 4 cuirs tannés.", "Purifiez 4 lingots de mithril impur. Prévoyez 3 charbons." },
      e_en = { "Build a blast furnace over magma. It takes 5 bars and 4 tanned hides.", "Purify 4 impure mithril bars. Have 3 coal ready." },
      a_fr = "Chaque fournée rend aussi un peu d'argent.", a_en = "Each batch also yields a little silver.",
      c = { { 'BAR:NONE', 'INORGANIC:GOLD', 1, "1 lingot d'or", "1 gold bar" } },
      visible = function() return acces.recette(FONDUE) and acces.modele('BLAST_FURNACE_FFF') and (acces.faite('magma') or acces.construit('BLAST_FURNACE_FFF')) end,
      ok = A('lingot', 'MITHRIL_MEPH'), etapes = { [1] = A('construit', 'BLAST_FURNACE_FFF'), [2] = A('lingot', 'MITHRIL_MEPH') } },

    { id = 'pgm_acier_nain', chap = LEGENDES, titre_fr = "L'acier nain", titre_en = "Dwarfsteel",
      but_fr = "Allier l'acier et l'or.", but_en = "Alloy steel and gold.",
      p_fr = "Seigneur, mon aïeul jurait qu'on pouvait marier l'or à l'acier. Tout le monde riait. Le haut fourneau nous attend.",
      p_en = "My lord, my forebear swore gold could be wed to steel. Everyone laughed. The blast furnace awaits.",
      e_fr = { "Préparez 1 lingot d'acier, 1 lingot d'or et 3 charbons.", "Au haut fourneau, produisez l'acier nain." },
      e_en = { "Prepare 1 steel bar, 1 gold bar and 3 coal.", "At the blast furnace, make dwarfsteel." },
      a_fr = "Plus tard, avec de l'obsidienne et de l'adamantine, il donne l'acier de titan.", a_en = "Later, with obsidian and adamantine, it becomes titansteel.",
      c = { { 'BIN:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 4, "4 bacs", "4 bins" } },
      visible = function() return acces.recette('MAKE_DWARFSTEEL_FFF') and acces.construit('BLAST_FURNACE_FFF') end,
      ok = A('lingot', 'DWARFSTEEL_FFF'), etapes = { [2] = A('lingot', 'DWARFSTEEL_FFF') } },

    { id = 'pgm_runes', chap = LEGENDES, titre_fr = "Les runes", titre_en = "Runes",
      but_fr = "Graver des runes sur une arme.", but_en = "Inscribe runes on a weapon.",
      p_fr = "Seigneur, le fil d'adamantine ne sert pas qu'aux étoffes. Glissé dans l'acier, il s'éveille.",
      p_en = "My lord, adamantine thread is not only for cloth. Laid into steel, it wakes.",
      e_fr = { "Construisez l'atelier de runes : 1 chaise, 3 tables, 4 blocs et 4 bacs.", "Extrayez un fil d'adamantine à l'atelier d'artisanat.", "Gravez des runes sur votre meilleure arme." },
      e_en = { "Build the runecrafter's workshop: 1 chair, 3 tables, 4 blocks and 4 bins.", "Extract an adamantine strand at the craftsdwarf's workshop.", "Inscribe runes on your best weapon." },
      a_fr = "L'arme garde son métal : choisissez-la bien avant de la graver.", a_en = "The weapon keeps its metal: choose well before inscribing it.",
      c = { { 'STATUE:NONE', 'INORGANIC:GRANITE', 1, "1 statue", "1 statue" } },
      visible = function() return acces.modele('RUNECRAFTER_FFF') and (acces.evenement('adamantine') or acces.faite('adamantine')) end,
      ok = A('objet_nomme', 'WEAPON', 'RUNEFORGED'), etapes = { [1] = A('construit', 'RUNECRAFTER_FFF'), [3] = A('objet_nomme', 'WEAPON', 'RUNEFORGED') } },

    { id = 'pgm_autel', chap = 3, titre_fr = "L'autel des rites", titre_en = "The ritual altar",
      but_fr = "Accomplir un rite pour une divinité.", but_en = "Perform a rite for a deity.",
      p_fr = "Seigneur, les fidèles prient, mais les dieux, dit-on, préfèrent les cadeaux. Dressons-leur un autel.",
      p_en = "My lord, the faithful pray, but gods, they say, prefer gifts. Let us raise them an altar.",
      e_fr = { "Menu Construire, parmi les ateliers : bâtissez l'autel rituel avec une pierre.", "Choisissez un rite. Il demande deux offrandes et un tonneau ou une jarre vide : la première est écrite dans son nom.", "Validez quand le rite est accompli." },
      e_en = { "Build menu, among the workshops: build the ritual altar with one stone.", "Pick a ritual. It needs two offerings and an empty barrel or pot: the first is shown in its name.", "Click Done once the rite is performed." },
      a_fr = "Chaque divinité accorde ses propres bienfaits.", a_en = "Each deity grants its own blessings.",
      c = { { 'BARREL:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 2, "2 tonneaux", "2 barrels" } },
      visible = function() return acces.modele('RITUAL_ALTAR') and acces.temple() end, etapes = { [1] = A('construit', 'RITUAL_ALTAR') } },

    { id = 'pgm_arbres', chap = 9, titre_fr = "Cultiver les arbres des cavernes", titre_en = "Farm the cavern trees",
      but_fr = "Tirer des graines d'une bûche et les planter.", but_en = "Get seeds from a log and plant them.",
      p_fr = "Seigneur, descendre couper du bois au milieu des bêtes, c'est courageux. Le faire pousser chez nous, c'est malin.",
      p_en = "My lord, felling trees among beasts is brave. Growing them at home is clever.",
      e_fr = { "Rapportez une bûche de champignon géant des cavernes.", "Atelier de charpentier : tirez-en des graines.", "Plantez-les dans un champ souterrain, puis validez. La récolte redonne du bois et des graines chez le charpentier." },
      e_en = { "Bring back a log from a giant cavern mushroom.", "Carpenter's workshop: process it into seeds.", "Plant them in an underground plot, then click Done. The harvest yields wood and seeds at the carpenter's." },
      a_fr = "", a_en = "",
      c = { { 'BUCKET:NONE', 'PLANT_MAT:NETHER_CAP:WOOD', 1, "1 seau", "1 bucket" } },
      visible = function() return acces.recette('EXTRACT_TOWER_CAP_SEEDS') and acces.evenement('caverne') end, etapes = { [2] = A('graine', '_FUNGLING$') } },
}

-- Les fichiers sont en UTF-8, le jeu en cp437/850.
local function convertir(v)
    if type(v) == 'string' then return dfhack.utf2df(v) end
    return v
end
for _, q in ipairs(QUETES) do
    q.bonus = true
    for k, v in pairs(q) do
        if k ~= 'id' then
            if type(v) == 'string' then q[k] = convertir(v)
            elseif k == 'e_fr' or k == 'e_en' then for i, s in ipairs(v) do v[i] = convertir(s) end
            elseif k == 'c' then for _, c in ipairs(v) do c[4], c[5] = convertir(c[4]), convertir(c[5]) end end
        end
    end
end
for _, c in pairs(CHAPITRES) do for k, v in pairs(c) do c[k] = convertir(v) end end
