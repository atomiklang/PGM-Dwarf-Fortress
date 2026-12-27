--@module = true
-- TradFr — préparation du voyage : ce que l'écran du jeu propose (objets, bêtes), lu, changé et enregistré. Aucun dessin.

local gui = require('gui')
local json = require('json')
local L = reqscript('tradfr/modules/interface/embarquement-logique')
local dessins = reqscript('tradfr/socle/dessins')

local CAT = df.entity_sell_category
local DOSSIER = dfhack.getDFPath() .. '/dfhack-config/pgm-preparation'

local RG = reqscript('tradfr/socle/reglages')
function anglais() return RG.langue() ~= 'fr' end
function T(fr, en) return dfhack.utf2df(anglais() and en or fr) end

local NOMS_CAT = {   -- catégories du jeu, en français
    Leather = 'Cuir', ClothPlant = 'Tissu végétal', ClothSilk = 'Soie', Crafts = 'Artisanat', Wood = 'Bois',
    MetalBars = 'Lingots', SmallCutGems = 'Petites gemmes', LargeCutGems = 'Grosses gemmes', StoneBlocks = 'Blocs',
    Seeds = 'Graines', Anvils = 'Enclumes', Weapons = 'Armes', TrainingWeapons = "Armes d'entraînement",
    Ammo = 'Munitions', TrapComponents = 'Pièges', DiggingImplements = 'Outils de minage', Bodywear = 'Habits',
    Headwear = 'Couvre-chefs', Handwear = 'Gants', Footwear = 'Chaussures', Legwear = 'Jambières', Shields = 'Boucliers',
    Toys = 'Jouets', Instruments = 'Instruments', Drinks = 'Boissons', Cheese = 'Fromage', Powders = 'Poudres',
    Extracts = 'Extraits', Meat = 'Viande', Fish = 'Poisson', Plants = 'Plantes', GardenVegetables = 'Légumes',
    Stone = 'Pierre', Cages = 'Cages', BagsLeather = 'Sacs en cuir', BagsPlant = 'Sacs en tissu', BagsSilk = 'Sacs en soie',
    ThreadPlant = 'Fil végétal', ThreadSilk = 'Fil de soie', RopesPlant = 'Cordes', RopesSilk = 'Cordes de soie',
    Barrels = 'Tonneaux', FlasksWaterskins = 'Gourdes', Quivers = 'Carquois', Backpacks = 'Sacs à dos', Sand = 'Sable',
    Glass = 'Verre', Miscellaneous = 'Divers', Buckets = 'Seaux', Splints = 'Attelles', Crutches = 'Béquilles',
    Eggs = 'Œufs', BagsYarn = 'Sacs en laine', RopesYarn = 'Cordes en laine', ClothYarn = 'Tissu de laine',
    ThreadYarn = 'Fil de laine', Tools = 'Outils', Clay = 'Argile', Parchment = 'Parchemin', CupsMugsGoblets = 'Gobelets',
}
local NOMS_CAT_EN = {
    BagsLeather = 'Bags (Leather)', BagsPlant = 'Bags (Plant)', BagsSilk = 'Bags (Silk)', BagsYarn = 'Bags (Yarn)',
    ClothPlant = 'Cloth (Plant)', ClothSilk = 'Cloth (Silk)', ClothYarn = 'Cloth (Yarn)',
    RopesPlant = 'Ropes (Plant)', RopesSilk = 'Ropes (Silk)', RopesYarn = 'Ropes (Yarn)',
    ThreadPlant = 'Thread (Plant)', ThreadSilk = 'Thread (Silk)', ThreadYarn = 'Thread (Yarn)',
    CupsMugsGoblets = 'Cups, Mugs, Goblets', FlasksWaterskins = 'Flasks and Waterskins',
}
function nom_cat(c)
    local n = CAT[c] or tostring(c)
    local lisible = NOMS_CAT_EN[n] or n:gsub('(%l)(%u)', '%1 %2')
    return anglais() and lisible or dfhack.utf2df(NOMS_CAT[n] or lisible)
