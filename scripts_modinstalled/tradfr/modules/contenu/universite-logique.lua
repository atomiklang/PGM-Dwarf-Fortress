--@module = true
-- TradFr — Université : métiers enseignés, places, expérience et conduite d'un élève. Aucun accès au jeu ici.

local function T(fr, en) return { fr = fr, en = en } end

-- Un métier par compétence du jeu (df.job_skill). Le combat est laissé à l'entraînement des escouades.
FAMILLES = {
    { nom = T('Pierre et mine', 'Stone and mining'), metiers = { 'MINING', 'CUT_STONE', 'CARVE_STONE', 'ENGRAVE_STONE', 'MASONRY', 'STONECRAFT' } },
    { nom = T('Bois', 'Wood'), metiers = { 'WOODCUTTING', 'CARPENTRY', 'WOODCRAFT', 'BOWYER', 'WOOD_BURNING' } },
    { nom = T('Métal', 'Metal'), metiers = { 'SMELT', 'FORGE_WEAPON', 'FORGE_ARMOR', 'FORGE_FURNITURE', 'METALCRAFT', 'EXTRACT_STRAND' } },
    { nom = T('Gemmes, verre, poterie', 'Gems, glass, pottery'), metiers = { 'CUTGEM', 'ENCRUSTGEM', 'GLASSMAKER', 'POTTERY', 'GLAZING' } },
    { nom = T('Tissu, cuir, os', 'Cloth, leather, bone'), metiers = { 'WEAVING', 'CLOTHESMAKING', 'SPINNING', 'DYER', 'SHEARING', 'TANNER', 'LEATHERWORK', 'BONECARVE' } },
    { nom = T('Ferme et cuisine', 'Farm and kitchen'), metiers = { 'PLANT', 'HERBALISM', 'BREWING', 'COOK', 'MILLING', 'PROCESSPLANTS', 'PRESSING', 'CHEESEMAKING', 'MILK', 'BUTCHER', 'BEEKEEPING' } },
    { nom = T('Animaux et pêche', 'Animals and fishing'), metiers = { 'ANIMALTRAIN', 'ANIMALCARE', 'TRAPPING', 'GELD', 'FISH', 'PROCESSFISH', 'DISSECT_FISH' } },
    { nom = T('Soins', 'Medicine'), metiers = { 'DIAGNOSE', 'SURGERY', 'SET_BONE', 'SUTURE', 'DRESS_WOUNDS' } },
    { nom = T('Mécanique et sièges', 'Mechanics and sieges'), metiers = { 'MECHANICS', 'SIEGECRAFT', 'SIEGEOPERATE', 'OPERATE_PUMP' } },
    { nom = T('Savon, cire, papier', 'Soap, wax, paper'), metiers = { 'SOAP_MAKING', 'LYE_MAKING', 'POTASH_MAKING', 'WAX_WORKING', 'PAPERMAKING', 'BOOKBINDING' } },
    { nom = T('Administration', 'Administration'), metiers = { 'APPRAISAL', 'ORGANIZATION', 'RECORD_KEEPING' } },
}
METIERS = {}
for _, f in ipairs(FAMILLES) do for _, m in ipairs(f.metiers) do METIERS[m] = f end end

