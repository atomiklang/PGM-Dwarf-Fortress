--@module = true
-- TradFr — classement des Options PGM : onglets, sections, noms simples et explication de chaque module.
-- Écrit pour quelqu'un qui découvre le mod. Un module absent d'ici reste visible, dans « Autres ».

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')

local function L(fr, en) return { fr = fr, en = en } end

-- Anciens modules : DFHack relit tous les scripts présents, une vieille copie du mod peut encore les déclarer.
local RETIRES = { demo = true }

ONGLETS = {
    { id = 'gameplay', nom = L('Gameplay', 'Gameplay'), sections = {
        { nom = L('Combat', 'Combat'), modules = { 'ennemis', 'escouades', 'vitesse' } },
        { nom = L('Vie du fort', 'Fortress life'), modules = { 'universite', 'arbres', 'quetes', 'metiers', 'outils' } },
        { nom = L('Monde et mods', 'World and mods'), modules = { 'monde', 'royaume', 'naissances', 'sites', 'nains_par_defaut', 'instincts', 'animaux' } },
        { nom = L('Autres', 'Other'), modules = {}, autres = true },
    } },
    { id = 'interface', nom = L('Interface', 'Interface'), sections = {
        { nom = L('Avant la partie', 'Before the game'), modules = { 'astuces-site', 'bilan-site', 'preparation', 'preparez-vous' } },
        { nom = L('Pendant la partie', 'During the game'), modules = { 'carte', 'alertes', 'ressources', 'touches', 'icones-ateliers', 'mois', 'quitter' } },
        { nom = L('Textes et couleurs', 'Text and colours'), modules = { 'police', 'traduction', 'textes-dfhack', 'etiquettes', 'qualite', 'couleurs-sexe' } },
    } },
    { id = 'graphismes', nom = L('Graphismes', 'Graphics'), sections = {
        { nom = L('Lumière et météo', 'Light and weather'), modules = { 'lumieres', 'meteo' } },
        { nom = L('Mouvements', 'Movement'), modules = { 'animations' } },
    } },
    { id = 'musique', nom = L('Musique', 'Music'), sections = {
        { nom = L('Musique', 'Music'), modules = { 'musique' } },
    } },
}

