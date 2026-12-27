-- TradFr — préparation du voyage : talents des nains, bêtes, familles d'objets, départ conseillé.
-- v = l'écran du jeu (viewscreen_setupdwarfgamest). Aucun dessin ici ; les objets eux-mêmes sont changés par preparation.lua.
--@module = true

local D = reqscript('tradfr/modules/interface/embarquement-talents')

-- ---------- nains ----------
MAXIMUM = 5   -- niveaux qu'on peut donner avant le départ
-- s = numéro du talent (df.job_skill). Renvoie le nombre de niveaux vraiment ajoutés ou retirés.
function talent(nain, s, delta)
    local avant = nain.skilllevel[s]
    local apres = math.max(0, math.min(MAXIMUM, avant + delta, avant + nain.skill_picks_left))
    nain.skilllevel[s] = apres
    nain.skill_picks_left = nain.skill_picks_left - (apres - avant)
    return apres - avant
end
function oublier(nain, numeros)   -- rend tous les talents ; numeros : tous les talents proposés
    for _, s in ipairs(numeros) do talent(nain, s, -MAXIMUM) end
end
function donner_role(nain, role, numeros, numero)   -- numero('MINING') -> numéro du talent
    oublier(nain, numeros)
    for _, r in ipairs(trier_talents(role.talents)) do local s = numero(r[1]); if s then talent(nain, s, r[2]) end end
