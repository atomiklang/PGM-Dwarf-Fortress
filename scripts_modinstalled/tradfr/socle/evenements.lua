--@module = true
-- TradFr — événements du jeu (monde ou carte chargés, déchargés…) transmis aux modules actifs.
-- Un seul crochet onStateChange pour tout TradFr ; chaque module reçoit def.evenement(code)
-- sous le registre : une erreur le coupe, les autres continuent.

local registre = reqscript('tradfr/socle/registre')

function diffuser(code)
    for _, def in ipairs(registre.actifs()) do
        if def.evenement then registre.appeler(def.id, 'evenement', code) end
    end
end

function brancher()
    dfhack.onStateChange.tradfr_socle = function(code)
        local ok, err = pcall(diffuser, code)
        if not ok then dfhack.printerr('[TradFr] événements : ' .. tostring(err)) end
    end
end