local function M(fr, en, aide_fr, aide_en) return { nom = L(fr, en), aide = L(aide_fr, aide_en) } end
TEXTES = {
    -- Gameplay
    ennemis = M('Ennemis plus malins pendant les sièges', 'Smarter enemies during sieges',
        "Les assiégeants percent vos murs plus vite et évitent les endroits où les leurs sont morts. Leur nombre ne change pas.",
        "Besiegers break through your walls faster and avoid places where their own have died. Their numbers do not change."),
    royaume = M('Royaume : relations, émissaires et villes', 'Realm: relations, envoys and towns',
        "Sur la carte du monde, voyez qui vous aime ou non, envoyez des émissaires ou prenez des villes : elles vous envoient des convois. Un voisin très fâché peut vous attaquer.",
        "On the world map, see who likes you or not, send envoys or capture towns, which send you convoys. A very angry neighbour may attack you."),
    universite = M('Université : former vos nains', 'University: train your dwarves',
        "Un grand bâtiment où cinq nains étudient chacun un métier, un jour sur deux. Il apparaît dans les mondes créés avec cette version de PGM.",
        "A large building where five dwarves each study a trade, every other day. It appears in worlds created with this version of PGM."),
    arbres = M('Replanter des arbres', 'Replant trees',
        "Outil « couper des arbres » : un bouton permet de tracer une zone à reboiser. Un nain y plante des pousses, adultes en un an et demi (un an avec de la potasse).",
        "In the game's tree cutting tool, a button lets you mark an area to replant. A farming dwarf plants saplings there, grown in a year and a half (one year with potash)."),
    escouades = M('Commander les escouades sur la carte', 'Command squads on the map',
        "Sélectionnez vos soldats à la souris, puis clic droit pour les déplacer ou attaquer. Boutons pour tenir, patrouiller ou se replier.",
        "Select your soldiers with the mouse, then right-click to move or attack. Buttons to hold, patrol or fall back."),
    vitesse = M('Ralentir ou accélérer le jeu', 'Slow down or speed up the game',
        "Survolez le bouton lecture pour choisir la vitesse : quart, moitié, normale ou double.",
        "Hover over the play button to pick a speed: quarter, half, normal or double."),
    quetes = M('Quêtes pour guider la forteresse', 'Quests to guide your fortress',
        "De petits objectifs, avec des conseils, pour apprendre le jeu et savoir quoi faire ensuite.",
        "Small goals with tips, to learn the game and know what to do next."),
    metiers = M('Groupes de métiers tout prêts', 'Ready-made work groups',
        "Au début d'un fort, crée des groupes de métiers clairs. Les couper ensuite n'efface pas les groupes déjà créés.",
        "Creates clear work groups at the start of a fort. Turning this off later does not delete groups already created."),
    outils = M('Aides DFHack et équipement des nains', 'DFHack helpers and dwarf equipment',
        "Allume des aides DFHack qui ne décident rien à votre place, et rend aux nains l'équipement que certains mods leur retirent.",
        "Turns on DFHack helpers that never decide for you, and gives dwarves back equipment some mods take away."),
    monde = M('Mondes variés, comme sur Terre', 'Varied worlds, like Earth',
        "Nouveau monde : pôles froids et équateur chaud, durs, puis terres moyennes et douces entre les deux. PGM refait le terrain tant qu'il manque un type de départ. Vos réglages détaillés restent intacts.",
        "New world: harsh cold poles and hot equator, with moderate then gentle lands between. PGM redraws the terrain until every kind of start exists. Your own detailed settings are left alone."),
    naissances = M('Des naissances dans tout le monde', 'Births across the whole world',
        "Les peuples du monde continuent d'avoir des enfants après la création du monde, au lieu de s'arrêter à un plafond.",
        "The world's peoples keep having children after world creation, instead of stopping at a cap."),
    sites = M('Réparer les chefs et propriétaires de sites', 'Repair site leaders and owners',
        "Corrige deux erreurs du jeu : des chefs mal rattachés à leur peuple, et des sites au mauvais propriétaire.",
        "Fixes two game errors: leaders not properly tied to their people, and sites with the wrong owner."),
    nains_par_defaut = M('Commencer avec les nains', 'Start with the dwarves',
        "Au choix du site, les nains sont sélectionnés d'avance. Vous pouvez toujours prendre un autre peuple.",
        "Dwarves are preselected when choosing a site. You can still pick another people."),
    instincts = M('Animaux sauvages plus vrais', 'More lifelike wild animals',
        "Les proies fuient les chasseurs qui approchent, les chasseurs gardent leur sang-froid, un éléphant blessé charge. Vos bêtes ne changent pas.",
        "Prey runs from approaching hunters, hunters keep their nerve, and a wounded elephant charges. Your own animals are unchanged."),
    animaux = M('Animaux domestiques variés', 'Varied domestic animals',
        "Fait marcher le mod de ryno et mcnuggy (robes variées des chiens, chats, vaches…) avec Fantastic Fantasy Fortress. Sans leur mod, ne fait rien.",
        "Makes the mod by ryno and mcnuggy (varied coats for dogs, cats, cows...) work with Fantastic Fantasy Fortress. Does nothing without their mod."),
    -- Interface
    ['astuces-site'] = M('Conseils pour choisir le site', 'Tips for choosing a site',
        "Ajoute un bouton « Astuces » sur l'écran de choix du site.", 'Adds a "Tips" button to the site choice screen.'),
    carte = M('Noms, troupes et habitants sur la carte du monde', 'Names, troops and people on the world map',
        "Écrit les noms des mers, montagnes et forêts, et montre les troupes proches et la taille des villes. Trois boutons pour choisir.",
        "Writes the names of seas, mountains and forests, and shows nearby troops and the size of towns. Three buttons to choose."),
    ['bilan-site'] = M('Résumé du site choisi', 'Summary of the chosen site',
        "Montre en un encart le bois, le fer, l'eau, l'argile et les voisins du site.",
        "Shows wood, iron, water, clay and neighbours of the site at a glance."),
    preparation = M('Préparer facilement son départ', 'Easier starting supplies',
        "Recherche, tri, quantités et listes toutes prêtes pour choisir ce que vos nains emportent.",
        "Search, sorting, quantities and ready-made lists to choose what your dwarves take along."),
    ['preparez-vous'] = M('Objets de départ bien rangés', 'Tidy starting items',
        "Regroupe les objets proches et les trie par ordre alphabétique français. Sans effet en anglais.",
        "Groups similar items and sorts them by their French names. No effect in English."),
    alertes = M('Alertes regroupées', 'Grouped alerts',
        "Range les alertes en combat, prioritaires, normales et silencieuses. Vous choisissez ce qui mérite votre attention.",
        "Sorts alerts into combat, priority, normal and silent. You choose what deserves your attention."),
    ressources = M('Bandeau des ressources plus lisible', 'Clearer resource bar',
        "Réserves et humeur du fort mieux espacées en haut de l'écran. Les nombres restent ceux du jeu.",
        "Better spaced supplies and fortress mood at the top of the screen. The numbers are the game's own."),
    touches = M('Touches affichées sur les boutons', 'Hotkeys shown on buttons',
        "Écrit la vraie touche du clavier sur les boutons du bas et les menus de construction.",
        "Shows the actual keyboard key on the bottom buttons and building menus."),
    ['icones-ateliers'] = M('Icônes des ateliers ajoutés par les mods', 'Icons for modded workshops',
        "Dans le menu de construction, chaque atelier de mod montre sa propre icône.",
        "In the building menu, each modded workshop shows its own icon."),
    mois = M('Le vrai mois à côté du bouton pause', 'Real month next to the pause button',
        "Affiche « Mai » plutôt qu'un mois nain, avec la couleur de la saison.",
        'Shows "May" rather than a dwarven month, coloured by season.'),
    quitter = M('Bouton « Quitter » plus large', 'Wider "Quit" button',
        "Agrandit le bouton pour que le mot français tienne dedans.", "Widens the button so the French word fits."),
    police = M('Police de caractères', 'Font',
        "Choisissez l'écriture du jeu, ou la vôtre dans le dossier PGM - Ajouts/Polices. Change au prochain lancement.",
        "Choose the game's font, or your own from the PGM - Ajouts/Polices folder. Changes on next launch."),
    traduction = M("Drapeau de langue sur l'écran titre", 'Language flag on the title screen',
        "Un clic sur le drapeau passe du français à l'anglais.", "Click the flag to switch between French and English."),
    ['textes-dfhack'] = M('DFHack et mods en français', 'DFHack and mods in French',
        "Traduit aussi les fenêtres de DFHack et de certains mods. Sans effet en anglais.",
        "Also translates DFHack windows and some mods into French. No effect in English."),
    etiquettes = M('Usage de chaque matière', 'What each material is for',
        "Ajoute au nom des matières leur usage : fer, résiste au magma, combustible, comestible...",
        "Adds each material's use to its name: ore of iron, magma-safe, fuel, edible..."),
    qualite = M('Couleur selon la qualité des objets', 'Colour by item quality',
        "Remplace les symboles autour des noms d'objets par une couleur. Les artefacts sont en rouge.",
        "Replaces the symbols around item names with a colour. Artifacts are red."),
    ['couleurs-sexe'] = M('Mâle en bleu, femelle en rose', 'Male in blue, female in pink',
        "Colore le nom des animaux et créatures selon leur sexe. Les nains gardent la couleur de leur métier.",
        "Colours animal and creature names by sex. Dwarves keep the colour of their job."),
    -- Graphismes
    lumieres = M('Lumières, jour et nuit', 'Lighting, day and night',
        "Torches, magma, nuit, pluie et brouillard éclairent la scène. D'après Dynamic Lighting de Luca Sammartino.",
        "Torches, magma, night, rain and fog light the scene. Based on Dynamic Lighting by Luca Sammartino."),
    meteo = M('Neige, givre et éclairs', 'Snow, frost and lightning',
        "Ajoute neige au sol, sol mouillé, givre, éclairs et autres effets de terrain.",
        "Adds snow on the ground, wet soil, frost, lightning and other terrain effects."),
    animations = M('Déplacements fluides et gestes de travail', 'Smooth movement and work gestures',
        "Les nains glissent d'une case à l'autre et on voit leurs outils en action.",
        "Dwarves glide from tile to tile and you see their tools at work."),
    -- Musique
    musique = M('Musique PGM', 'PGM music',
        "Choisissez ci-dessous quelles musiques entendre. Coupé, le jeu gère seul sa musique.",
        "Choose below which music to hear. When off, the game handles its own music."),
}