end
function trier_talents(t)   -- { NOM = niveau } -> { { nom, niveau } } du plus fort au plus faible
    local l = {}
    for k, n in pairs(t) do l[#l + 1] = { k, n } end
    table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    return l
end
-- Première lettre en petit, accents compris.
function minuscule(s) return (s:gsub('^\195([\128-\158])', function(c) return '\195' .. string.char(c:byte() + 32) end):gsub('^%u', string.lower)) end
-- Le métier d'un nain d'après ses talents : « Mineur et graveur ». noms = ses talents { NOM = niveau }.
function metier(noms, en)
    local l = trier_talents(noms)
    if #l == 0 then return nil end
    local function nom(k) return D.TALENTS[k] and D.TALENTS[k][en and 2 or 1] or k end
    if #l == 1 or l[2][2] < 2 then return nom(l[1][1]) end
    return nom(l[1][1]) .. (en and ' and ' or ' et ') .. minuscule(nom(l[2][1]))
end
-- equipe = { { court, noms = { NOM = niveau } } } -> { { nom, qui } }
function metiers(equipe, en)
    local r = {}
    for i, m in ipairs(D.METIERS) do
        local qui, mieux = nil, 0
        for _, n in ipairs(equipe) do for _, k in ipairs(m.talents) do
            if (n.noms[k] or 0) > mieux then qui, mieux = n.court, n.noms[k] end
        end end
        r[i] = { nom = en and m.en or m.fr, qui = qui }
    end
    return r
end

-- ---------- bêtes ----------
function prix_bete(valeur, dressee) return math.floor(valeur / 2) + 1 + (dressee and 15 or 0) end
function betes_prises(v)   -- { [numéro] = nombre }
    local r = {}
    for i = 0, #v.chosen_pet_index - 1 do r[v.chosen_pet_index[i]] = v.chosen_pet_num[i] end
    return r
end
function changer_bete(v, i, delta, prix)   -- exactement ce que fait le jeu ; renvoie le nombre ajouté
    local rang
    for k = 0, #v.chosen_pet_index - 1 do if v.chosen_pet_index[k] == i then rang = k end end
    local avant = rang and v.chosen_pet_num[rang] or 0
    if delta > 0 and prix > 0 then delta = math.min(delta, math.floor(v.points_remaining / prix)) end
    local apres = math.max(0, avant + delta)
    if apres == avant then return 0 end
    if not rang then
        v.chosen_pet_index:insert('#', i); v.chosen_pet_num:insert('#', apres)
    elseif apres == 0 then
        v.chosen_pet_index:erase(rang); v.chosen_pet_num:erase(rang)
    else v.chosen_pet_num[rang] = apres end
    v.availpetrace_num[i] = apres
    v.points_remaining = v.points_remaining - (apres - avant) * prix
    return apres - avant
end
FAMILLES_BETES = {
    { fr = 'Toutes', en = 'All', icone = 'patte' },
    { fr = 'Garde', en = 'Guard', icone = 'ecu0', cle = 'garde', modeles = { 'DOG' } },
    { fr = 'Vermine', en = 'Vermin', icone = 'danger', cle = 'vermine', modeles = { 'CAT' } },
    { fr = 'Oeufs', en = 'Eggs', icone = 'oeuf', cle = 'oeufs', modeles = { 'BIRD_CHICKEN', 'BIRD_DUCK', 'BIRD_GOOSE', 'BIRD_TURKEY' } },
    { fr = 'Lait', en = 'Milk', icone = 'cheese', cle = 'lait', modeles = { 'COW', 'GOAT' } },
    { fr = 'Laine', en = 'Wool', icone = 'cloth', cle = 'laine', modeles = { 'SHEEP', 'ALPACA', 'LLAMA' } },
    { fr = 'Portage', en = 'Hauling', icone = 'chariot', cle = 'bat', modeles = { 'HORSE', 'MULE', 'DONKEY' } },
}

-- La bête adulte qui montre une famille : la poule pour les oeufs, la vache pour le lait... sinon la première de la famille.
function exemple(f, betail)
    if not f.cle then return end
    local secours, choix, rang
    for _, x in ipairs(betail) do
        if x[f.cle] and x.adulte and not x.dressee then
            secours = secours or x
            for i, id in ipairs(f.modeles or {}) do
                if x.id == id and (not rang or i < rang or i == rang and x.femelle and not choix.femelle) then choix, rang = x, i end
            end
        end
    end
    return choix or secours
end
-- À quoi sert la bête, en quelques mots.
function utilite(x, broute, en)
    local l = {}
    local function mot(c, fr, eng) if c then l[#l + 1] = dfhack.utf2df(en and eng or fr) end end
    if x.dressee then mot(true, 'déjà dressé', 'already trained') else mot(x.garde, 'à dresser pour la garde', 'can be trained to guard') end
    mot(x.vermine, 'chasse la vermine', 'hunts vermin')
    mot(x.oeufs and x.femelle, 'pond des oeufs', 'lays eggs')
    mot(x.lait, 'donne du lait', 'gives milk')
    mot(x.laine, 'donne de la laine', 'gives wool')
    mot(x.bat, 'porte des charges', 'carries loads')
    if #l == 0 then mot(true, 'viande et cuir', 'meat and leather') end
    mot(broute, "il lui faut de l'herbe", 'needs grass')
    local tout = table.concat(l, ', ')
    return x.enfant and dfhack.utf2df(en and 'young; grown: ' or 'petit ; adulte : ') .. tout or tout
end

-- ---------- objets ----------
FAMILLES = {
    { fr = 'Tout', en = 'All', icone = 'chariot' },
    { fr = 'Outils', en = 'Tools', icone = 'pioche', cats = { 'DiggingImplements', 'Anvils', 'Tools', 'Splints', 'Crutches', 'RopesPlant', 'RopesSilk', 'RopesYarn' } },
    { fr = 'Boissons', en = 'Drinks', icone = 'chope', cats = { 'Drinks' } },
    { fr = 'Nourriture', en = 'Food', icone = 'meat', cats = { 'Meat', 'Fish', 'Cheese', 'Plants', 'GardenVegetables', 'Eggs', 'Powders', 'Extracts' } },
    { fr = 'Graines', en = 'Seeds', icone = 'graines', cats = { 'Seeds' } },
    { fr = 'Armes', en = 'Weapons', icone = 'epees', cats = { 'Weapons', 'TrainingWeapons', 'Ammo', 'TrapComponents' } },
    { fr = 'Armures', en = 'Armor', icone = 'armour', cats = { 'Bodywear', 'Headwear', 'Handwear', 'Footwear', 'Legwear', 'Shields' } },
    { fr = 'Bois et pierre', en = 'Wood and stone', icone = 'wood', cats = { 'Wood', 'Stone', 'StoneBlocks', 'Clay', 'Sand', 'Glass' } },
    { fr = 'Métaux', en = 'Metals', icone = 'bars', cats = { 'MetalBars' } },
    { fr = 'Tissu et cuir', en = 'Cloth, leather', icone = 'cloth', cats = { 'Leather', 'ClothPlant', 'ClothSilk', 'ClothYarn', 'ThreadPlant', 'ThreadSilk', 'ThreadYarn', 'Parchment' } },
    { fr = 'Contenants', en = 'Containers', icone = 'sac', cats = { 'BagsLeather', 'BagsPlant', 'BagsSilk', 'BagsYarn', 'Barrels', 'Buckets', 'Backpacks', 'Quivers', 'FlasksWaterskins', 'Cages' } },
    { fr = 'Divers', en = 'Other', icone = 'crafts', cats = { 'Miscellaneous', 'Crafts', 'Toys', 'Instruments', 'CupsMugsGoblets', 'SmallCutGems', 'LargeCutGems' } },
}
local FAMILLE_DE = {}
for i, f in ipairs(FAMILLES) do for _, c in ipairs(f.cats or {}) do FAMILLE_DE[c] = i end end
function famille(cat, sorte)   -- les pièces d'instruments sont rangées par le jeu dans les outils
    if cat == 'Tools' and sorte and sorte:find('^PART_') then return #FAMILLES end
    return FAMILLE_DE[cat] or #FAMILLES
end
local ICONE_CAT = {
    DiggingImplements = 'pioche', Anvils = 'enclume', Tools = 'marteau', Splints = 'bequille', Crutches = 'bequille', RopesPlant = 'corde', RopesSilk = 'corde', RopesYarn = 'corde',
    Fish = 'poisson', Cheese = 'cheese', Plants = 'crops', GardenVegetables = 'crops', Eggs = 'oeuf', Powders = 'sac', Extracts = 'goutte',
    Weapons = 'weapons', TrainingWeapons = 'weapons', Ammo = 'ammunition', TrapComponents = 'roue', Headwear = 'casque', Shields = 'ecu0',
    Stone = 'stone', StoneBlocks = 'stone', Clay = 'stone', Sand = 'sac', Glass = 'cut_gems', Leather = 'leather', Parchment = 'parchemin',
    Barrels = 'tonneau', Buckets = 'seau', Cages = 'cadenas', SmallCutGems = 'cut_gems', LargeCutGems = 'cut_gems', Instruments = 'note', CupsMugsGoblets = 'chope', FlasksWaterskins = 'goutte',
}
function icone(cat, sorte)
    if cat == 'Weapons' and sorte and (sorte:find('AXE') or sorte:find('HALBERD')) then return 'hache' end
    if cat == 'Tools' and sorte and sorte:find('WHEELBARROW') then return 'chariot' end
    return ICONE_CAT[cat] or FAMILLES[famille(cat, sorte)].icone
end

-- ---------- pour bien démarrer ----------
-- Un objet x : { cat, sorte (identifiant ou ''), plante (identifiant), nom, prix(), qte, hache, souterraine, crue (se mange sans cuisiner) }
-- Un conseil : fr, en ; voulu ; va(x) = compte pour ce conseil ; mieux = plantes ou sortes préférées, dans l'ordre ; sinon le moins cher.
local function cat(...) local l = {}; for _, c in ipairs{ ... } do l[c] = true end; return function(x) return l[x.cat] == true end end
local MANGER = cat('Meat', 'Fish', 'Cheese', 'Plants', 'GardenVegetables', 'Eggs')
local function manger(x) return MANGER(x) and x.crue ~= false end
local function semer(x) return x.cat == 'Seeds' and x.souterraine end
local function tisser(x) return x.cat == 'Seeds' and x.plante == 'GRASS_TAIL_PIG' end
local COMMUN = {
    { cle = 'pioche', fr = 'Pioches', en = 'Picks', voulu = 2, va = cat('DiggingImplements'), mieux = { 'ITEM_WEAPON_PICK' } },
    { cle = 'hache', fr = 'Hache pour le bois', en = 'Axe for wood', voulu = 1, va = function(x) return x.cat == 'Weapons' and x.hache end, mieux = { 'ITEM_WEAPON_AXE_BATTLE' } },
    { cle = 'enclume', fr = 'Enclume', en = 'Anvil', voulu = 1, va = cat('Anvils') },
    { cle = 'boire', fr = 'Boissons', en = 'Drinks', voulu = 60, va = cat('Drinks') },
    { cle = 'manger', fr = 'Nourriture', en = 'Food', voulu = 40, va = manger, mieux = { 'MUSHROOM_HELMET_PLUMP' } },
    { cle = 'semer', fr = 'Graines souterraines', en = 'Cave seeds', voulu = 15, va = semer, mieux = { 'MUSHROOM_HELMET_PLUMP' } },
    { cle = 'tisser', fr = 'Graines pour le tissu', en = 'Seeds for cloth', voulu = 5, va = tisser },
    { cle = 'seau', fr = 'Seaux', en = 'Buckets', voulu = 2, va = cat('Buckets') },
    { cle = 'corde', fr = 'Corde pour un puits', en = 'Rope for a well', voulu = 1, va = cat('RopesPlant', 'RopesSilk', 'RopesYarn') },
    { cle = 'attelle', fr = 'Attelles', en = 'Splints', voulu = 1, va = cat('Splints') },
    { cle = 'bequille', fr = 'Béquilles', en = 'Crutches', voulu = 1, va = cat('Crutches') },
    { cle = 'sac', fr = 'Sacs', en = 'Bags', voulu = 3, va = cat('BagsPlant', 'BagsLeather', 'BagsYarn', 'BagsSilk') },
}
-- Full Overhaul : plus de cultures, donc deux sortes de graines, et des ennemis plus durs, donc de quoi armer deux gardes.
local EN_PLUS = {
    { cle = 'surface', apres = 'tisser', fr = 'Graines de surface', en = 'Surface seeds', voulu = 10, va = function(x) return x.cat == 'Seeds' and x.souterraine == false and not x.arbre end,
        mieux = { 'BARLEY', 'POTATO', 'BEET', 'CARROT', 'BUCKWHEAT' } },
    { cle = 'garde', apres = 'enclume', fr = 'Boucliers de garde', en = 'Guard shields', voulu = 2, va = cat('Shields') },
}
DEPARTS = { vanilla = COMMUN, overhaul = {} }
for _, c in ipairs(COMMUN) do
    table.insert(DEPARTS.overhaul, c)
    for _, e in ipairs(EN_PLUS) do if e.apres == c.cle then table.insert(DEPARTS.overhaul, e) end end
end
BETES_CONSEILLEES = {
    { cle = 'chien', fr = 'Chiens de garde', en = 'Guard dogs', voulu = 2, va = function(b) return b.garde end, couple = true },
    { cle = 'chat', fr = 'Chat contre la vermine', en = 'Cat against vermin', voulu = 1, va = function(b) return b.vermine end },
    { cle = 'oeufs', fr = 'Volaille pondeuse', en = 'Egg layers', voulu = 3, va = function(b) return b.oeufs and b.femelle end },
}

local function rang(c, x)
    for i, m in ipairs(c.mieux or {}) do if x.sorte == m or x.plante == m then return i end end
    return 99
end
-- L'objet à prendre pour un conseil : une préférence si elle est proposée, sinon le moins cher. Rien s'il n'y a que du trop cher.
function meilleur(c, liste)
    local choix, r, p
    for _, x in ipairs(liste) do
        if c.va(x) and x.adulte ~= false then
            local rx = rang(c, x)
            if not choix or rx <= r then
                local px = x.prix()
                if px and (not choix or rx < r or px < p) then choix, r, p = x, rx, px end
            end
        end
    end
    return choix
end
-- Un métier pour chacun de ceux qui n'en ont pas, dans l'ordre où un fort en a besoin. noms = { [nain] = { NOM = niveau } } -> { [nain] = rôle }
EQUIPES = { vanilla = { 1, 2, 3, 4, 5, 6, 8 }, overhaul = { 1, 2, 3, 4, 5, 6, 7 } }   -- le dernier : marchand, ou soldat quand les ennemis sont durs
function equipe(noms, ordre)
    local r, reste = {}, {}
    for _, i in ipairs(ordre) do
        local fort = trier_talents(D.ROLES[i].talents)[1][1]
        local pris = false
        for _, n in ipairs(noms) do for k, niveau in pairs(D.ROLES[i].talents) do if niveau == D.ROLES[i].talents[fort] and (n[k] or 0) >= 3 then pris = true end end end
        if not pris then reste[#reste + 1] = i end
    end
    for i, n in ipairs(noms) do if next(n) == nil and #reste > 0 then r[i] = table.remove(reste, 1) end end
    return r
end
-- conseils(liste de conseils, objets) -> { { conseil, pris, manque, ok } } ; ceux que cet écran ne propose pas sont laissés de côté.
function conseils(depart, liste)
    local r = {}
    for _, c in ipairs(depart) do
        local pris, existe = 0, false
        for _, x in ipairs(liste) do if c.va(x) then existe = true; pris = pris + x.qte end end
        if existe then r[#r + 1] = { conseil = c, pris = pris, manque = math.max(0, c.voulu - pris), ok = pris >= c.voulu } end
    end
    return r
end
