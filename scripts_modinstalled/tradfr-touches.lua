-- TradFr : réglage des lettres du module « touches ».
-- tradfr-touches                         -> état
-- tradfr-touches decaler gauche|centre|droite|haut|survol <n>
local T = reqscript('tradfr/modules/touches')
local args = { ... }
local n = tonumber(args[3])
if args[1] == 'decaler' and T.reglages[args[2] or ''] ~= nil and n and n == math.floor(n) then
    T.reglages[args[2]] = math.floor(n)
    T.ecrire_reglages()
    T.recharger()
    print(('tradfr-touches : %s = %d'):format(args[2], T.reglages[args[2]]))
else
    local r = T.reglages
    print(('tradfr-touches : gauche %d, centre %d, droite %d, haut %d, survol %d'):format(r.gauche, r.centre, r.droite, r.haut, r.survol))
    print('  exemple : tradfr-touches decaler centre 1   |   tradfr-touches decaler haut -1')
end
