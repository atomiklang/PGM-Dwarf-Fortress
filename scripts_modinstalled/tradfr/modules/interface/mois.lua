--@module = true
-- TradFr — Mois réel (« Mai ») à côté du bouton pause, coloré par saison (idée de Real Month Display).
-- L'année naine commence au printemps : Granite = mars.

local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')

local NOMS = {
    { fr = 'Mars', en = 'Mar' }, { fr = 'Avril', en = 'Apr' }, { fr = 'Mai', en = 'May' },
    { fr = 'Juin', en = 'Jun' }, { fr = 'Juil.', en = 'Jul' }, { fr = 'Août', en = 'Aug' },
    { fr = 'Sept.', en = 'Sep' }, { fr = 'Oct.', en = 'Oct' }, { fr = 'Nov.', en = 'Nov' },
    { fr = 'Déc.', en = 'Dec' }, { fr = 'Janv.', en = 'Jan' }, { fr = 'Févr.', en = 'Feb' },
}
local SAISON = { COLOR_LIGHTGREEN, COLOR_YELLOW, COLOR_BROWN, COLOR_LIGHTCYAN }   -- printemps, été, automne, hiver
local LARGEUR, DROITE, Y = 5, 34, 1   -- même place que l'ancien overlay (x = -34, y = 1)

function mois(tick) return math.floor((tick or 0) / 33600) % 12 end

registre.enregistrer({
    id = 'mois', volet = 'interface', remplace = { 'pgm-mois.mois' },
    nom = { fr = 'Mois réel près du bouton pause', en = 'Real month next to pause button' },
    vues = { 'dwarfmode' },
    demarrer = function() end, arreter = function() end,
    dessiner = function()
        if not dfhack.world.isFortressMode() or not dfhack.gui.matchFocusString('dwarfmode/Default') then return end
        local m = mois(df.global.cur_year_tick)
        local nom = dfhack.utf2df(NOMS[m + 1][reglages.langue()] or NOMS[m + 1].en)
        local x = df.global.gps.dimx - DROITE - #nom + 1
        dfhack.screen.paintString({ fg = SAISON[math.floor(m / 3) + 1], bg = COLOR_BLACK }, x, Y, nom)
    end,
})
