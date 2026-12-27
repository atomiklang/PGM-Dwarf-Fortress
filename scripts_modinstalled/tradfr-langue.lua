-- tradfr-langue fr | en | (rien = basculer) : change la langue de la traduction à chaud.
local M = reqscript('tradfr/modules/traduction')
local arg = ({...})[1]
if not M.basculer(arg) then
    dfhack.printerr('[TradFr] traduction indisponible (crochet absent) ou langue inconnue : ' .. tostring(arg))
else
    print('[TradFr] langue demandée : ' .. (M.langue_affichee() or '?'))
end
