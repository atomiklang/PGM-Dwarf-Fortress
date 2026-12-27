-- PGM : active Multi-Hauling une seule fois par forteresse, réglage prudent pour les FPS.
-- Ne fait rien si le mod n'est pas dans le monde, ni si le joueur l'a déjà réglé lui-même.
local KEY = 'pgm/multihaul-auto'
if not dfhack.isMapLoaded() or not dfhack.findScript('multihaul') then return end
local done = dfhack.persistent.getSiteData(KEY, {})
if done.applied then return end
local ok, res = pcall(dfhack.run_command, 'multihaul', 'enable',
    '--autowheelbarrows', 'off', '--mode', 'sametype', '--radius', '10', '--max-items', '10')
if ok and res == 0 then
    dfhack.persistent.saveSiteData(KEY, {applied = true})
    print('PGM : Multi-Hauling activé (brouettes automatiques désactivées).')
else
    dfhack.printerr('PGM : Multi-Hauling non activé : ' .. tostring(res))
end
