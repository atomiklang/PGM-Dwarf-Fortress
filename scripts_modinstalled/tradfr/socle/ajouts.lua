--@module = true
-- TradFr — dossier « PGM - Ajouts » : le joueur y dépose ses polices (Polices/) et ses musiques
-- (Musiques/). Le mod les détecte, les convertit si besoin et les propose dans ses réglages.

local LISEZMOI = [[
PGM - Ajouts

FR : déposez ici vos ajouts personnels, puis choisissez-les dans les réglages PGM.
  Polices/  : une police PNG (grille de 16 x 16 caractères) ou TTF / OTF (convertie par PGM).
  Musiques/ : vos musiques, ajoutées à celles du jeu.
Le changement de police prend effet au prochain lancement du jeu.

EN: drop your own additions here, then pick them in the PGM settings.
  Polices/  (fonts): a PNG font (16 x 16 character grid) or a TTF / OTF font (converted by PGM).
  Musiques/ (music): your own tracks, added to the game's music.
A font change takes effect the next time you start the game.
]]

_racine = nil   -- tests : dossier racine forcé

-- Dossier des données du jeu (prefs, save, mods) : Linux XDG, Windows APPDATA, sinon dossier du jeu.
function racine()
    if _racine then return _racine end
    local fs = dfhack.filesystem
    local xdg = os.getenv('XDG_DATA_HOME') or (os.getenv('HOME') and os.getenv('HOME') .. '/.local/share')
    local cands = {}
    if xdg then cands[#cands + 1] = xdg .. '/Bay 12 Games/Dwarf Fortress' end
    if os.getenv('APPDATA') then cands[#cands + 1] = os.getenv('APPDATA') .. '/Bay 12 Games/Dwarf Fortress' end
    for _, d in ipairs(cands) do if fs.isdir(d .. '/prefs') then return d end end
    return dfhack.getDFPath()
end

-- Chemin de « PGM - Ajouts/<sous> », créé (avec le LISEZMOI) s'il manque.
function dossier(sous)
    local fs = dfhack.filesystem
    local base = racine() .. '/PGM - Ajouts'
    local d = base .. '/' .. sous
    if not fs.isdir(d) then fs.mkdir_recursive(d) end
    if not fs.isdir(d) then return nil end
    local lm = base .. '/LISEZMOI - README.txt'
    if not fs.isfile(lm) then local f = io.open(lm, 'wb'); if f then f:write(LISEZMOI); f:close() end end
    return d
end

-- Fichiers de « PGM - Ajouts/<sous> » dont l'extension est dans la liste, triés par nom.
function lister(sous, extensions)
    local d = dossier(sous)
    local res = {}
    if not d then return res end
    local ok_ext = {}
    for _, e in ipairs(extensions) do ok_ext[e:lower()] = true end
    for _, f in ipairs(dfhack.filesystem.listdir(d) or {}) do
        local nom, ext = f:match('^(.+)%.([^.]+)$')
        if nom and ok_ext[ext:lower()] and dfhack.filesystem.isfile(d .. '/' .. f) then
            res[#res + 1] = { nom = nom, ext = ext:lower(), chemin = d .. '/' .. f }
        end
    end
    table.sort(res, function(a, b) return a.nom:lower() < b.nom:lower() end)
    return res
end
