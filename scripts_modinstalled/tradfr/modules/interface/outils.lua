--@module = true
-- TradFr — Outils de forteresse :
--  - au premier chargement de chaque forteresse, active les outils DFHack « on active et on oublie »
--    (aucun ne décide à la place du joueur) et coupe autolabor ; une seule fois par forteresse ;
--  - à chaque chargement, rend aux nains les objets et recettes que des mods (Vanilla Weapon Overhaul…)
--    leur ont retirés, et ajoute les recettes PGM au peuple joué.
-- Arrêt : rien n'est retiré (les outils activés et les listes réparées appartiennent à la sauvegarde).
-- La clé de sauvegarde « pgm/outils » est gardée telle quelle pour les forts existants.

local registre = reqscript('tradfr/socle/registre')

local CLE = 'pgm/outils'
-- Outils qui ne décident rien à la place du joueur (pas d'abattage, de coupe, de cultures ni de répartition des tâches).
OUTILS = {
    'dwarfvet',          -- soigne les animaux à l'hôpital
    'suspendmanager',    -- relance les chantiers bloqués
    'autoclothing',      -- commandes de vêtements de remplacement
    'tailor',            -- couture des vêtements manquants
    'seedwatch',         -- garde toujours des graines à planter
    'autonestbox',       -- volaille aux nichoirs
    'nestboxes',         -- protège les œufs fécondés
    'fix/wildlife',      -- animaux sauvages coincés sur la carte
    'cleanowned-nodump', -- les nains se débarrassent de leurs vieux habits
    'orders-sort',       -- ordres de travail rangés
    'prioritize',        -- tâches importantes faites en premier
    'logistics enable autoretrain', -- les petits d'animaux dressés restent dressés
}


-- « ban-cooking » (DFHack 53.18) plante quand un mod a une plante dont une récolte n'a pas de matière : la suite des aides de DFHack
-- n'est alors jamais lancée. On lui rend une matière vide à la place de rien ; les autres scripts ne voient aucune différence.
function reparer_cuisine()
    local vrai = dfhack.matinfo.decode
    if DECODE_POSE and vrai == DECODE_POSE then return end
    local VIDE = { material = { id = '', flags = {}, reaction_product = { id = {} } }, type = -1, index = -1 }
    DECODE_POSE = function(a, ...)
        local r = vrai(a, ...)
        if r == nil and select('#', ...) == 0 then
            local qui = debug.getinfo(2, 'S')
            if qui and qui.source:find('ban%-cooking%.lua') then return VIDE end
        end
        return r
    end
    dfhack.matinfo.decode = DECODE_POSE
end

function appliquer(silencieux)
    local ok_n = 0
    for _, cmd in ipairs(OUTILS) do
        local ok = pcall(dfhack.run_command_silent, 'control-panel', 'enable', cmd)
        if ok then ok_n = ok_n + 1 end
    end
    dfhack.persistent.saveSiteData(CLE, { fait = true })
    if not silencieux then print(('[TradFr] outils : %d outils actifs'):format(ok_n)) end
    return ok_n
end

-- Vanilla Weapon Overhaul supprime puis recrée ~100 objets (armes, munitions, vêtements, outils) sans les rendre aux nains :
-- la civilisation, figée à la création du monde, perd la pioche, l'arbalète, la brouette, les nichoirs...
-- On rend à chaque chargement ce que les entités des mods accordent aux nains (liste relevée le 29/11/2026).
RESSOURCES_NAINS = {
    ammo = { 'ITEM_AMMO_ARROWS', 'ITEM_AMMO_ARROWS_BROADHEAD', 'ITEM_AMMO_ARROWS_HAMMERHEAD', 'ITEM_AMMO_BLOWDARTS', 'ITEM_AMMO_BOLTS', 'ITEM_AMMO_BOLTS_BROADHEAD', 'ITEM_AMMO_BOLTS_HAMMERHEAD', 'ITEM_AMMO_HANDCANNON_SHELL_ZM5', 'ITEM_AMMO_HANDCANNON_SHRAPNEL_SHELL_ZM5', 'ITEM_AMMO_PELLETS_ZM5', 'ITEM_AMMO_THROWING_AXES_ZM5' },
    armor = { 'ITEM_ARMOR_CAPE', 'ITEM_ARMOR_COAT', 'ITEM_ARMOR_PLATE_DWARF_FFF', 'ITEM_ARMOR_TOGA', 'ITEM_ARMOR_TUNIC' },
    digger = { 'ITEM_WEAPON_PICK', 'ITEM_WEAPON_PICK_GREAT' },
    gloves = { 'ITEM_GLOVES_PLATE_DWARF_FFF' },
    helm = { 'ITEM_HELM_CAP_HORNED_FFF', 'ITEM_HELM_DWARF_PLATE_FFF', 'ITEM_HELM_HORNED_FFF', 'ITEM_HELM_MASK', 'ITEM_HELM_SCARF_HEAD', 'ITEM_HELM_TURBAN', 'ITEM_HELM_VEIL_FACE', 'ITEM_HELM_VEIL_HEAD', 'ITEM_HELM_WINGED_FFF' },
    pants = { 'ITEM_PANTS_BRAIES', 'ITEM_PANTS_SKIRT', 'ITEM_PANTS_SKIRT_LONG', 'ITEM_PANTS_SKIRT_SHORT', 'ITEM_PANTS_THONG' },
    permitted_building = { 'BLAST_FURNACE_FFF', 'RUNECRAFTER_FFF' },
    permitted_reaction = { 'ACACIA_BARK_DYE', 'ALDER_BARK_DYE', 'ALDER_CONE_DYE', 'ALMOND_SHELL_DYE', 'APPLE_BARK_DYE', 'APPLE_LEAF_DYE', 'APRICOT_BARK_DYE', 'ASH_BARK_DYE', 'AVOCADO_SKIN_DYE', 'BANANA_LEAF_DYE', 'BANANA_PEEL_DYE', 'BAYBERRY_BERRY_DYE', 'BAYBERRY_LEAF_DYE', 'BILBERRY_FRUIT_DYE', 'BIRCH_BARK_DYE', 'BLACKBERRY_FRUIT_DYE', 'BLUEBERRY_FRUIT_DYE', 'BURNREMAINS_SPL', 'CABBAGE_LEAF_DYE', 'CHERRY_BARK_DYE', 'CHERRY_LEAF_DYE', 'CHESTNUT_BARK_DYE', 'CHESTNUT_HULL_DYE', 'CHESTNUT_LEAF_DYE', 'COFFEE_BEAN_DYE', 'CRANBERRY_FRUIT_DYE', 'EGGPLANT_FRUIT_DYE', 'EXTRACT_WATER_FROM_BOOZE_FFF', 'GINKGO_LEAF_DYE', 'GRAPE_FRUIT_DYE', 'GUAVA_BARK_DYE', 'GUAVA_LEAF_DYE', 'HAZEL_BARK_DYE', 'HAZEL_LEAF_DYE', 'LARCH_BARK_DYE', 'MAHOGANY_BARK_DYE', 'MAKE_BONEFLUX_FFF', 'MAKE_DWARFSTEEL_FFF', 'MAKE_ORIHALCUM_FFF', 'MAKE_THATCH_FFF', 'MAKE_TITANSTEEL_FFF', 'MAKE_WOOD_STATUE_SPL', 'MANGROVE_BARK_DYE', 'MANGROVE_LEAF_DYE', 'MAPLE_BARK_DYE', 'OAK_BARK_DYE', 'OLIVE_BARK_DYE', 'OLIVE_LEAF_DYE', 'ONION_SKIN_DYE', 'PEACH_BARK_DYE', 'PEANUT_SHELL_DYE', 'PEAR_BARK_DYE', 'PEAR_LEAF_DYE', 'PERSIMMON_FRUIT_DYE', 'PINEAPPLE_LEAF_DYE', 'PINE_BARK_DYE', 'PLUM_BARK_DYE', 'POMEGRANATE_BARK_DYE', 'POMEGRANATE_LEAF_DYE', 'POMEGRANATE_RIND_DYE', 'POTATO_SKIN_DYE', 'PURIFY_MITHRIL_FFF', 'RADISH_ROOT_DYE', 'RASPBERRY_FRUIT_DYE', 'RED_SPINACH_LEAF_DYE', 'RHUBARB_LEAF_DYE', 'RICE_HUSK_DYE', 'RUNEFORGE_2H_SWORD_FFF', 'RUNEFORGE_AXE_FFF', 'RUNEFORGE_DAGGER_FFF', 'RUNEFORGE_FLAIL_FFF', 'RUNEFORGE_GREATAXE_FFF', 'RUNEFORGE_HALBERD_FFF', 'RUNEFORGE_LONGSWORD_FFF', 'RUNEFORGE_MACE_FFF', 'RUNEFORGE_MAUL_FFF', 'RUNEFORGE_MORNINGSTAR_FFF', 'RUNEFORGE_PICK_FFF', 'RUNEFORGE_PIKE_FFF', 'RUNEFORGE_SCIMITAR_FFF', 'RUNEFORGE_SPEAR_FFF', 'RUNEFORGE_SWORD_SHORT_FFF', 'RUNEFORGE_WARHAMMER_FFF', 'SORGHUM_LEAF_DYE', 'SPINACH_LEAF_DYE', 'STONEBED', 'STONEGRIND_SPL', 'STONEHAMMER', 'STONEMACE', 'SWEET_POTATO_SKIN_DYE', 'TEA_LEAF_DYE', 'TOMATO_SKIN_DYE', 'TURNIP_SKIN_DYE', 'WATERMELON_FRUIT_DYE', 'WILD_CARROT_ROOT_DYE', 'WILLOW_BARK_DYE', 'WILLOW_LEAF_DYE', 'WOODMECH_SPL' },
    shoes = { 'ITEM_SHOES_BOOTS', 'ITEM_SHOES_CHAUSSE', 'ITEM_SHOES_PLATE_BOOTS_FFF', 'ITEM_SHOES_SANDAL' },
    tool = { 'ITEM_TOOL_ALTAR', 'ITEM_TOOL_BOOKCASE', 'ITEM_TOOL_BOOK_BINDING', 'ITEM_TOOL_DIE', 'ITEM_TOOL_DISPLAY_CASE', 'ITEM_TOOL_HIVE', 'ITEM_TOOL_JUG', 'ITEM_TOOL_LARGE_POT', 'ITEM_TOOL_MINECART', 'ITEM_TOOL_NEST_BOX', 'ITEM_TOOL_PEDESTAL', 'ITEM_TOOL_QUIRE', 'ITEM_TOOL_SCROLL', 'ITEM_TOOL_SCROLL_ROLLERS', 'ITEM_TOOL_STEPLADDER', 'ITEM_TOOL_WHEELBARROW' },
    toy = { 'ITEM_TOY_BALL_FFF', 'ITEM_TOY_CROSSBOW_SPL', 'ITEM_TOY_DOLL_DWARF_FFF', 'ITEM_TOY_DOLL_GOBLIN_FFF', 'ITEM_TOY_DRAGON_FFF', 'ITEM_TOY_HOOP_SPL', 'ITEM_TOY_SOLDIER_SPL' },
    weapon = { 'ITEM_WEAPON_AXE_BATTLE', 'ITEM_WEAPON_AXE_GREAT', 'ITEM_WEAPON_AXE_TRAINING', 'ITEM_WEAPON_BLOWGUN', 'ITEM_WEAPON_BLUNDERBUSS_ZM5', 'ITEM_WEAPON_BOW', 'ITEM_WEAPON_CROSSBOW', 'ITEM_WEAPON_DAGGER_LARGE', 'ITEM_WEAPON_FLAIL', 'ITEM_WEAPON_HALBERD', 'ITEM_WEAPON_HAMMER_TRAINING', 'ITEM_WEAPON_HAMMER_WAR', 'ITEM_WEAPON_HANDCANNON_ZM5', 'ITEM_WEAPON_HEAVY_CROSSBOW_SPL', 'ITEM_WEAPON_MACE', 'ITEM_WEAPON_MACE_TRAINING', 'ITEM_WEAPON_MAUL', 'ITEM_WEAPON_MORNINGSTAR', 'ITEM_WEAPON_PIKE', 'ITEM_WEAPON_SCIMITAR', 'ITEM_WEAPON_SCOURGE', 'ITEM_WEAPON_SPEAR', 'ITEM_WEAPON_SPEAR_TRAINING', 'ITEM_WEAPON_SWORD_2H', 'ITEM_WEAPON_SWORD_LONG', 'ITEM_WEAPON_SWORD_SHORT', 'ITEM_WEAPON_SWORD_SHORT_TRAINING', 'ITEM_WEAPON_THROWING_AXE_ZM5', 'ITEM_WEAPON_WHIP' },
}
local VECTEURS = { -- catégorie -> champ de civ.resources, liste des définitions
    weapon = { 'weapon_type', 'weapons' }, digger = { 'digger_type', 'weapons' }, ammo = { 'ammo_type', 'ammo' },
    armor = { 'armor_type', 'armor' }, helm = { 'helm_type', 'helms' }, pants = { 'pants_type', 'pants' },
    shoes = { 'shoes_type', 'shoes' }, gloves = { 'gloves_type', 'gloves' }, shield = { 'shield_type', 'shields' },
    trapcomp = { 'trapcomp_type', 'trapcomps' }, tool = { 'tool_type', 'tools' }, toy = { 'toy_type', 'toys' },
}
function assurer_outils(civ)
    civ = civ or df.historical_entity.find(df.global.plotinfo.civ_id)
    if not civ or civ.entity_raw.code ~= 'MOUNTAIN' then return 0 end   -- nains du jeu de base seulement
    -- outils de creusement : seulement des armes de minage (VWO décale les numéros : la pioche devenait une choppa)
    do
        local W, dig = df.global.world.raws.itemdefs.weapons, civ.resources.digger_type
        for i = #dig - 1, 0, -1 do
            local d = dfhack.items.getSubtypeDef(df.item_type.WEAPON, dig[i])
            if not d or d.skill_melee ~= df.job_skill.MINING then dig:erase(i) end
        end
    end
    local I, ajoutes = df.global.world.raws.itemdefs, 0
    for cat, ids in pairs(RESSOURCES_NAINS) do
        local v = VECTEURS[cat]
        if v then
        local liste, defs = civ.resources[v[1]], I[v[2]]
        local deja = {}
        for _, i in ipairs(liste) do deja[i] = true end
        for _, id in ipairs(ids) do
            for _, d in ipairs(defs) do
                if d.id == id and not deja[d.subtype] then liste:insert('#', d.subtype); deja[d.subtype] = true; ajoutes = ajoutes + 1 end
            end
        end
        end
    end
    -- réactions et ateliers (atelier de runes de FFF, teintures...) : liste de l'entité, partagée par ses civilisations
    pcall(function()
        local w = civ.entity_raw.workshops
        local function rendre(ids, vstr, vid, chercher)
            local deja = {}
            for _, s in ipairs(vstr) do deja[s.value or s] = true end
            for _, id in ipairs(ids or {}) do
                if not deja[id] then
                    local n = chercher(id)
                    if n then vstr:insert('#', { new = true, value = id }); vid:insert('#', n); ajoutes = ajoutes + 1 end
                end
            end
        end
        rendre(RESSOURCES_NAINS.permitted_reaction, w.permitted_reaction_str, w.permitted_reaction_id, function(id)
            for i, r in ipairs(df.global.world.raws.reactions.reactions) do if r.code == id then return i end end end)
        -- doublons d'ateliers (même atelier autorisé deux fois : il apparaît deux fois dans le menu) : on n'en garde qu'un
        local function dedoublonner(vstr, vid)
            local vu = {}
            for i = #vid - 1, 0, -1 do
                if vu[vid[i]] then vid:erase(i); if i < #vstr then vstr:erase(i) end else vu[vid[i]] = true end
            end
        end
        dedoublonner(w.permitted_building_str, w.permitted_building_id)
        rendre(RESSOURCES_NAINS.permitted_building, w.permitted_building_str, w.permitted_building_id, function(id)
            for _, b in ipairs(df.global.world.raws.buildings.all) do if b.code == id then return b.id end end end)
    end)
    if ajoutes > 0 then print(('[TradFr] outils : %d objet(s) rendu(s) fabricable(s) (armes, outils, vêtements retirés par un mod)'):format(ajoutes)) end
    return ajoutes
end

-- Recettes partagées par tous les peuples jouables : celles de PGM (PGM_…, lanterne) et du mod Grind Bones (NT_…).
-- Ajoutées au peuple que l'on joue, quel qu'il soit (nains, elfes, orques de mods…), à chaque chargement.
local PREFIXES_RECETTES = { 'PGM_', 'NT_', 'MAKE_LANTERNE_PGM', 'DFL_' }
function assurer_recettes()
    local civ = df.historical_entity.find(df.global.plotinfo.civ_id)
    if not civ then return 0 end
    local w = civ.entity_raw.workshops
    local deja, n = {}, 0
    for _, s in ipairs(w.permitted_reaction_str) do deja[s.value or s] = true end
    for i, r in ipairs(df.global.world.raws.reactions.reactions) do
        local ok = false
        for _, pre in ipairs(PREFIXES_RECETTES) do if r.code:sub(1, #pre) == pre then ok = true; break end end
        if r.code:find('FUNGLING') or (r.code:find('^EXTRACT_') and r.code:find('_SEEDS$')) then ok = true end   -- Cave Tree Farming (Full)
        if ok and not deja[r.code] then
            w.permitted_reaction_str:insert('#', { new = true, value = r.code }); w.permitted_reaction_id:insert('#', i)
            deja[r.code] = true; n = n + 1
        end
    end
    if n > 0 then print(('[TradFr] outils : %d recette(s) PGM ajoutée(s) à ce peuple'):format(n)) end
    return n
end
-- Torches et lustres : déclarés pour les nains seulement ; on les donne au peuple joué (elfes, orques de mods…).
function assurer_lampes()
    local civ = df.historical_entity.find(df.global.plotinfo.civ_id)
    if not civ then return 0 end
    local w, deja, n = civ.entity_raw.workshops, {}, 0
    for _, id in ipairs(w.permitted_building_id) do deja[id] = true end
    for _, b in ipairs(df.global.world.raws.buildings.all) do
        if b.code:sub(1, 4) == 'DFL_' and not deja[b.id] then
            w.permitted_building_str:insert('#', { new = true, value = b.code }); w.permitted_building_id:insert('#', b.id)
            deja[b.id] = true; n = n + 1
        end
    end
    return n
end
function au_chargement()
    if not dfhack.world.isFortressMode() then return end
    pcall(assurer_outils)   -- à chaque chargement : sans effet si déjà là
    pcall(assurer_recettes)
    pcall(assurer_lampes)
    local etat = dfhack.persistent.getSiteData(CLE, {}) or {}
    if etat.fait and not etat.ancienne then return end   -- « ancienne » = marquée par la v1 sans rien activer
    -- v2 : une fois par forteresse, nouvelle ou déjà commencée.
    -- autolabor est coupé : il redistribue les métiers tout seul et écrase les équipes (outils lâchés, mineurs bloqués).
    pcall(dfhack.run_command_silent, 'disable', 'autolabor')
    local ok, err = pcall(appliquer, true)
    if not ok then dfhack.printerr('[TradFr] outils : ' .. tostring(err)) end
end

-- VWO recrée ~100 objets : leurs numéros changent, et les listes d'objets des civilisations, figées à la création
-- du monde, pointent vers les mauvais objets (une choppa au lieu de la pioche...). On les reconstruit pour chaque
-- civilisation à partir des noms de son entité (toujours justes), plus nos ajouts pour les nains.
local PAIRES = { digger = 'digger', weapon = 'weapon', armor = 'armor', ammo = 'ammo', helm = 'helm', gloves = 'gloves',
                 shoes = 'shoes', pants = 'pants', shield = 'shield', trapcomp = 'trapcomp', toy = 'toy', tool = 'tool' }
function reparer_ressources(civ)
    local eq, res, I, change = civ.entity_raw.equipment, civ.resources, df.global.world.raws.itemdefs, 0
    for cat in pairs(PAIRES) do
        local v = VECTEURS[cat]
        local voulu, ordre = {}, {}
        local function prendre(n) if n and n >= 0 and not voulu[n] then voulu[n] = true; ordre[#ordre + 1] = n end end
        for _, n in ipairs(eq[cat .. '_id']) do prendre(n) end
        if civ.entity_raw.code == 'MOUNTAIN' and RESSOURCES_NAINS[cat] then
            for _, id in ipairs(RESSOURCES_NAINS[cat]) do
                for _, d in ipairs(I[v[2]]) do if d.id == id then prendre(d.subtype) end end
            end
        end
        if cat == 'digger' then   -- outils de minage : seulement des armes de minage
            for i = #ordre, 1, -1 do
                local d = dfhack.items.getSubtypeDef(df.item_type.WEAPON, ordre[i])
                if not d or d.skill_melee ~= df.job_skill.MINING then voulu[ordre[i]] = nil; table.remove(ordre, i) end
            end
        end
        if #ordre > 0 then   -- une entité sans rien dans cette catégorie : on n'y touche pas
            local liste = res[v[1]]
            local actuel = {}
            for _, n in ipairs(liste) do actuel[#actuel + 1] = n end
            local pareil = #actuel == #ordre
            if pareil then local vu = {} for _, n in ipairs(actuel) do vu[n] = true end for _, n in ipairs(ordre) do if not vu[n] then pareil = false end end end
            if not pareil then
                liste:resize(0)
                for _, n in ipairs(ordre) do liste:insert('#', n) end
                change = change + 1
            end
        end
    end
    return change
end

-- avant l'embarquement : toutes les civilisations du monde (l'écran de préparation lit leurs listes)
function reparer_civs_naines(bavard)
    local n, c = 0, 0
    for _, e in ipairs(df.global.world.entities.all) do
        if e.type == df.historical_entity_type.Civilization then
            local ok, a = pcall(reparer_ressources, e); if ok and a > 0 then c = c + 1 end
            if e.entity_raw.code == 'MOUNTAIN' then local ok2, b = pcall(assurer_outils, e); if ok2 then n = n + b end end
        end
    end
    if bavard or c > 0 then print(('[TradFr] outils : listes d\'objets réparées pour %d civilisation(s)'):format(c)) end
    return c
end


registre.enregistrer({
    id = 'outils', volet = 'interface',
    nom = { fr = 'Outils DFHack et objets rendus aux nains', en = 'DFHack tools and restored dwarf items' },
    demarrer = function()
        pcall(reparer_cuisine)
        if dfhack.isWorldLoaded() then pcall(reparer_civs_naines) end
        if dfhack.isMapLoaded() then au_chargement() end
    end,
    arreter = function() end,
    evenement = function(code)
        if code == SC_WORLD_LOADED then pcall(reparer_civs_naines)
        elseif code == SC_MAP_LOADED then au_chargement() end
    end,
})
