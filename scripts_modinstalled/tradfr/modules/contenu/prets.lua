--@module = true
-- TradFr — Prêt chez un peuple ami : un seul à la fois, versé en pièces de ce peuple, remboursé avec ce qui est au dépôt.
-- 10 % d'intérêt par an, comptés par saison commencée. Appelé une fois par jour par le module Royaume.

local C = reqscript('tradfr/modules/contenu/commerce')
local N = reqscript('tradfr/modules/contenu/nouvelles')
local CLE = 'tradfr/prets'
DUREE, RAPPEL, OUBLI = 672, 28, 1008   -- jours : deux ans pour rendre, rappel, trois ans sans prêt après un manquement
AMI, RENDU, MANQUE = 20, 8, -60        -- relation demandée, puis effets sur elle
local PART, MAXIMUM, MINIMUM = 0.1, 20000, 100   -- du dixième de la richesse du fort à vingt mille
memoire = {
    lire = function() return dfhack.persistent.getWorldData(CLE) end,
    garder = function(v) dfhack.persistent.saveWorldData(CLE, v) end,
}

-- Calculs -----------------------------------------------------------------------------------------------------------
-- Trois sommes proposées : petite, moyenne, grande. Liste vide si le fort est trop pauvre.
function sommes(richesse)
    local max = math.min(MAXIMUM, math.floor(richesse * PART / 50) * 50)
    if max < MINIMUM then return {} end
    local r = {}
    for _, p in ipairs({ 0.25, 0.5, 1 }) do
        local s = math.max(MINIMUM, math.floor(max * p / 50) * 50)
        if s ~= r[#r] then r[#r + 1] = s end
    end
    return r
end
function a_rendre(capital, jours)
    local saisons = math.max(1, math.ceil(jours / 84))
    return capital + math.ceil(capital * saisons / 40)
end

-- Mémoire -----------------------------------------------------------------------------------------------------------
local E
function oublier() E = nil end
local function entier(x) x = tonumber(x); return x and math.floor(x) end
local function etat()
    if E then return E end
    local ok, m = pcall(memoire.lire)
    m = ok and type(m) == 'table' and m or {}
    local p = type(m.pret) == 'table' and m.pret or {}
    E = { defaut = entier(m.defaut) }
    if entier(p.civ) and entier(p.capital) and entier(p.depuis) then E.pret = { civ = entier(p.civ), capital = entier(p.capital), depuis = entier(p.depuis), rappele = p.rappele == true } end
    return E
end
local function garder() memoire.garder({ pret = E.pret, defaut = E.defaut }) end

-- Le prêt en cours : { civ, capital, depuis, du, reste (jours) }, nil sinon.
function en_cours()
    local p = etat().pret
    if not p then return nil end
    local j = acces.date()
    return { civ = p.civ, capital = p.capital, depuis = p.depuis, du = a_rendre(p.capital, j - p.depuis), reste = p.depuis + DUREE - j }
end

local function T(fr, en) return { fr = fr, en = en } end
local ANNONCES = {
    verse = { fr = '%s vous prête %d de valeur en pièces. À rendre avant deux ans, avec 10 % d\'intérêt par an.', en = '%s lends you %d worth of coins. Repay within two years, with 10% interest a year.', couleur = 10 },
    rappel = { fr = 'Prêt de %s : %d à rendre dans moins d\'un mois.', en = 'Loan from %s: %d due in less than a month.', couleur = 14, grave = true },
    rendu = { fr = 'Prêt rendu à %s : %d.', en = 'Loan repaid to %s: %d.', couleur = 10 },
    manque = { fr = 'Vous n\'avez pas rendu à %s les %d prêtés. Votre relation s\'effondre, et plus personne ne vous prêtera avant trois ans.', en = 'You did not repay %s the %d you owed. Your relations collapse, and nobody will lend to you for three years.', couleur = 12, grave = true },
    guerre = { fr = 'La guerre avec %s efface votre dette de %d.', en = 'War with %s wipes out your debt of %d.', couleur = 7 },
}
local function dire(quoi, civ, n)
    local a, nom = ANNONCES[quoi], acces.nom(civ)
    N.publier('commerce', (a[acces.langue()] or a.en):gsub('%%[sd]', function(x) return x == '%s' and nom or tostring(n) end), a.couleur, a.grave)
end

-- Les sommes que nos comptes permettent de demander : la plus petite d'abord.
function proposees()
    local r, n = sommes(acces.richesse()), acces.droits().sommes
    for i = #r, n + 1, -1 do r[i] = nil end
    return r
end
-- Pourquoi ce voisin ne prête pas ({ fr, en }), nil s'il veut bien.
function refus(v)
    local e = etat()
    if e.pret then return T('Rendez d\'abord le prêt en cours.', 'Repay the current loan first.') end
    if e.defaut and acces.date() - e.defaut < OUBLI then return T('Vous n\'avez pas rendu votre dernier prêt : personne ne vous fait confiance.', 'You never repaid your last loan: nobody trusts you.') end
    if not v or v.note < AMI then return T('Ce peuple ne prête qu\'à ses amis : relation de ' .. AMI .. ' au moins.', 'These people only lend to friends: relation of ' .. AMI .. ' or more.') end
    if #sommes(acces.richesse()) == 0 then return T('Votre fort est encore trop pauvre pour emprunter.', 'Your fort is still too poor to borrow.') end
    if acces.droits().sommes == 0 then return acces.pourquoi(2) end   -- personne ne prête à un fort qui ne sait pas ce qu'il possède
end
function emprunter(v, somme)
    local non = refus(v)
    if non then return false, non end
    local permis = false
    for _, s in ipairs(proposees()) do permis = permis or s == somme end
    if not permis then return false, T('Cette somme n\'est plus proposée.', 'This amount is no longer offered.') end
    local verse = acces.pieces(v.civ, somme)
    if not verse or verse < 1 then return false, T('Personne au fort pour recevoir les pièces.', 'Nobody at the fort to receive the coins.') end
    etat().pret = { civ = v.civ, capital = verse, depuis = acces.date(), rappele = false }
    garder()
    acces.apprendre()
    dire('verse', v.civ, verse)
    return true, T('Les pièces sont au dépôt.', 'The coins are at the depot.')
end
function rembourser()
    local p = en_cours()
    if not p then return false end
    local _, ids, _, rendu = C.payer_avec(p.du)
    if not ids then return false, T('Le dépôt ne contient pas assez pour rendre le prêt.', 'The depot does not hold enough to repay the loan.') end
    C.acces.donner(ids, rendu)
    etat().pret = nil
    garder()
    acces.apprendre()
    acces.relation(p.civ, 'pret', RENDU)
    dire('rendu', p.civ, p.du)
    return true, T('Prêt rendu.', 'Loan repaid.')
end

function jour()
    local p = en_cours()
    if not p then return end
    local e = etat()
    if acces.en_guerre(p.civ) then e.pret = nil; garder(); dire('guerre', p.civ, p.du)
    elseif p.reste < 0 then
        e.pret, e.defaut = nil, acces.date()
        garder()
        acces.relation(p.civ, 'pret_manque', MANQUE)
        dire('manque', p.civ, p.du)
    elseif p.reste <= RAPPEL and not e.pret.rappele then e.pret.rappele = true; garder(); dire('rappel', p.civ, p.du) end
end

-- Accès au jeu (remplacé dans les tests) --------------------------------------------------------------------------
acces = {
    date = function() return (C.acces.date()) end,
    nom = function(civ) return C.acces.nom(civ) end,
    langue = function() return C.acces.langue() end,
    en_guerre = function(civ) return C.acces.en_guerre(civ) end,
    relation = function(civ, motif, de) C.acces.relation(civ, motif, de) end,
}
local function postes() return reqscript('tradfr/modules/contenu/postes') end
function acces.droits() return (postes().droits('prets')) end
function acces.pourquoi(rang) return postes().pourquoi('prets', rang) end
function acces.apprendre() postes().apprendre('prets') end
function acces.richesse() return df.global.plotinfo.tasks.wealth.total end
-- Pose au dépôt des pièces frappées par ce peuple, pour cette valeur. Rend la valeur vraiment versée, nil si personne n'est là.
function acces.pieces(civ, valeur)
    local porteur = dfhack.units.getCitizens(true)[1]
    if not porteur then return nil end
    local metal = dfhack.matinfo.find('INORGANIC:' .. (valeur >= 300 and 'GOLD' or valeur >= 60 and 'SILVER' or 'COPPER')) or dfhack.matinfo.find('INORGANIC:GOLD')
    local lots = df.global.world.coin_batches.all
    lots:insert('#', { new = true, year = df.global.cur_year, mat_type = metal.type, mat_index = metal.index, entity = civ, ruler = -1 })
    local lot, verse = #lots - 1, 0
    for _, f in ipairs({ 'image_front', 'image_back' }) do lots[lot][f].id, lots[lot][f].subid = -1, -1 end
    local lieu = C.acces.lieu()
    while verse < valeur do
        local o = dfhack.items.createItem(porteur, df.item_type.COIN, -1, metal.type, metal.index)[1]
        if not o then break end
        o.coin_batch = lot
        o:setStackSize(500)
        local plein = dfhack.items.getValue(o)
        if plein < 1 then dfhack.items.remove(o); break end
        if plein > valeur - verse then o:setStackSize(math.min(500, math.ceil(500 * (valeur - verse) / plein))) end
        verse = verse + math.max(1, dfhack.items.getValue(o))
        if lieu then dfhack.items.moveToGround(o, lieu) end
    end
    return verse
end
