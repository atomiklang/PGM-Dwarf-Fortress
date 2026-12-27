--@module = true
-- TradFr — Animations : pilote le plugin « pgm-animations » (démarche et gestes de travail PGM, dérivé du
-- module smooth-movement de DFHack, licence Zlib). Le plugin démarre éteint : ce module l'allume et l'éteint.
-- Si le smooth-movement officiel est actif, le plugin refuse : PGM le laisse faire sans erreur.

local registre = reqscript('tradfr/socle/registre')

local etat = { plugin = false, concurrent = false, allume = false }

function diagnostic()
    return { plugin = etat.plugin, concurrent = etat.concurrent, allume = etat.allume }
end

function demarrer()
    etat.concurrent = false
    local _, res0 = dfhack.run_command_silent('pgm-animations')
    etat.plugin = res0 == 0
    if not etat.plugin then error('plugin pgm-animations absent ou refusé par DFHack (version différente) : relancez l\'installateur PGM') end
    local sortie, res = dfhack.run_command_silent('enable', 'pgm-animations')
    if res ~= 0 then
        if tostring(sortie):find('smooth%-movement') then
            etat.concurrent = true
            print('[TradFr] smooth-movement (DFHack) est actif : PGM laisse ses animations éteintes.')
            return
        end
        error('enable pgm-animations : ' .. tostring(sortie))
    end
    dfhack.run_command_silent('pgm-animations', 'work', 'on')
    dfhack.run_command_silent('pgm-animations', 'pick', 'on')   -- outils et armes derrière le nain
    etat.allume = true
end

function arreter()
    if etat.allume then
        etat.allume = false
        dfhack.run_command_silent('pgm-animations', 'demo', 'off')
        dfhack.run_command_silent('pgm-animations', 'pick', 'off')
        dfhack.run_command_silent('disable', 'pgm-animations')
    end
end

registre.enregistrer({
    id = 'animations', volet = 'visuels',
    nom = { fr = 'Animations des nains', en = 'Dwarf animations' },
    demarrer = demarrer,
    arreter = arreter,
})
