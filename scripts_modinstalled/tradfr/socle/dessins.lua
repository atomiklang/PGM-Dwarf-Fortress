--@module = true
-- TradFr — les dessins du jeu (bêtes, armes, objets) dans nos fenêtres : le numéro d'image d'une bête ou d'un objet,
-- et de quoi le poser à l'écran en taille réelle (32 x 32), comme le jeu dans ses propres listes. Sans dessin connu : nil, et nos icônes servent.

local T = reqscript('tradfr/socle/dessins-table')

local function bon(n) return type(n) == 'number' and n > 0 and n or nil end
local function champ(o, nom)   -- un champ absent de cette version du jeu : nil, sans erreur
    local ok, v = pcall(function() return o[nom] end)
    return ok and v or nil
end
local function premier(o, ...) for _, nom in ipairs{ ... } do local n = bon(champ(o, nom)); if n then return n end end end

-- ---------- objets ordinaires (tonneau, sac, graines...) ----------
function place(nom)
    local p = T.PLACES[nom]
    if not p then return end
    local ok, n = pcall(function()
        local b = df.global.gps[p[1]]
        return #b == T.BLOCS[p[1]] and b[p[2]] or 0
    end)
    return ok and bon(n) or nil
end
local function places(...) for _, nom in ipairs{ ... } do local n = place(nom); if n then return n end end end

-- ---------- bêtes ----------
local function vignette(t)   -- [3][2] : une bête d'une seule case n'a que la première ; les grandes ont une icône de liste
    local ok, a, b, c = pcall(function() return t[0][0], t[1][0], t[0][1] end)
    if ok and bon(a) and not bon(b) and not bon(c) then return a end
