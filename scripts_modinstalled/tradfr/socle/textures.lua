--@module = true
-- TradFr — chargeur de textures unique. Chaque feuille (art/<nom>.png du mod)
-- est chargée une seule fois. Fichier absent ou abîmé : nil et un seul avertissement.

local cache = {}      -- nom -> liste de texpos, ou false si introuvable

local function dossier_art()
    local info = dfhack.getModInfo and dfhack.getModInfo('tradfr')   -- peut manquer selon la version
    if info and info.path then return info.path .. '/art/' end
    return dfhack.getDFPath() .. '/data/installed_mods/tradfr/art/'
end

_existe = _existe or function(p)
    return dfhack.filesystem and dfhack.filesystem.exists(p) or false
end

function feuille(nom, l, h)
    local c = cache[nom]
    if c ~= nil then return c or nil end
    -- d'abord les images posées avec les scripts dans le dossier du jeu : la copie du mod gardée par un monde peut être plus vieille
    local chemin = dfhack.getDFPath() .. '/tradfr/' .. nom .. '.png'
    if not _existe(chemin) then chemin = dossier_art() .. nom .. '.png' end
    local tex
    if _existe(chemin) then
        local ok, r = pcall(dfhack.textures.loadTileset, chemin, l, h, true)
        if ok and type(r) == 'table' and #r > 0 then tex = r
        else dfhack.printerr(('[TradFr] texture « %s » illisible : %s'):format(nom, tostring(r))) end
    else
        dfhack.printerr(('[TradFr] texture « %s » introuvable (%s)'):format(nom, chemin))
    end
    cache[nom] = tex or false
    return tex
end

-- Pour un rechargement complet des graphismes.
function oublier() cache = {} end
