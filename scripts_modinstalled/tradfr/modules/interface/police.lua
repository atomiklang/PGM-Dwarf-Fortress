--@module = true
-- TradFr — Police au choix : police du jeu, Recursive Mono (licence libre OFL, voir police/OFL-Recursive.txt)
-- ou une police du joueur déposée dans « PGM - Ajouts/Polices » (PNG en grille 16 x 16, ou TTF/OTF converti
-- par le plugin pgm-polices). La police choisie est copiée dans data/art et déclarée dans prefs/init.txt ;
-- le changement prend effet au prochain lancement du jeu. Une police invalide n'est jamais appliquée.

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')
local ajouts = reqscript('tradfr/socle/ajouts')

NOM = 'pgm_recursive.png'
NOM_PERSO = 'pgm_police.png'
local JETONS = { 'FONT', 'FULLFONT', 'BASIC_FONT' }
local NOS = { NOM, NOM_PERSO }
local EXT = { 'png', 'ttf', 'otf' }

function fichier_lire(f) local h = io.open(f, 'rb'); if not h then return end; local s = h:read('*a'); h:close(); return s end
function fichier_ecrire(f, s) local h = io.open(f, 'wb'); if not h then return false end; h:write(s); h:close(); return true end

function source()
    local ok, sm = pcall(require, 'script-manager')
    local d = ok and sm.getModSourcePath and sm.getModSourcePath('tradfr')
    local f = d and (d .. '/police/' .. NOM)
    if f and dfhack.filesystem.isfile(f) then return f end
end

