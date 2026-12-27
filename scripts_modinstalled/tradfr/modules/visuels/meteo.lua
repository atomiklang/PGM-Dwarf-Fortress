--@module = true
-- TradFr — Météo unifiée. pgm-lumieres (Luca, toujours fourni avec PGM) fait l'eau, la pluie et la neige
-- qui tombent, le brouillard, le jour et la nuit, les halos et le magma. pgm-visuel (PGM) ne contient
-- plus que ce que Luca n'a pas : neige au sol, éclairs, givre, sol mouillé, glace, herbe, teinte du sol,
-- miasme, pentes, aquifères et magma sous les pieds, impacts, alerte d'éboulement.

local registre = reqscript('tradfr/socle/registre')

local etat = { plugin = false, allume = false }

function diagnostic() return { plugin = etat.plugin, allume = etat.allume } end

function demarrer()
    local _, res0 = dfhack.run_command_silent('pgm-visuel')
    etat.plugin = res0 == 0
    if not etat.plugin then error('plugin pgm-visuel absent ou refusé par DFHack : relancez l\'installateur PGM') end
    local sortie, res = dfhack.run_command_silent('enable', 'pgm-visuel')
    if res ~= 0 then error('enable pgm-visuel : ' .. tostring(sortie)) end
    etat.allume = true
end

function arreter()
    if etat.allume then
        etat.allume = false
        dfhack.run_command_silent('disable', 'pgm-visuel')
    end
end

registre.enregistrer({
    id = 'meteo', volet = 'visuels',
    nom = { fr = 'M\195\169t\195\169o et effets PGM', en = 'Weather and PGM effects' },
    demarrer = demarrer,
    arreter = arreter,
})
