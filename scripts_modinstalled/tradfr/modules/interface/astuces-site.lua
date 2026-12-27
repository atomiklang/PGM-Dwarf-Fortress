--@module = true
-- TradFr — Astuces du choix de site : bouton « Astuces » sur l'écran de choix du site,
-- avec une fenêtre de conseils.

local registre = reqscript('tradfr/socle/registre')
local vitrine = reqscript('tradfr/socle/vitrine')
local vues = reqscript('tradfr/modules/interface/astuces-vues')
local gui = require('gui')

FenetreAstuces = defclass(FenetreAstuces, vitrine.Fenetre)
FenetreAstuces.ATTRS{ titre = { fr = 'CHOISIR UN SITE', en = 'CHOOSING A SITE' }, frame = { w = 106, h = 42 } }
function FenetreAstuces:dessiner(p) vues.astuces(self, p) end

EcranAstuces = defclass(EcranAstuces, gui.ZScreen)
EcranAstuces.ATTRS{ focus_path = 'tradfr-astuces-site' }
function EcranAstuces:init() self:addviews{ FenetreAstuces{} } end

local DROITE, BAS = 54, 5   -- même place que l'ancien overlay (x = -54, y = -5)
local fenetre = nil
local function place()   -- x, y, texte, largeur du bouton
    local e = vitrine.texte({ fr = 'Astuces', en = 'Tips' })
    local w = #e + 4
    return df.global.gps.dimx - DROITE - w + 1, df.global.gps.dimy - BAS, e, w
end
local function sur_choix_site() return dfhack.gui.matchFocusString('choose_start_site') end

registre.enregistrer({
    id = 'astuces-site', volet = 'interface', remplace = { 'pgm-astuces-site.bouton' },
    nom = { fr = 'Astuces du choix de site', en = 'Site choice tips' },
    vues = { 'world' },
    demarrer = function() end,
    arreter = function() if fenetre and fenetre:isActive() then fenetre:dismiss() end; fenetre = nil end,
    dessiner = function()
        if not sur_choix_site() then return end
        local x, y, e, w = place()
        vitrine.sur_jeu(x, y, w, 1):bouton{ x = 0, y = 0, w = w, h = 1, texte = e }
    end,
    clic = function(touches)
        if not touches._MOUSE_L or not sur_choix_site() then return false end
        local x, y, _, w = place()
        local mx, my = dfhack.screen.getMousePos()
        if not mx or my ~= y or mx < x or mx >= x + w then return false end
        if not (fenetre and fenetre:isActive()) then fenetre = EcranAstuces{}:show() end
        return true
    end,
})
