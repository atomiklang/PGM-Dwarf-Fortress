--@module = true
-- TradFr — horloge unique. Une seule boucle dfhack.timeout distribue les ticks
-- aux modules actifs, chacun à son intervalle (en frames, 1 par défaut).

local registre = reqscript('tradfr/socle/registre')

local en_marche = false
local vues = 0   -- affichages depuis le dernier battement
local frame = 0
_dernier_battement = 0

function battre(n)
    for _, def in ipairs(registre.actifs()) do
        if def.tick then
            local iv = def.intervalle or 1
            if n % iv == 0 then registre.appeler(def.id, 'tick', n) end
        end
    end
end

local function boucle()
    if not en_marche then return end
    frame = frame + 1
    _dernier_battement = frame
    vues = 0
    local ok, err = pcall(battre, frame)
    if not ok then dfhack.printerr('[TradFr] horloge : ' .. tostring(err)) end
    dfhack.timeout(1, 'frames', boucle)
end

function demarrer()
    if en_marche then return end
    en_marche = true
    dfhack.timeout(1, 'frames', boucle)
end

function arreter() en_marche = false end

-- Appelé par la couche à chaque affichage : si la boucle s'est arrêtée (minuterie
-- annulée au déchargement d'un monde), on la relance.
function surveiller(_)
    if not en_marche then return end
    vues = vues + 1
    if frame - _dernier_battement > 120 or vues > 120 then
        _dernier_battement = frame
        vues = 0
        dfhack.timeout(1, 'frames', boucle)
    end
end
