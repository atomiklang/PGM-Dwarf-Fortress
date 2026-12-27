--@module = true
-- TradFr — Nom d'une marchandise précise (« flèche en cobalt », « viande de rat »). Aucun accès au jeu ici.
-- x = { cle, matiere = nom anglais, creature = nom anglais ou nil, plante = vrai/faux, objet = nom anglais ou nil } ; mot(anglais) rend le français.

local function de(s)   -- « de rat », « d'âne »
    local a = s:gsub('^[ÀàÂâ]', 'a'):gsub('^\195[\128-\158\160-\190]', 'e'):sub(1, 1):lower()
    return a:find('[aeiou]') and "d'" .. s or 'de ' .. s
end
local TISSUS = { silk = 'soie', wool = 'laine', hair = 'poil', yarn = 'laine', feather = 'plume' }
local PARTIES = { bone = 'os', shell = 'coquille', horn = 'corne', hoof = 'sabot', tooth = 'dent', ivory = 'ivoire', leather = 'cuir', pearl = 'perle', scale = 'écaille', chitin = 'chitine', nail = 'griffe', skin = 'peau' }

local function matiere(x, mot)
    local fr = mot(x.matiere)
    if fr ~= x.matiere or not x.creature then return fr end
    local partie = x.matiere:match('(%a+)$')
    local nom = PARTIES[partie] or TISSUS[partie]
    return nom and nom .. ' ' .. de(mot(x.creature)) or fr
end
function nom(x, francais, mot)
    local m = x.matiere:gsub('%s*%b[]', '')   -- étiquettes ajoutées par des mods
    if x.cle == 'crops' then m = m:gsub(' plant$', '') end
    if not francais then
        if x.cle == 'meat' then return (x.creature or m) .. ' meat' end
        if x.objet then return m .. ' ' .. x.objet end
        return m .. (x.cle == 'bars' and ' bars' or x.cle == 'cloth' and ' cloth' or '')
    end
    x = { cle = x.cle, matiere = m, creature = x.creature, objet = x.objet }
    local fr = matiere(x, mot)
    if x.cle == 'meat' then return 'viande ' .. de(mot(x.creature or m)) end
    if x.objet then return mot(x.objet) .. ' en ' .. fr end
    if x.cle == 'cloth' then return 'tissu ' .. de(fr) end
    return fr
end
