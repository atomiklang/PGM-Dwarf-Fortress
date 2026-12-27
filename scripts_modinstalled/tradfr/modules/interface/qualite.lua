--@module = true
-- TradFr — Couleur des objets selon la qualité : pilote le plugin « pgm-qualite », qui remplace à l'écran
-- les symboles du jeu (-nom-, +nom+, *nom*, ≡nom≡, ☼nom☼) par une couleur du nom, et met les artefacts en rouge.

local registre = reqscript('tradfr/socle/registre')

local etat = { plugin = false, allume = false }

function diagnostic() return { plugin = etat.plugin, allume = etat.allume } end

function demarrer()
    local _, res0 = dfhack.run_command_silent('pgm-qualite')
    etat.plugin = res0 == 0
    if not etat.plugin then error('plugin pgm-qualite absent ou refusé par DFHack : relancez l\'installateur PGM') end
    local sortie, res = dfhack.run_command_silent('enable', 'pgm-qualite')
    if res ~= 0 then error('enable pgm-qualite : ' .. tostring(sortie)) end
    etat.allume = true
end

function arreter()
    if etat.allume then
        etat.allume = false
        dfhack.run_command_silent('disable', 'pgm-qualite')
    end
end

registre.enregistrer({
    id = 'qualite', volet = 'interface',
    nom = { fr = 'Couleur selon la qualit\195\169', en = 'Quality colours' },
    demarrer = demarrer,
    arreter = arreter,
})