end
-- Bête en plusieurs calques (corps, oreilles, queue, pattes, yeux) : la liste à empiler, du fond vers le dessus.
local CALQUES_MAX = 12   -- une case par calque, l'image en couvre 4 x 3
local function liste(v) local t = {}; for i = 0, math.min(#v, CALQUES_MAX) - 1 do if bon(v[i]) then t[#t + 1] = v[i] end end; return t[1] and t or nil end
local function calques_prets(G, metier)   -- ceux que le jeu garde pour montrer une bête qui n'existe pas encore
    local ok, t = pcall(function()
        local v = G.layer_unitless_texpos[metier or df.profession.STANDARD]
        if #v[1][0] > 0 or #v[0][1] > 0 then return liste(G.layer_unitless_sheet_icon_texpos[metier or df.profession.STANDARD]) end
        return liste(v[0][0])
    end)
    return ok and t or nil
end
local function contient(v, n) for i = 0, #v - 1 do if v[i] == n then return true end end; return false end
local function robe(caste)   -- la couleur de poil la plus courante
    local ok, c = pcall(function()
        local m = caste.color_modifiers[0]
        local k = 0
        for i = 1, #m.pattern_index - 1 do if m.pattern_frequency[i] > m.pattern_frequency[k] then k = i end end
        return df.global.world.raws.descriptors.patterns[m.pattern_index[k]].colors[0]
    end)
    return ok and c or nil
end
local function calques_choisis(G, caste, numero, petit)   -- à défaut : un calque par groupe, dans une robe courante
    local ok, t = pcall(function()
        for i = 0, #G.graphics_layer_set - 1 do
            local jeu = G.graphics_layer_set[i]
            if jeu.role == 0 and not jeu.flags.portrait and jeu.prof <= 0 then
                local couleur, places, rang = robe(caste), {}, {}
                for k = 0, #jeu.graphics_layer - 1 do
                    local l = jeu.graphics_layer[k]
                    local f = l.flags
                    if bon(l.texpos[0][0]) and not bon(l.texpos[1][0]) and not (petit and f.not_child or not petit and f.child) and not f.ghost and not f.suppressed_by_load_errors and l.haul_min_count <= 0
                            and #l.required_item == 0 and #l.required_syn_class == 0 and #l.required_profession == 0 and (#l.required_caste == 0 or contient(l.required_caste, numero)) then
                        local poil = false
                        for c = 0, #l.tl_condition - 1 do poil = poil or couleur and contient(l.tl_condition[c].color_index, couleur) end
                        local g = l.layer_group >= 0 and l.layer_group or 'seul' .. k
                        if not places[g] then places[g] = { n = l.texpos[0][0], poil = poil }; rang[#rang + 1] = places[g]
                        elseif poil and not places[g].poil then places[g].n, places[g].poil = l.texpos[0][0], true end
                    end
                end
                local r = {}
                for c = 1, math.min(#rang, CALQUES_MAX) do r[c] = rang[c].n end
                if r[1] then return r end
            end
        end
    end)
    return ok and t or nil
end
local function dessin_bete(G, metier, caste, numero)
    if not G then return end
    for cote = 0, 1 do
        if metier then
            local n = vignette(G.profession_texpos[cote][0][metier]) or bon(G.profession_sheet_icon_texpos[cote][0][metier])
            if n then return n end
        end
    end
    local petit = metier ~= nil and metier == df.profession.CHILD
    local t = petit and (calques_prets(G, metier) or calques_choisis(G, caste, numero, true))
    if t then return t end
    for cote = 0, 1 do
        local n = vignette(G.creature_texture_texpos[cote][0]) or bon(G.creature_texture_sheet_icon_texpos[cote][0])
        if n then return n end
    end
    return calques_prets(G) or calques_choisis(G, caste, numero, false) or bon(G.list_icon_texpos)
end
-- Rend un numéro d'image, ou une liste de calques à empiler.
function bete(race, caste, metier)   -- metier : nom du métier (« CHILD », « TRAINED_WAR ») ou nil
    local ok, n = pcall(function()
        local raw = df.creature_raw.find(race)
        local k = raw.caste[caste]
        local m = metier and metier ~= 'STANDARD' and df.profession[metier] or nil
        return dessin_bete(k.caste_graphics, m, k, caste) or dessin_bete(raw.graphics, m, k, caste)
    end)
    return ok and n or nil
end

-- ---------- objets ----------
local SIMPLES = {   -- type du jeu -> dessins ordinaires, le premier trouvé
    MEAT = { 'meat' }, FISH = { 'fish' }, FISH_RAW = { 'fish' }, EGG = { 'egg_size2', 'egg_size1' }, SEEDS = { 'seeds' }, POWDER_MISC = { 'powder' }, FOOD = { 'prepared_meal' },
    THREAD = { 'thread' }, CLOTH = { 'cloth' }, SKIN_TANNED = { 'tanned_skin' }, SHEET = { 'sheet' }, BAG = { 'bag_empty', 'bag' }, BOX = { 'box' }, BACKPACK = { 'backpack' }, QUIVER = { 'quiver' },
    SPLINT = { 'splint' }, CRUTCH = { 'crutch' }, ORTHOPEDIC_CAST = { 'orthopedic_cast' }, ANVIL = { 'anvil' }, BLOCKS = { 'blocks' }, ROCK = { 'rock' }, SMALLGEM = { 'gem', 'gems' }, TRAPPARTS = { 'mechanisms' },
    BIN = { 'bin_wood_empty', 'bin' }, LIQUID_MISC = { 'liquid' }, PLANT = { 'plant' }, PLANT_GROWTH = { 'plant_growth', 'plant' }, WOOD = { 'wood' }, BOULDER = { 'boulder' }, BAR = { 'bars' },
    ROUGH = { 'rough_gem' }, CHEESE = { 'cheese' }, TOY = { 'toy' }, TOOL = { 'tool' }, WEAPON = { 'weapon' }, ARMOR = { 'armor' }, HELM = { 'helm' }, GLOVES = { 'gloves' }, SHOES = { 'shoes' },
    PANTS = { 'pants' }, SHIELD = { 'shield' }, AMMO = { 'ammo' }, TRAPCOMP = { 'trap_component' }, INSTRUMENT = { 'instrument_stringed_handheld' },
}
local SELON = {   -- dessin différent en bois (ou en corde, en cuir) et en métal
    BARREL = { 'barrel_wood_empty', 'barrel_metal_empty' }, BUCKET = { 'bucket_wood', 'bucket_metal' }, CAGE = { 'cage_wood', 'cage_metal' }, ANIMALTRAP = { 'animal_trap_wood', 'animal_trap_metal' },
    CHAIN = { 'chain_rope', 'chain_metal' }, FLASK = { 'flask_leather', 'flask_metal' }, GOBLET = { 'goblet_wood', 'goblet_metal' }, FIGURINE = { 'figurine_wood', 'figurine_metal' },
    AMULET = { 'amulet_wood', 'amulet_metal' }, SCEPTER = { 'scepter_wood', 'scepter_metal' }, CROWN = { 'crown_wood', 'crown_metal' }, RING = { 'ring_wood', 'ring_metal' },
    BRACELET = { 'bracelet_wood', 'bracelet_metal' }, EARRING = { 'earring_wood', 'earring_metal' },
}
local function drapeau(m, nom) local ok, v = pcall(function() return m.material.flags[nom] end); return ok and v or false end
local function modele(typ, d, bois, metal)   -- dessin du modèle : pioche, casque, brouette...
    if typ == 'AMMO' or typ == 'SIEGEAMMO' then return bois and premier(d, 'texpos_wood_ne') or premier(d, 'texpos_default_ne', 'texpos_default_n', 'texpos_wood_ne') end
    if bois then
        local n = premier(d, 'texpos_item_wood', 'texpos_item_wood_grown', 'texpos_item_wooden')
        if n then return n end
    elseif metal then
        local n = premier(d, 'texpos_item_metal')
        if n then return n end
    end
    return premier(d, 'texpos_item_default', 'texpos_item', 'texpos_item_material', 'texpos_item_wood', 'texpos_item_metal')
end
function objet(t, sub, mt, mi)
    local ok, n = pcall(function()
        local typ = df.item_type[t]
        local ok2, m = pcall(dfhack.matinfo.decode, mt, mi)
        m = ok2 and m or nil
        local bois, metal = m and drapeau(m, 'WOOD'), m and drapeau(m, 'IS_METAL')
        local d = sub >= 0 and dfhack.items.getSubtypeDef(t, sub) or nil
        local r = d and modele(typ, d, bois, metal)
        if r then return r end
        local mat = m and m.material
        if mat then
            r = typ == 'WOOD' and premier(mat, 'wood_texpos') or typ == 'BOULDER' and premier(mat, 'boulder_texpos2', 'boulder_texpos1')
                or typ == 'ROUGH' and premier(mat, 'rough_texpos2', 'rough_texpos1') or typ == 'BAR' and premier(mat, 'bar_texpos') or typ == 'CHEESE' and premier(mat, 'cheese_texpos1')
                or typ == 'PLANT' and m.plant and bon(m.plant.texpos[8]) or nil   -- relevé en jeu : 7 buisson, 8 cueilli, 16 graine (points sombres, illisibles dans une liste : notre icône)
            if typ == 'PLANT_GROWTH' and m.plant and sub >= 0 and sub < #m.plant.growths then r = premier(m.plant.growths[sub], 'texpos_picked') end
            if r then return r end
        end
        if SELON[typ] then return place(SELON[typ][metal and 2 or 1]) end
        return SIMPLES[typ] and places((table.unpack or unpack)(SIMPLES[typ])) or nil
    end)
    return ok and n or nil
end

-- ---------- poser à l'écran ----------
-- Le jeu sait poser une image en taille réelle à partir d'une case (« ancrée ») : cases voisines marquées, pour qu'il les rafraîchisse.
local SUBORDONNEE, COULEUR = 4, 32
poses = {}   -- [place à l'écran] = heure
local LARGE, HAUT = 4, 3   -- 32 x 32 points dans des cases de 8 x 12
local function couches()
    local g = df.global.gps
    if g.top_in_use then return g, g.screentexpos_top_anchored, g.screentexpos_top_anchored_x, g.screentexpos_top_anchored_y, g.screentexpos_top_flag end
    return g, g.screentexpos_anchored, g.screentexpos_anchored_x, g.screentexpos_anchored_y, g.screentexpos_flag
end
function poser(x, y, n)
    local g, ancre, ax, ay, drap = couches()
    if x < 0 or y < 0 or x + LARGE > g.dimx or y + HAUT > g.dimy then return false end
    local pile = type(n) == 'table' and n or { n }
    local lx, ly = champ(g, 'tile_pixel_x'), champ(g, 'tile_pixel_y')   -- taille d'une case à l'écran
    lx, ly = bon(lx) or 8, bon(ly) or 12
    for c = 0, LARGE - 1 do for r = 0, HAUT - 1 do
        local i = (x + c) * g.dimy + y + r
        local calque = pile[c * HAUT + r + 1]   -- le jeu dessine colonne par colonne : le dernier calque arrive au-dessus
        ancre[i], ax[i], ay[i] = calque or pile[1], calque and -c * lx or 0, calque and 2 - r * ly or 2
        drap[i] = calque and 0 or SUBORDONNEE + c * 64 + r * 4096
    end end
    poses[x * 4096 + y] = os.clock()
    return true
end
-- Une petite image à une place donnée en points, sans fond (une seule par case).
function poser_au_point(px, py, n, lx, ly)
    local g, ancre, ax, ay, drap = couches()
    local x, y = math.floor(px / lx), math.floor(py / ly)
    if not n or x < 0 or y < 0 or x >= g.dimx or y >= g.dimy then return false end
    local i = x * g.dimy + y
    ancre[i], ax[i], ay[i], drap[i] = n, math.floor(px) - x * lx, math.floor(py) - y * ly, 0
    return true
end
-- Une fenêtre s'ouvre par-dessus : une image qui déborderait dessus est retirée en entier, ses voisines restent.
function degager(x, y, w, h)
    if next(poses) == nil then return end
    local g, ancre, _, _, drap = couches()
    local t = os.clock()
    for cle, quand in pairs(poses) do
        local px, py = math.floor(cle / 4096), cle % 4096
        if t - quand > 1 then poses[cle] = nil
        elseif px < x + w and px + LARGE > x and py < y + h and py + HAUT > y then
            for c = 0, LARGE - 1 do for r = 0, HAUT - 1 do
                local i, j = px + c, py + r
                if i < g.dimx and j < g.dimy then ancre[i * g.dimy + j], drap[i * g.dimy + j] = 0, 0 end
            end end
            poses[cle] = nil
        end
    end
end