end

-- types qu'on sait créer sans contenant (les boissons, viandes, plantes... passent par le menu du jeu)
local CREABLES = {}
for _, t in ipairs({ 'WEAPON', 'ARMOR', 'HELM', 'SHOES', 'GLOVES', 'PANTS', 'SHIELD', 'AMMO', 'TRAPCOMP', 'TOOL', 'TOY',
                     'INSTRUMENT', 'ANVIL', 'BAR', 'BLOCKS', 'WOOD', 'CLOTH', 'THREAD', 'SMALLGEM', 'ROUGH', 'BOULDER',
                     'BOX', 'BARREL', 'BUCKET', 'BIN', 'FLASK', 'BACKPACK', 'QUIVER', 'CAGE', 'CHAIN', 'SPLINT',
                     'CRUTCH', 'GOBLET', 'SEEDS', 'SHEET', 'BAG' }) do
    if df.item_type[t] then CREABLES[df.item_type[t]] = true end
end

function ecran()
    local v = dfhack.gui.getDFViewscreen(true)
    return df.viewscreen_setupdwarfgamest:is_instance(v) and v or nil
end

-- ---------- objets ----------
local function nom_objet(t, sub, mt, mi)
    local mat = ''
    pcall(function() mat = dfhack.matinfo.decode(mt, mi):toString() end)
    local base = ''
    local d = sub >= 0 and dfhack.items.getSubtypeDef(t, sub)
    if d then base = d.name else base = string.lower(df.item_type[t] or '?') end
    return (mat ~= '' and (mat .. ' ') or '') .. base
end
local function cle(t, sub, mt, mi) return table.concat({ t, sub, mt, mi }, ':') end
local function meme(it, t, sub, mt, mi)
    return it:getType() == t and it:getSubtype() == sub and it:getMaterial() == mt and it:getMaterialIndex() == mi
end
local function trouver_choisi(v, c, t, sub, mt, mi)
    for i, it in ipairs(v.s_item[c]) do if meme(it, t, sub, mt, mi) then return it, i end end
end
local SANS_MATIERE = { FISH = true, FISH_RAW = true, EGG = true, PET = true, VERMIN = true }   -- ils portent une bête
local function creer(t, sub, mt, mi)
    local classe = df['item_' .. string.lower(df.item_type[t]) .. 'st']
    if not classe then return nil end
    local it = classe:new()
    local ok = pcall(function()
        if sub >= 0 then it.subtype = dfhack.items.getSubtypeDef(t, sub) or sub end
        if SANS_MATIERE[df.item_type[t]] then it.race, it.caste = mt, mi else it.mat_type, it.mat_index = mt, mi end
        it:setStackSize(1)
    end)
    if not ok then it:delete(); return nil end
    return it
end
local PRIX = {}
function prix_unitaire(e)
    local k = e.c .. ':' .. cle(e.t, e.sub, e.mt, e.mi)
    if PRIX[k] then return PRIX[k] end
    local p
    local it = creer(e.t, e.sub, e.mt, e.mi)
    if it then pcall(function() p = dfhack.items.getValue(it) end); it:delete() end
    local v = not p and ecran()
    local deja = v and trouver_choisi(v, e.c, e.t, e.sub, e.mt, e.mi)
    if deja then pcall(function() p = math.floor(dfhack.items.getValue(deja) / math.max(1, deja:getStackSize()) + .5) end) end
    PRIX[k] = p or 0
    return PRIX[k]
end

local function dictionnaire_noms()
    if anglais() then return {} end
    local ok, moteur = pcall(reqscript, 'tradfr/traduction/moteur')
    return ok and moteur.dico or {}
end

local NON_FABRIQUES = { MEAT = true, FISH = true, FISH_RAW = true, CHEESE = true, PLANT = true, PLANT_GROWTH = true,
    DRINK = true, POWDER_MISC = true, LIQUID_MISC = true, GLOB = true, SEEDS = true, EGG = true, REMAINS = true,
    CORPSE = true, CORPSEPIECE = true, VERMIN = true, PET = true, FOOD = true, BAR = true, BOULDER = true, ROUGH = true,
    SMALLGEM = true, WOOD = true, THREAD = true, CLOTH = true, SKIN_TANNED = true, BLOCKS = true }