-- Linux : ~/.local/share/Bay 12 Games/... ; Windows : %APPDATA% ou dossier du jeu
function init_prefs()
    local cands = {}
    local xdg = os.getenv('XDG_DATA_HOME') or (os.getenv('HOME') and os.getenv('HOME') .. '/.local/share')
    if xdg then cands[#cands + 1] = xdg .. '/Bay 12 Games/Dwarf Fortress/prefs/init.txt' end
    if os.getenv('APPDATA') then cands[#cands + 1] = os.getenv('APPDATA') .. '/Bay 12 Games/Dwarf Fortress/prefs/init.txt' end
    cands[#cands + 1] = dfhack.getDFPath() .. '/prefs/init.txt'
    for _, f in ipairs(cands) do if dfhack.filesystem.isfile(f) then return f end end
end

-- Texte de prefs/init.txt sans nos lignes de police, puis avec celles de `nom` (true = Recursive, false/nil = aucune).
function avec_police(s, nom)
    if nom == true then nom = NOM end
    s = '\n' .. s   -- un jeton en toute première ligne est retiré comme les autres
    for _, n in ipairs(NOS) do
        for _, j in ipairs(JETONS) do s = s:gsub('\r?\n%[' .. j .. ':' .. n:gsub('%.', '%%.') .. '%]', '') end
    end
    s = s:sub(2)
    if nom then
        if not s:match('\n$') then s = s .. '\n' end
        for _, j in ipairs(JETONS) do s = s .. '[' .. j .. ':' .. nom .. ']\n' end
    end
    return s
end

local function T(fr, en) return { fr = fr, en = en } end

-- En-tête d'un PNG de police : signature, puis largeur et hauteur divisibles par 16 (cases de 6 à 64 px).
function png_valide(d)
    if not d or #d < 24 or d:sub(1, 8) ~= '\137PNG\r\n\26\n' or d:sub(13, 16) ~= 'IHDR' then return false end
    local function u32(o) local a, b, c, e = d:byte(o, o + 3); return ((a * 256 + b) * 256 + c) * 256 + e end
    local l, h = u32(17), u32(21)
    return l % 16 == 0 and h % 16 == 0 and l >= 96 and h >= 96 and l <= 1024 and h <= 1024
end

-- Le plugin de conversion répond-il ? (3 = commande inconnue pour DFHack)
function plugin_present()
    local _, res = dfhack.run_command_silent('pgm-polices')
    return res ~= 3
end

-- Choix proposés : { id, nom } — 'jeu', 'recursive', puis 'perso:<nom>' pour chaque police du dossier.
function choix()
    local c = { { id = 'jeu', nom = T('Police du jeu', 'Game font') }, { id = 'recursive', nom = T('Recursive PGM', 'PGM Recursive') } }
    for _, f in ipairs(ajouts.lister('Polices', EXT)) do c[#c + 1] = { id = 'perso:' .. f.nom, nom = f.nom, fichier = f } end
    return c
end

local function ecrire_prefs(nom)
    local prefs = init_prefs()
    if not prefs then return false, T('prefs/init.txt introuvable', 'prefs/init.txt not found') end
    local s = fichier_lire(prefs) or ''
    local nouveau = avec_police(s, nom)
    if nouveau ~= s and not fichier_ecrire(prefs, nouveau) then return false, T('écriture de prefs/init.txt impossible', 'cannot write prefs/init.txt') end
    return true
end

-- Applique une police ; renvoie true, ou false et un message { fr, en }. En cas de refus, rien ne change.
function appliquer(id)
    if id == 'jeu' then return ecrire_prefs(nil) end
    local art = dfhack.getDFPath() .. '/data/art/'
    if id == 'recursive' then
        local src = source()
        local donnees = src and fichier_lire(src)
        if not donnees then return false, T('fichier ' .. NOM .. ' absent du mod', NOM .. ' missing from the mod') end
        if fichier_lire(art .. NOM) ~= donnees and not fichier_ecrire(art .. NOM, donnees) then return false, T('copie impossible', 'copy failed') end
        return ecrire_prefs(NOM)
    end
    local f
    for _, c in ipairs(choix()) do if c.id == id then f = c.fichier end end
    if not f then return false, T('police introuvable dans PGM - Ajouts/Polices', 'font not found in PGM - Ajouts/Polices') end
    if f.ext == 'png' then
        local d = fichier_lire(f.chemin)
        if not png_valide(d) then return false, T('police refusée : il faut une image PNG en grille de 16 x 16 cases', 'font refused: a PNG with a 16 x 16 grid is needed') end
        if not fichier_ecrire(art .. NOM_PERSO, d) then return false, T('copie impossible', 'copy failed') end
    else
        if not plugin_present() then return false, T('le plugin pgm-polices est absent : relancez l\'installateur PGM', 'the pgm-polices plugin is missing: run the PGM installer again') end
        local sortie, res = dfhack.run_command_silent('pgm-polices', 'convertir', f.chemin, art .. NOM_PERSO)
        if res ~= 0 then return false, T('conversion refusée : ' .. tostring(sortie), 'conversion refused: ' .. tostring(sortie)) end
    end
    return ecrire_prefs(NOM_PERSO)
end

function actuelle() return reglages.lire('police', 'recursive') end

-- Passe à la police suivante de la liste et l'applique ; renvoie ok, message.
function suivante()
    local c, cur = choix(), actuelle()
    local i = 1
    for k, x in ipairs(c) do if x.id == cur then i = k end end
    local id = c[i % #c + 1].id
    local ok, msg = appliquer(id)
    if ok then reglages.ecrire('police', id) end
    return ok, msg
end

registre.enregistrer({
    id = 'police', volet = 'interface', redemarrage = true,
    nom = { fr = 'Police au choix', en = 'Font choice' },
    demarrer = function()
        local ok, msg = appliquer(actuelle())
        if not ok then   -- police perso disparue ou refusée : retour à Recursive, choix enregistré
            if msg then dfhack.printerr('[TradFr] police : ' .. msg.fr) end
            if actuelle() ~= 'recursive' and appliquer('recursive') then reglages.ecrire('police', 'recursive') end
        end
    end,
    arreter = function() appliquer('jeu') end,
})
