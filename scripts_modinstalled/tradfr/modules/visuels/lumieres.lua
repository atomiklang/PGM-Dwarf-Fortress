--@module = true
-- TradFr — Lumières dynamiques : pilote le plugin « pgm-lumieres » (Dynamic Lighting de Luca Sammartino,
-- licence MIT, https://github.com/LucaSammartino/open-source-dwarf-fortress-dynamic-lighting),
-- compilé par PGM pour Linux et Windows. Le plugin démarre éteint (patch PGM) : c'est ce module qui
-- l'allume et l'éteint. Si le mod Dynamic Lighting de Luca est lui-même actif, PGM le laisse faire.

local registre = reqscript('tradfr/socle/registre')

_fs = _fs or {
    lire = function(p) local f = io.open(p, 'r'); if not f then return nil end; local s = f:read('*a'); f:close(); return s end,
    ecrire = function(p, s)
        local f = io.open(p, 'w'); if not f then return false end
        f:write(s); f:close(); return true
    end,
}

local etat = { plugin = false, mod_luca = false, allume = false }

function diagnostic()
    return { plugin = etat.plugin, mod_luca = etat.mod_luca, allume = etat.allume }
end

-- Le plugin de Luca (nom « dflight ») est chargé : son mod est installé, on lui laisse la main.
local function mod_luca_actif()
    local _, res = dfhack.run_command_silent('dflight')
    return res == 0
end

-- Le plugin s'éteint de lui-même si le mod indiqué ici n'existe plus (convention de Luca).
local function noter_source()
    local hack = dfhack.getHackPath():gsub('/$', '')
    local dossier = hack .. '/data/pgm-lumieres'
    if dfhack.filesystem and dfhack.filesystem.mkdir_recursive then pcall(dfhack.filesystem.mkdir_recursive, dossier) end
    local source = dfhack.getModSourcePath and dfhack.getModSourcePath('tradfr')
    if source then _fs.ecrire(dossier .. '/source.txt', source) end
end

function demarrer()
    etat.mod_luca = mod_luca_actif()
    if etat.mod_luca then
        print('[TradFr] Le mod Dynamic Lighting de Luca est déjà actif : PGM laisse faire le sien.')
        return
    end
    -- plugin chargé = sa commande répond (DFHack refuse de charger un plugin d'une autre version)
    local _, res0 = dfhack.run_command_silent('pgm-lumieres')
    etat.plugin = res0 == 0
    if not etat.plugin then error('plugin pgm-lumieres absent ou refusé par DFHack (version différente) : relancez l\'installateur PGM') end
    noter_source()
    local sortie, res = dfhack.run_command_silent('enable', 'pgm-lumieres')
    if res ~= 0 then error('enable pgm-lumieres : ' .. tostring(sortie)) end
    etat.allume = true
end

function arreter()
    if etat.allume then
        etat.allume = false
        dfhack.run_command_silent('disable', 'pgm-lumieres')
    end
end

-- Réglages du volet 10. Le plugin les garde lui-même (dfhack-config) : la console et ce menu voient la même chose.
local PAS_COULEURS = 20
local LIBELLES = {
    camera = { fr = 'Caméra qui glisse', en = 'Smooth camera' },
    shadows = { fr = 'Ombres du soleil', en = 'Sun shadows' },
    grade  = { fr = 'Couleurs plus vives : %d %%', en = 'Richer colours: %d%%' },
}

-- { camera = bool, shadows = bool, grade = nombre } ; une clé absente = réglage indisponible sur cette machine.
local function lire_reglages()
    if not etat.allume then return {} end
    local sortie, res = dfhack.run_command_silent('pgm-lumieres')
    if res ~= 0 then return {} end
    sortie = tostring(sortie)
    local function bascule(mot)
        local v = sortie:match('%f[%a]' .. mot .. ' (%a+)')
        if v == 'on' then return true elseif v == 'off' then return false end
    end
    return { camera = bascule('camera'), shadows = bascule('sun shadows'), grade = tonumber(sortie:match('grade (%d+)%%')) }
end

-- Lignes du panneau d'options PGM.
function lignes_options()
    local r, l = lire_reglages(), {}
    for _, cle in ipairs({ 'camera', 'shadows' }) do
        if r[cle] ~= nil then
            local m = r[cle] and '[X] ' or '[ ] '
            l[#l+1] = { lumieres = cle, texte = { fr = m .. LIBELLES[cle].fr, en = m .. LIBELLES[cle].en } }
        end
    end
    if r.grade then
        l[#l+1] = { lumieres = 'grade', texte = { fr = LIBELLES.grade.fr:format(r.grade) .. '  (Entrée : suivant)',
                                                  en = LIBELLES.grade.en:format(r.grade) .. '  (Enter: next)' } }
    end
    return l
end

-- Bascule la caméra ou les ombres, ou passe les couleurs au palier suivant (après 100 : 0). Faux si le réglage est refusé.
function changer(cle)
    local v = lire_reglages()[cle]
    if v == nil then return false end
    local valeur
    if cle == 'grade' then
        valeur = v >= 100 and 0 or math.min(100, (math.floor(v / PAS_COULEURS) + 1) * PAS_COULEURS)
        valeur = ('%d'):format(valeur)
    else
        valeur = v and 'off' or 'on'
    end
    local _, res = dfhack.run_command_silent('pgm-lumieres', cle, valeur)
    return res == 0
end

registre.enregistrer({
    id = 'lumieres', volet = 'visuels',
    nom = { fr = 'Lumières dynamiques (Luca)', en = 'Dynamic lighting (Luca)' },
    demarrer = demarrer,
    arreter = arreter,
})