-- Morceaux de bêtes et matières absents du dictionnaire, ou mal rendus par lui.
local MOTS = { ['meat'] = 'viande', ['tripe'] = 'tripes', ['sweetbread'] = 'ris', ['eye'] = 'oeil', ['brain'] = 'cervelle', ['lung'] = 'poumon', ['heart'] = 'coeur', ['liver'] = 'foie',
    ['intestines'] = 'intestins', ['intestine'] = 'intestins', ['spleen'] = 'rate', ['kidney'] = 'rognons', ['gizzard'] = 'gésier', ['fat'] = 'graisse', ['tallow'] = 'suif', ['paste'] = 'pâte', ['leather'] = 'cuir',
    ['silk'] = 'soie', ['wool'] = 'laine', ['fur'] = 'fourrure', ['hair'] = 'poil', ['egg'] = 'oeuf', ['eggs'] = 'oeufs', ['venom'] = 'venin', ['extract'] = 'extrait', ['milk'] = 'lait', ['cheese'] = 'fromage', ['blood'] = 'sang', ['tongue'] = 'langue' }
-- Pluriels que le dictionnaire ne connaît qu'au singulier.
local PLURIELS = { ['capers'] = 'câpres', ['muskmelons'] = 'melons', ['cucumbers'] = 'concombres', ['passion fruits'] = 'fruits de la passion' }
function pluriel(fr)   -- « fleur de lin » -> « fleurs de lin », « gousse » -> « gousses »
    local mot, reste = fr:match('^(%S+)(.*)$')
    if not mot or mot:find('[sxz]$') then return fr end
    return mot .. (mot:find('[ae]u$') and 'x' or 's') .. reste
end
-- « broad bean pods » -> « gousses de fève » : le dictionnaire ne connaît que le singulier, donné par la plante
local function recolte(x, dico)
    local ok, info = pcall(dfhack.matinfo.decode, x.mt, x.mi)
    for _, g in ipairs(ok and info and info.plant and info.plant.growths or {}) do
        if (g.name_plural == x.nom_brut or g.name == x.nom_brut) and dico[g.name] then return pluriel(dico[g.name]) end
    end
