--@module = true
-- TradFr — composants d'interface communs. Les textes sont donnés { fr = , en = }
-- et suivent la langue choisie. Les modules n'écrivent pas leurs propres widgets de base.

local widgets = require('gui.widgets')
local reglages = reqscript('tradfr/socle/reglages')

function texte(t)
    if type(t) ~= 'table' then return tostring(t or '') end
    local s = t[reglages.langue()] or t.en or t.fr or ''
    return dfhack.utf2df and dfhack.utf2df(s) or s
end

-- Bouton cliquable : { texte = {fr,en}, on_clic = fn, frame = {...}, pen = ? }
Bouton = defclass(Bouton, widgets.TextButton)
Bouton.ATTRS{ texte = {}, on_clic = DEFAULT_NIL }
function Bouton:preinit(info)
    info.label = texte(info.texte)
    info.on_activate = info.on_clic
end

-- Panneau fenêtré : { titre = {fr,en}, frame = {...} } ; les sous-vues vont dans addviews.
Panneau = defclass(Panneau, widgets.Window)
Panneau.ATTRS{ titre = {}, resizable = false }
function Panneau:init() self.frame_title = texte(self.titre) end

-- Info-bulle (texte multi-lignes, enveloppé).
InfoBulle = defclass(InfoBulle, widgets.WrappedLabel)
InfoBulle.ATTRS{ texte = {} }
function InfoBulle:preinit(info)
    local t = info.texte
    info.text_to_wrap = function() return texte(t) end
end
