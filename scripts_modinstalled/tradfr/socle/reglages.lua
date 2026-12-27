--@module = true
-- TradFr — réglages du joueur (dfhack-config/tradfr/reglages.json).
-- Un fichier absent ou abîmé ne plante jamais : on repart des valeurs par défaut
-- et on réécrit un fichier propre. La langue par défaut vient de l'installateur.

local registre = reqscript('tradfr/socle/registre')

-- Accès disque et JSON, remplaçables pour les tests.
_fs = _fs or {
    lire = function(p)
        local f = io.open(p, 'r'); if not f then return nil end
        local s = f:read('*a'); f:close(); return s
    end,
    ecrire = function(p, s)
        local dossier = p:match('^(.*)/[^/]*$')
        if dossier and dfhack.filesystem then dfhack.filesystem.mkdir_recursive(dossier) end
        -- écriture atomique : fichier temporaire puis renommage
        local tmp = p .. '.tmp'
        local f = io.open(tmp, 'w'); if not f then return false end
        f:write(s); f:close()
        os.remove(p)
        return os.rename(tmp, p) and true or false
    end,
}
local function J() return _json or require('json') end

local LANGUES = { fr = true, en = true }
-- Réglages qui ne prennent effet qu'au prochain lancement du jeu (la langue change à chaud).
local AU_REDEMARRAGE = {}

local donnees = { modules = {} }

-- Remplacé par le point d'entrée : tant que le socle n'a pas démarré (pas d'installateur),
-- choisir un module ne le démarre pas.
socle_demarre = socle_demarre or function() return false end

local function chemin() return dfhack.getDFPath() .. '/dfhack-config/tradfr/reglages.json' end

local function langue_installateur()
    local s = _fs.lire(dfhack.getDFPath() .. '/tradfr/langue-defaut')
    s = s and s:match('^%s*(%a+)')
    return (s and LANGUES[s]) and s or 'en'
end

local function enregistrer_fichier()
    local ok, texte = pcall(J().encode, donnees)
    if ok then _fs.ecrire(chemin(), texte) end
end

local function nettoyer(brut)
    local propre = { modules = {} }
    if type(brut) ~= 'table' then return propre, true end
    if type(brut.modules) == 'table' then
        for id, v in pairs(brut.modules) do
            if type(id) == 'string' and type(v) == 'boolean' then propre.modules[id] = v end
        end
    end
    if LANGUES[brut.langue] then propre.langue = brut.langue end
    for k, v in pairs(brut) do
        if k ~= 'modules' and k ~= 'langue' and (type(v) == 'number' or type(v) == 'boolean') then
            propre[k] = v
        end
    end
    return propre, false
end

function charger()
    local texte = _fs.lire(chemin())
    local abime = false
    if texte then
        local ok, brut = pcall(J().decode, texte)
        if ok then donnees, abime = nettoyer(brut) else donnees, abime = { modules = {} }, true end
    else
        donnees = { modules = {} }
    end
    if abime then
        dfhack.printerr('[TradFr] réglages illisibles : retour aux valeurs par défaut.')
        enregistrer_fichier()
    end
end

function lire(cle, defaut)
    local v = donnees[cle]
    if v == nil then return defaut end
    return v
end

local function G(k) return (_getenv or os.getenv)(k) end

-- Langue en vigueur : celle du crochet de traduction (il bascule à chaud).
-- Sans crochet : le choix enregistré, sinon celui de l'installateur.
function langue()
    local en = G('TRADFR_EN')
    if en == '1' then return 'en' elseif en == '0' then return 'fr' end
    return donnees.langue or langue_installateur()
end

-- Gardé pour le panneau (même valeur depuis que la langue change à chaud).
function langue_choisie() return langue() end

-- Enregistre un réglage. Renvoie true si le changement demande de relancer le jeu.
function ecrire(cle, valeur)
    if cle == 'langue' and not LANGUES[valeur] then return false end
    donnees[cle] = valeur
    enregistrer_fichier()
    return AU_REDEMARRAGE[cle] == true
end

-- Supprime du fichier les lignes des modules qui n'existent plus.
-- connus : table id -> true (tous les modules enregistrés).
function nettoyer_inconnus(connus)
    local change = false
    for id in pairs(donnees.modules) do
        if not connus[id] then donnees.modules[id] = nil; change = true end
    end
    if change then enregistrer_fichier() end
end

function module_actif(id)
    local v = donnees.modules[id]
    if v ~= nil then return v end
    -- jamais choisi par le joueur : allumé, sauf là où le pack de mods fait déjà ce travail
    local m = registre.modules[id]
    return not (m and m.def.eteint and m.def.eteint())
end

-- Le joueur (dés)active un module. Renvoie true si l'effet attend un redémarrage ;
-- sinon le registre l'applique tout de suite.
function module_choisir(id, actif)
    donnees.modules[id] = actif and true or false
    enregistrer_fichier()
    local m = registre.modules[id]
    if m and m.def.redemarrage then return true end
    if not socle_demarre() then return false end
    if actif then registre.activer(id) else registre.desactiver(id) end
    return false
end