end
function de(s) return (s:match('^[aeiouyhAEIOUYH\x82\x83\x85\x88\x8a]') and "d'" or 'de ') .. s end   -- « d'alpaga », « de vache » (lettres du jeu)
-- « aardvark leather », bête « aardvark » -> « cuir d'oryctérope » ; nil si un mot est inconnu
function morceau(brut, bete, dico)
    if not dico[bete] then return nil end
    local quoi = brut:gsub('^prepared ', ''):gsub('^chopped ', '')
    if quoi:sub(1, #bete + 1) ~= bete .. ' ' then return nil end
    quoi = quoi:sub(#bete + 2)
    local mot = MOTS[quoi] and dfhack.utf2df(MOTS[quoi]) or dico[quoi]
    return mot and mot .. ' ' .. de(dico[bete])
end
local function matiere(x, dico)
    local ok, info = pcall(dfhack.matinfo.decode, x.mt, x.mi)
    if not ok or not info then return nil end
    local brut = info:toString():gsub('%s*%[.-%]', '')
    if info.plant and info.plant.name:find('^ash') and next(dico) then return dfhack.utf2df('bois de frêne'), info end   -- le dictionnaire ne connaît que la cendre
    if dico[brut] then return dico[brut], info end
    if info.creature then return morceau(brut, info.creature.name[0], dico), info end
    if info.plant then return dico[info.plant.name], info end
    return brut, info   -- pierres et gemmes : le même mot dans les deux langues (anhydrite, bauxite)
end
-- Matières brutes : « rondins de… », « blocs de… ». Les autres (boissons, plantes...) ont leur nom à elles.
local BRUTS = { BLOCKS = 'blocs', BAR = 'lingots', CLOTH = 'tissu', THREAD = 'fil', BOULDER = '', ROUGH = '', SMALLGEM = '', SKIN_TANNED = '', MEAT = '', GLOB = '' }
local function composer_nom(x, dico)
    local d = x.sub >= 0 and dfhack.items.getSubtypeDef(x.t, x.sub)
    local typ = df.item_type[x.t] or ''
    if next(dico) == nil then return nil end   -- en anglais, le nom du jeu
    if SANS_MATIERE[typ] then
        local r = df.creature_raw.find(x.mt)
        local n = r and dico[r.name[0]]
        if not n then return nil end
        if typ == 'EGG' then return 'oeufs ' .. de(n) end
        local k = #r.caste > 1 and x.mi >= 0 and x.mi < #r.caste and r.caste[x.mi]   -- le jeu propose le mâle et la femelle à part
        return n .. (k and (k.sex == 0 and ' \12' or k.sex == 1 and ' \11') or '')
    end
    local mat, info = matiere(x, dico)
    if not mat then return nil end
    if typ == 'WOOD' then return mat:find('^bois') and mat:gsub('^bois', 'rondins', 1) or 'rondins ' .. de(mat) end
    if BRUTS[typ] == '' then return typ ~= 'MEAT' and mat or nil end
    if BRUTS[typ] then return BRUTS[typ] .. ' ' .. de(mat) end
    if not d and NON_FABRIQUES[typ] then return nil end
    local base = dico[d and d.name or typ:lower():gsub('_', ' ')]
    if typ == 'INSTRUMENT' and d then base = base or d.name end   -- noms inventés par le monde : « abeco en albâtre »
    if typ == 'CHAIN' and not (info.inorganic) then base = 'corde' end   -- le jeu dit « rope » quand ce n'est pas du métal
    return base and base .. ' en ' .. mat:gsub('^de ', ''):gsub("^d'", '')   -- le dictionnaire dit « de mélèze »
end

-- Le nom que le jeu donne à un petit lot (« casques dodus »), traduit.
local function traduire(n)
    if anglais() then return n end
    local ok, m = pcall(reqscript, 'tradfr/traduction/moteur')
    if not ok then return n end
    local ok2, fr = pcall(m.traduire, n)
    return ok2 and type(fr) == 'string' and fr ~= '' and fr or n
end
local function nom_du_jeu(it) return (dfhack.items.getDescription(it, 0, false):gsub('%s*%[%d+%]%s*$', '')) end
local function nommer(x, dico)
    x.nom_brut = nom_objet(x.t, x.sub, x.mt, x.mi)
    local typ = df.item_type[x.t]
    local propre = not SANS_MATIERE[typ] and not BRUTS[typ] and typ ~= 'WOOD'
    local n = propre and dico[x.nom_brut] or composer_nom(x, dico)
    if n then return n end
    local it = creer(x.t, x.sub, x.mt, x.mi)
    if not it then return x.nom_brut end
    local ok, d = pcall(function() if NON_FABRIQUES[df.item_type[x.t]] then it:setStackSize(5) end return nom_du_jeu(it) end)
    it:delete()
    if ok and d ~= '' then x.nom_brut = d:gsub(',? [\11\12]$', '') end
    if next(dico) and PLURIELS[x.nom_brut] then return dfhack.utf2df(PLURIELS[x.nom_brut]) end
    if next(dico) and typ == 'PLANT_GROWTH' then
        local ok2, r = pcall(recolte, x, dico)
        if ok2 and r then return r end
    end
    if next(dico) then   -- viandes, pâtes, extraits : « foie d'alpaga »
        local ok2, info = pcall(dfhack.matinfo.decode, x.mt, x.mi)
        local m = ok2 and info and info.creature and morceau(x.nom_brut, info.creature.name[0], dico)
        if m then return m end
    end
    return traduire(x.nom_brut)
end
local SANS_ACCENT = { [0x82] = 'e', [0x8a] = 'e', [0x88] = 'e', [0x89] = 'e', [0x90] = 'e', [0x83] = 'a', [0x85] = 'a', [0x84] = 'a', [0xa0] = 'a', [0x8c] = 'i', [0x8b] = 'i', [0xa1] = 'i',
    [0x93] = 'o', [0x94] = 'o', [0xa2] = 'o', [0x96] = 'u', [0x97] = 'u', [0x81] = 'u', [0xa3] = 'u', [0x87] = 'c', [0x80] = 'c' }
function simplifier(s) return (s:lower():gsub('[\128-\255]', function(c) return SANS_ACCENT[c:byte()] end)) end   -- pour trier et chercher

-- Ce qu'est l'objet, pour les familles et les conseils.
local function decrire(x)
    local d = x.sub >= 0 and dfhack.items.getSubtypeDef(x.t, x.sub) or nil
    x.sorte, x.cat = d and d.id or '', CAT[x.c] or ''
    if df.item_type[x.t] == 'WEAPON' and d then
        local s = d.skill_melee
        if s == df.job_skill.MINING then x.cat = 'DiggingImplements' elseif x.cat == 'DiggingImplements' then x.cat = 'Weapons' end
        x.hache = s == df.job_skill.AXE and x.cat == 'Weapons'
    end
    local ok, m = pcall(dfhack.matinfo.decode, x.mt, x.mi)
    if ok and m and not SANS_MATIERE[df.item_type[x.t]] then
        if m.plant then x.plante, x.souterraine, x.arbre = m.plant.id, m.plant.flags.BIOME_SUBTERRANEAN_WATER, m.plant.flags.TREE end
        if m.material and m.plant then x.crue = m.material.flags.EDIBLE_RAW end
    end
    x.famille, x.icone = L.famille(x.cat, x.sorte), L.icone(x.cat, x.sorte)
    x.dessin = function() return dessins.objet(x.t, x.sub, x.mt, x.mi) end
    x.prix = function() return prix_unitaire(x) end
end
-- Tout ce que l'écran propose, trié par nom, avec la quantité déjà choisie. Long (plusieurs milliers d'objets) : à garder.
function catalogue(v)
    local out, dico = {}, dictionnaire_noms()
    for c = 0, #v.etl.list - 1 do
        for _, e in ipairs(v.etl.list[c]) do
            local x = { c = c, native = e, t = e.item_type, sub = e.item_subtype, mt = e.mattype, mi = e.matindex }
            x.nom = nommer(x, dico):gsub('^graines de plant d', 'graines d'); decrire(x)   -- « graines de bouleau »
            x.tri = simplifier(x.nom)
            out[#out + 1] = x
        end
    end
    table.sort(out, function(a, b) return a.tri < b.tri end)
    compter(v, out)
    return out
end
-- Quantités choisies ; renvoie ce que le chariot contient (y compris un objet que la liste ne propose pas).
function compter(v, liste)
    local par_cle, chariot = {}, {}
    for _, x in ipairs(liste) do x.qte = 0; par_cle[x.c .. ':' .. cle(x.t, x.sub, x.mt, x.mi)] = x end
    for c = 0, #v.s_item - 1 do for _, it in ipairs(v.s_item[c]) do
        local x = { c = c, t = it:getType(), sub = it:getSubtype(), mt = it:getMaterial(), mi = it:getMaterialIndex() }
        local deja = par_cle[c .. ':' .. cle(x.t, x.sub, x.mt, x.mi)]
        if not deja then x.nom_brut = nom_du_jeu(it); x.nom = traduire(x.nom_brut); decrire(x) end
        x = deja or x
        x.qte = it:getStackSize()
        chariot[#chariot + 1] = x
    end end
    return chariot
end

-- ---------- clics rejoués sur l'écran du jeu ----------
rejoue = false   -- vrai pendant qu'on fait dessiner le jeu : notre écran ne se dessine pas
local function pendant(action)
    rejoue = true
    local ok, err = pcall(action)
    rejoue = false
    if not ok then dfhack.printerr('[TradFr] préparation : ' .. tostring(err)) end
    return ok
end
local function cliquer(v, x, y, n)
    local g = df.global.gps
    local ox, oy, px, py = g.mouse_x, g.mouse_y, g.precise_mouse_x, g.precise_mouse_y
    g.mouse_x, g.mouse_y = x, y
    g.precise_mouse_x, g.precise_mouse_y = math.floor((x + .5) * g.tile_pixel_x), math.floor((y + .5) * g.tile_pixel_y)
    local ok, err = pcall(function() for _ = 1, n or 1 do gui.simulateInput(v, { _MOUSE_L = true, _MOUSE_L_DOWN = true }) end end)
    g.mouse_x, g.mouse_y, g.precise_mouse_x, g.precise_mouse_y = ox, oy, px, py
    if not ok then error(err, 0) end
end
-- Boissons, viandes, plantes... : le premier exemplaire vient du bouton + du jeu, seul à savoir le préparer.
-- La liste du jeu ne contient que cet objet le temps du clic, puis tout est remis en place.
function clic_ajouter(v, e)
    if not e.native then return end
    local liste, origine = v.etl.list[e.c], {}
    for _, info in ipairs(liste) do origine[#origine + 1] = info end
    local mode, categorie, debut, filtre = v.mode, v.current_category, v.scroll_position_category_item, v.item_filter
    pendant(function()
        liste:assign({ e.native })
        v.mode, v.current_category, v.scroll_position_category_item, v.item_filter = 1, e.c, 0, ''
        v:render(dfhack.getTickCount())
        cliquer(v, dfhack.screen.getWindowSize() - 13, 12)
    end)
    liste:assign(origine)
    v.mode, v.current_category, v.scroll_position_category_item, v.item_filter = mode, categorie, debut, filtre
end
-- Boutons du bas de l'écran du jeu, trouvés à leur texte.
local TEXTES = { { 'Forteresse', 'Fortress' }, { 'Symbole', 'Symbol' }, { 'Partir', 'Embark' }, { 'Groupe', 'Group' }, { 'Je suis pr', 'ready' } }
BOUTONS = { fort = 1, symbole = 2, partir = 3, groupe = 4, pret = 5 }
function chercher(lignes, bouton)   -- lignes = { [y] = texte } ; renvoie x, y du texte ; « Groupe » n'est pas celui de « Symbole de groupe »
    for y, l in pairs(lignes) do for _, t in ipairs(TEXTES[bouton]) do
        local x = l:find(t, 1, true)
        if x then return x - 1 + math.floor(#t / 2), y end
    end end
end
function clic_bouton(v, nom)
    local fait = false
    pendant(function()
        v:render(dfhack.getTickCount())
        local w, h = dfhack.screen.getWindowSize()
        local lignes = {}
        for y = h - 9, h - 1 do
            local l = {}
            for x = 0, w - 1 do local t = dfhack.screen.readTile(x, y); l[#l + 1] = t and t.ch and t.ch > 0 and string.char(t.ch % 256) or ' ' end
            lignes[y] = table.concat(l)
        end
        local x, y = chercher(lignes, BOUTONS[nom])
        if x then cliquer(v, x, y); fait = true end
    end)
    return fait
end

-- change la quantité choisie d'un objet ; renvoie un message d'erreur ou nil
function changer(v, e, nouvelle)
    nouvelle = math.max(0, math.floor(nouvelle))
    local it, idx = trouver_choisi(v, e.c, e.t, e.sub, e.mt, e.mi)
    local avant = it and it:getStackSize() or 0
    if nouvelle == avant then return end
    if not it and not CREABLES[e.t] then
        if prix_unitaire(e) > v.points_remaining then return T('Plus assez de points.', 'Not enough points.') end
        clic_ajouter(v, e)
        it, idx = trouver_choisi(v, e.c, e.t, e.sub, e.mt, e.mi)
        if not it then return T("Le jeu n'a pas voulu de cet objet.", 'The game refused this item.') end
        avant = it:getStackSize(); e.qte = avant
        if avant == nouvelle then return end
    end
    local p = prix_unitaire(e)
    local delta = nouvelle - avant
    if delta > 0 and p > 0 and delta * p > v.points_remaining then
        nouvelle = avant + math.floor(v.points_remaining / p); delta = nouvelle - avant
        if delta <= 0 then return T('Plus assez de points.', 'Not enough points.') end
    end
    if nouvelle == 0 then
        if it then v.s_item[e.c]:erase(idx); it:delete() end
    elseif it then
        it:setStackSize(nouvelle)
    else
        local n = creer(e.t, e.sub, e.mt, e.mi)
        if not n then return T('Objet impossible à créer.', 'Cannot create this item.') end
        n:setStackSize(nouvelle)
        v.s_item[e.c]:insert('#', n)
    end
    v.points_remaining = v.points_remaining - delta * p
    e.qte = nouvelle
end

-- ---------- bêtes ----------
local function betail(raw, k, enfant)
    if not enfant then return k.caste_name[0] end
    if k.child_name[0] ~= '' then return k.child_name[0] end
    return raw.general_child_name[0] ~= '' and raw.general_child_name[0] or k.caste_name[0]
end
local DRESSES = { TRAINED_WAR = { ' de guerre', 'war ' }, TRAINED_HUNTER = { ' de chasse', 'hunting ' } }
function betes(v)
    local r, en = {}, anglais()
    for i = 0, #v.etl.race - 1 do
        local raw = df.creature_raw.find(v.etl.race[i])
        local k = raw and raw.caste[v.etl.caste[i]]
        if k then
            local metier, F = df.profession[v.etl.profession[i]], k.flags
            local d, enfant = DRESSES[metier], metier == 'CHILD' or metier == 'BABY'
            local nom = traduire(betail(raw, k, enfant))
            if nom == 'canard' and k.sex == 0 and not enfant then nom = 'cane' end
            if d then nom = en and d[2] .. nom or nom .. d[1] end
            local x = { i = i, bete = true, nom = nom .. (k.sex == 0 and ' \12' or k.sex == 1 and ' \11' or ''), nom_brut = k.caste_name[0], tri = simplifier(nom), adulte = not enfant, dressee = d ~= nil,
                id = raw.creature_id, caste = v.etl.caste[i], metier = metier, race = v.etl.race[i], sexe = k.sex, femelle = k.sex == 0,
                garde = F.TRAINABLE_WAR or F.TRAINABLE_HUNTING, vermine = F.HUNTS_VERMIN, oeufs = F.LAYS_EGGS, lait = F.MILKABLE, laine = #k.shearable_tissue_layer > 0, bat = F.PACK_ANIMAL or F.WAGON_PULLER }
            local prix = L.prix_bete(k.misc.petvalue, x.dressee)
            x.prix = function() return prix end
            x.enfant = enfant
            x.sert = L.utilite(x, F.GRAZER, en)
            x.icone = 'patte'
            x.dessin = function() return dessins.bete(x.race, x.caste, x.metier) end
            r[#r + 1] = x
        end
    end
    table.sort(r, function(a, b) if a.tri ~= b.tri then return a.tri < b.tri end return a.i < b.i end)
    compter_betes(v, r)
    return r
end
function compter_betes(v, liste)
    local pris, l = L.betes_prises(v), {}
    for _, x in ipairs(liste) do x.qte = pris[x.i] or 0; if x.qte > 0 then l[#l + 1] = x end end
    return l
end

-- ---------- nains ----------
function numeros_talents(v)   -- tous les talents proposés par l'écran
    local r = {}
    for t = 0, #v.embark_skills - 1 do for _, s in ipairs(v.embark_skills[t]) do r[#r + 1] = s end end
    return r
end
function noms_talents(n)   -- { MINING = 5 }
    local r = {}
    for s, niveau in ipairs(n.skilllevel) do if niveau > 0 and df.job_skill[s] then r[df.job_skill[s]] = niveau end end
    return r
end

-- ---------- presets par nom ----------
-- clé de matière : jeton lisible, sinon numéros bruts (poissons : la matière ne se décode pas)
local function cle_mat(mt, mi)
    local ok, tok = pcall(function() return dfhack.matinfo.decode(mt, mi):getToken() end)
    if ok and tok then return tok end
    return tostring(mt) .. ':' .. tostring(mi)
end
function nom_preset(n) return DOSSIER .. '/preset-' .. n:gsub('[^%w%-_ ]', '_') .. '.json' end
function sauver_preset(v, nom)
    local liste = {}
    for c = 0, #v.s_item - 1 do
        for _, it in ipairs(v.s_item[c]) do
            local t, sub = it:getType(), it:getSubtype()
            local d = sub >= 0 and dfhack.items.getSubtypeDef(t, sub)
            local mat = cle_mat(it:getMaterial(), it:getMaterialIndex())
            liste[#liste + 1] = { cat = CAT[c], type = df.item_type[t], sub = d and d.id or '', mat = mat, qte = it:getStackSize() }
        end
    end
    dfhack.filesystem.mkdir_recursive(DOSSIER)
    local nains, betail_pris = {}, {}
    for i, n in ipairs(v.dwarf_info) do nains[i + 1] = noms_talents(n) end
    for _, b in ipairs(compter_betes(v, betes(v))) do betail_pris[#betail_pris + 1] = { id = b.id, caste = b.caste, metier = b.metier, qte = b.qte } end
    json.encode_file({ nom = nom, objets = liste, nains = nains, betes = betail_pris }, nom_preset(nom))
    return #liste
end
function liste_presets()
    local out = {}
    for _, f in ipairs(dfhack.filesystem.listdir(DOSSIER) or {}) do
        local n = f:match('^preset%-(.+)%.json$'); if n then out[#out + 1] = n end
    end
    table.sort(out)
    return out
end
function vider(v, liste, betail_choisi)
    for _, x in ipairs(compter(v, liste)) do changer(v, x, 0) end
    for _, b in ipairs(compter_betes(v, betail_choisi)) do L.changer_bete(v, b.i, -b.qte, b.prix()) end
end
-- Remplace ce qui est choisi. Renvoie le nombre de sortes chargées, puis ce qui manque ou coûte trop cher.
function charger_preset(v, nom, liste, betail_choisi)
    local ok, p = pcall(json.decode_file, nom_preset(nom))
    if not ok or type(p) ~= 'table' then return 0, 0 end
    liste, betail_choisi = liste or catalogue(v), betail_choisi or betes(v)
    local index, sans_categorie = {}, {}
    for _, e in ipairs(liste) do
        local id = table.concat({ df.item_type[e.t], e.sorte, cle_mat(e.mt, e.mi) }, '|')
        index[(CAT[e.c] or tostring(e.c)) .. '|' .. id] = e
        if sans_categorie[id] == nil then sans_categorie[id] = e else sans_categorie[id] = false end
    end
    vider(v, liste, p.betes and betail_choisi or {})   -- une ancienne préparation ne connaît que les objets
    local mis, manques, noms = 0, 0, {}
    local function compte(bon, n) if bon then mis = mis + 1 else manques = manques + 1; noms[#noms + 1] = n end end
    for _, o in ipairs(p.objets or {}) do
        local id = table.concat({ o.type, o.sub, o.mat }, '|')
        local e = o.cat and index[o.cat .. '|' .. id] or sans_categorie[id]
        compte(e and not changer(v, e, o.qte) and e.qte == o.qte, id)
    end
    for _, o in ipairs(p.betes or {}) do
        local b
        for _, x in ipairs(betail_choisi) do if x.id == o.id and x.caste == o.caste and x.metier == o.metier then b = x end end
        compte(b and L.changer_bete(v, b.i, o.qte, b.prix()) == o.qte, o.id)
    end
    if p.nains then
        local tous = numeros_talents(v)
        for i, n in ipairs(v.dwarf_info) do if p.nains[i + 1] then L.donner_role(n, { talents = p.nains[i + 1] }, tous, function(k) return df.job_skill[k] end) end end
    end
    return mis, manques, noms
end