-- Réglages propres à un module, affichés sous lui : liste de { texte, coche?, aide?, agir() -> redémarrage?, erreur? }.
local function sans_mode_emploi(t) return L((t.fr:gsub('%s+%(Entrée[^)]*%)$', '')), (t.en:gsub('%s+%(Enter[^)]*%)$', ''))) end
SOUS = {
    ennemis = function()
        local E = reqscript('tradfr/modules/contenu/ennemis')
        local l = {}
        for _, t in ipairs(E.lignes_options()) do l[#l+1] = { texte = t, agir = function() E.suivant() end, aide = E.aide_niveau() } end
        return l
    end,
    lumieres = function()
        local Lum = reqscript('tradfr/modules/visuels/lumieres')
        local l = {}
        for _, x in ipairs(Lum.lignes_options()) do
            local t = sans_mode_emploi(x.texte)
            local coche = t.fr:match('^%[(.)%]')
            if coche then t = L(t.fr:sub(5), t.en:sub(5)); coche = coche == 'X' end
            l[#l+1] = { texte = t, coche = coche, agir = function()
                if not Lum.changer(x.lumieres) then return false, L('Réglage refusé par le plugin de lumières.', 'The lighting plugin refused this setting.') end
            end }
        end
        return l
    end,
    police = function()
        local P = reqscript('tradfr/modules/interface/police')
        local nom = P.actuelle()
        for _, c in ipairs(P.choix()) do if c.id == nom then nom = c.nom; break end end
        local t = type(nom) == 'table' and nom or L(nom, nom)
        return { { texte = L('Police choisie : ' .. t.fr, 'Chosen font: ' .. t.en), agir = function()
            local ok, msg = P.suivante()
            return ok, not ok and msg or nil
        end } }
    end,
    musique = function()
        local Mu = reqscript('tradfr/modules/musique/musique')
        local l = {}
        for _, c in ipairs(Mu.categories()) do
            local x = { texte = c.nom, coche = Mu.actif(c.id), agir = function() Mu.basculer(c.id) end }
            if c.id == 'joueur' then
                x.texte = L('Mes musiques (' .. c.nb .. ')', 'My music (' .. c.nb .. ')')
                x.aide = L('Déposez vos morceaux dans le dossier PGM - Ajouts/Musiques.', 'Put your tracks in the PGM - Ajouts/Musiques folder.')
            end
            l[#l+1] = x
        end
        return l
    end,
}

-- Lignes d'un onglet : { titre }, { id, coche, erreur }, { agir, retrait }, { relancer } ; textes en { fr, en }.
function lignes(onglet)
    local lignes, connus = {}, {}
    local defs = {}
    for _, def in ipairs(registre.tous()) do defs[def.id] = def end
    for id, def in pairs(defs) do if def.systeme or RETIRES[id] then connus[id] = true end end
    for _, def in ipairs(registre.tous()) do
        if def.systeme and registre.etat(def.id) == 'en_erreur' then
            lignes[#lignes+1] = { relancer = def.id, erreur = true, texte = def.nom,
                aide = L("Cette partie de PGM s'est arrêtée après une erreur. Entrée pour la relancer.", 'This part of PGM stopped after an error. Press Enter to restart it.') }
        end
    end
    for _, o in ipairs(ONGLETS) do for _, s in ipairs(o.sections) do for _, id in ipairs(s.modules) do connus[id] = true end end end
    local function module(id)
        local def, t = defs[id], TEXTES[id]
        local coche = reglages.module_actif(id)
        local x = { id = id, coche = coche, erreur = coche and registre.etat(id) == 'en_erreur' or nil,
                    texte = t and t.nom or def.nom, aide = t and t.aide or def.nom }
        if x.erreur then x.aide = L("Arrêté après une erreur. Décochez puis recochez pour réessayer.", 'Stopped after an error. Untick then tick again to retry.') end
        lignes[#lignes+1] = x
        if coche and SOUS[id] then
            local ok, l = pcall(SOUS[id])
            for _, y in ipairs(ok and l or {}) do y.retrait = true; y.aide = y.aide or x.aide; lignes[#lignes+1] = y end
        end
    end
    for _, o in ipairs(ONGLETS) do
        if o.id == onglet then
            for _, s in ipairs(o.sections) do
                local ids = {}
                for _, id in ipairs(s.modules) do if defs[id] then ids[#ids+1] = id end end
                if s.autres then for _, def in ipairs(registre.tous()) do if not connus[def.id] then ids[#ids+1] = def.id end end end
                if #ids > 0 then
                    lignes[#lignes+1] = { titre = true, texte = s.nom }
                    for _, id in ipairs(ids) do module(id) end
                end
            end
        end
    end
    return lignes
end
