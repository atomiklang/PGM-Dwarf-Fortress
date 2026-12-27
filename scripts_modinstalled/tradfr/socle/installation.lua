--@module = true
-- TradFr — l'installateur est obligatoire. Il pose tradfr/installe.json
-- ({ "version": 200, ... }). Sans ce marqueur, aucun module ne démarre.

VERSION_MIN = 200

_fs = _fs or {
    lire = function(p)
        local f = io.open(p, 'r'); if not f then return nil end
        local s = f:read('*a'); f:close(); return s
    end,
}
local function J() return _json or require('json') end

function ok()
    local texte = _fs.lire(dfhack.getDFPath() .. '/tradfr/installe.json')
    if not texte then return false end
    local r, d = pcall(J().decode, texte)
    return r and type(d) == 'table' and type(d.version) == 'number' and d.version >= VERSION_MIN
end

local MESSAGES = {
    fr = "TradFr n'est pas installé. Lancez l'installateur PGM, puis relancez le jeu.",
    en = 'TradFr is not installed. Run the PGM installer, then restart the game.',
}

function message(langue) return MESSAGES[langue] or MESSAGES.en end