NOMS = {
    MINING = T("Minage", "Mining"),
    CUT_STONE = T("Taille de la pierre", "Stonecutting"),
    CARVE_STONE = T("Sculpture de la pierre", "Stonecarving"),
    ENGRAVE_STONE = T("Gravure", "Engraving"),
    MASONRY = T("Maçonnerie", "Masonry"),
    STONECRAFT = T("Artisanat de la pierre", "Stonecrafting"),
    WOODCUTTING = T("Abattage du bois", "Woodcutting"),
    CARPENTRY = T("Charpenterie", "Carpentry"),
    WOODCRAFT = T("Artisanat du bois", "Woodcrafting"),
    BOWYER = T("Fabrication d'arcs", "Bowmaking"),
    WOOD_BURNING = T("Charbon de bois", "Wood burning"),
    SMELT = T("Conduite des fours", "Furnace operation"),
    FORGE_WEAPON = T("Forge d'armes", "Weaponsmithing"),
    FORGE_ARMOR = T("Forge d'armures", "Armorsmithing"),
    FORGE_FURNITURE = T("Forge de meubles", "Metalsmithing"),
    METALCRAFT = T("Artisanat du métal", "Metalcrafting"),
    EXTRACT_STRAND = T("Extraction de fils", "Strand extraction"),
    CUTGEM = T("Taille des gemmes", "Gem cutting"),
    ENCRUSTGEM = T("Sertissage", "Gem setting"),
    GLASSMAKER = T("Verrerie", "Glassmaking"),
    POTTERY = T("Poterie", "Pottery"),
    GLAZING = T("Émaillage", "Glazing"),
    WEAVING = T("Tissage", "Weaving"),
    CLOTHESMAKING = T("Confection", "Clothesmaking"),
    SPINNING = T("Filage", "Spinning"),
    DYER = T("Teinture", "Dyeing"),
    SHEARING = T("Tonte", "Shearing"),
    TANNER = T("Tannage", "Tanning"),
    LEATHERWORK = T("Maroquinerie", "Leatherworking"),
    BONECARVE = T("Travail de l'os", "Bone carving"),
    PLANT = T("Culture des champs", "Growing"),
    HERBALISM = T("Herboristerie", "Herbalism"),
    BREWING = T("Brassage", "Brewing"),
    COOK = T("Cuisine", "Cooking"),
    MILLING = T("Meunerie", "Milling"),
    PROCESSPLANTS = T("Battage des plantes", "Threshing"),
    PRESSING = T("Pressage", "Pressing"),
    CHEESEMAKING = T("Fromagerie", "Cheesemaking"),
    MILK = T("Traite", "Milking"),
    BUTCHER = T("Boucherie", "Butchery"),
    BEEKEEPING = T("Apiculture", "Beekeeping"),
    ANIMALTRAIN = T("Dressage", "Animal training"),
    ANIMALCARE = T("Soin des animaux", "Animal caretaking"),
    TRAPPING = T("Piégeage", "Trapping"),
    GELD = T("Castration", "Gelding"),
    FISH = T("Pêche", "Fishing"),
    PROCESSFISH = T("Nettoyage du poisson", "Fish cleaning"),
    DISSECT_FISH = T("Dissection du poisson", "Fish dissection"),
    DIAGNOSE = T("Diagnostic", "Diagnosis"),
    SURGERY = T("Chirurgie", "Surgery"),
    SET_BONE = T("Remise des os", "Bone setting"),
    SUTURE = T("Suture", "Suturing"),
    DRESS_WOUNDS = T("Pansement", "Wound dressing"),
    MECHANICS = T("Mécanique", "Machinery"),
    SIEGECRAFT = T("Fabrication d'engins", "Siege engineering"),
    SIEGEOPERATE = T("Tir aux engins", "Siege operation"),
    OPERATE_PUMP = T("Pompage", "Pump operation"),
    SOAP_MAKING = T("Savonnerie", "Soapmaking"),
    LYE_MAKING = T("Lessive", "Lye making"),
    POTASH_MAKING = T("Potasse", "Potash making"),
    WAX_WORKING = T("Travail de la cire", "Wax working"),
    PAPERMAKING = T("Papeterie", "Papermaking"),
    BOOKBINDING = T("Reliure", "Bookbinding"),
    APPRAISAL = T("Estimation", "Appraisal"),
    ORGANIZATION = T("Organisation", "Organization"),
    RECORD_KEEPING = T("Tenue des registres", "Record keeping"),
}

-- Cases des élèves dans le bâtiment de 5 × 5, chacune sous son pupitre (voir art/universite.py).
PLACES = { { x = 1, y = 2 }, { x = 3, y = 2 }, { x = 0, y = 4 }, { x = 2, y = 4 }, { x = 4, y = 4 } }

MAX = 5                -- au-delà, seul le vrai travail fait progresser
PAR_INSTANT = 1 / 10   -- expérience par instant passé en place : environ une saison de zéro à MAX

-- Dans le jeu, passer du niveau n au suivant coûte 500 + 100 n, et le compteur repart de zéro.
local function cout(n) return 500 + 100 * n end
function gagner(niveau, exp, gain, max)   -- max : au-delà de l'université, pour un vrai travail
    local MAX = max or MAX
    if niveau >= MAX then return niveau, exp end
    exp = exp + gain
    while niveau < MAX and exp >= cout(niveau) do exp = exp - cout(niveau); niveau = niveau + 1 end
    if niveau >= MAX then exp = 0 end
    return niveau, exp
end
function progression(niveau, exp) return niveau >= MAX and 1 or math.min(1, exp / cout(niveau)) end

function jour_de_cours(jour) return jour % 2 == 0 end

-- e = { cours, alerte, service, besoin, bloque, disponible, tache, sur_place } -> action, état affiché.
-- Actions : 'appeler' (donner la tâche), 'guider' (en route), 'tenir' (en cours), 'liberer', 'rien'.
function decision(e)
    local non = e.alerte and 'alerte' or e.service and 'service' or e.besoin and 'en_pause' or e.bloque and 'bloque' or not e.cours and 'au_travail'
    if non then return e.tache and 'liberer' or 'rien', non end
    if e.tache then
        if e.sur_place then return 'tenir', 'en_cours' end
        return 'guider', 'en_chemin'
    end
    if e.disponible then return 'appeler', 'en_chemin' end
    return 'rien', 'occupe'
end
