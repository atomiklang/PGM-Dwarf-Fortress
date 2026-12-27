-- TradFr — panneau d'options PGM : quatre onglets, des sections, et une phrase d'explication pour chaque option.
-- Le classement et les textes sont dans tradfr/socle/catalogue.lua, le dessin dans tradfr/modules/interface/options-vues.lua.
--@module = true

local gui = require('gui')
local registre = reqscript('tradfr/socle/registre')
local reglages = reqscript('tradfr/socle/reglages')
local catalogue = reqscript('tradfr/socle/catalogue')
local vitrine = reqscript('tradfr/socle/vitrine')
local vues = reqscript('tradfr/modules/interface/options-vues')

local MSG_REDEMARRAGE = {
    fr = 'Ce changement prendra effet au prochain lancement du jeu.',
    en = 'This change will take effect next time you start the game.',
}
onglet = onglet or 1   -- gardé d'une ouverture à l'autre

Options = defclass(Options, vitrine.Fenetre)
Options.ATTRS{ titre = { fr = 'OPTIONS PGM', en = 'PGM OPTIONS' }, frame = { w = 100, h = 46 } }

function Options:init()
    self.redemarrage, self.onglets = false, {}
    for i, o in ipairs(catalogue.ONGLETS) do self.onglets[i] = { nom = o.nom, icone = vues.ICONES[o.id] or 'roue' } end
    self:remplir()
end

function Options:remplir()
    self.langue, self.onglet = reglages.langue(), onglet
    self.lignes = catalogue.lignes(catalogue.ONGLETS[onglet].id)
    for i, o in ipairs(catalogue.ONGLETS) do   -- sous le nom de l'onglet : combien d'options allumées
        local n, allumees = 0, 0
        for _, x in ipairs(i == onglet and self.lignes or catalogue.lignes(o.id)) do
            if x.id then n = n + 1; if x.coche then allumees = allumees + 1 end end
        end
        self.onglets[i].detail = { fr = allumees .. ' sur ' .. n, en = allumees .. ' of ' .. n }
    end
    self.message = self.erreur or self.redemarrage and vitrine.texte(MSG_REDEMARRAGE) or nil
    self.erreur = nil
end

function Options:choisir_onglet(i) onglet = i; self:remplir() end

function Options:changer_langue()
    local ok, M = pcall(reqscript, 'tradfr/modules/traduction')
    if not (ok and M.basculer()) then
        self.redemarrage = reglages.ecrire('langue', reglages.langue() == 'fr' and 'en' or 'fr') or self.redemarrage
    end
    -- Le crochet de traduction met un instant à basculer : on relit les textes quand c'est fait.
    local avant, essais = self.langue, 0
    local function attendre()
        if self.fermee then return end
        essais = essais + 1
        if reglages.langue() == avant and essais < 40 then return dfhack.timeout(5, 'frames', attendre) end
        self:remplir()
    end
    attendre()
end

function Options:basculer(x)
    if x.relancer then registre.relancer(x.relancer)
    elseif x.agir then
        local ok, redem, msg = pcall(x.agir)
        if not ok then self.erreur = 'PGM : ' .. tostring(redem)
        else
            self.redemarrage = self.redemarrage or redem == true
            if msg then self.erreur = vitrine.texte(msg) end
        end
    else
        self.redemarrage = reglages.module_choisir(x.id, not reglages.module_actif(x.id)) or self.redemarrage
    end
    self:remplir()
end

function Options:dessiner(p) vues.options(self, p) end

OptionsEcran = defclass(OptionsEcran, gui.ZScreen)
OptionsEcran.ATTRS{ focus_path = 'tradfr/options' }
function OptionsEcran:init() self:addviews{ Options{ view_id = 'options' } } end
function OptionsEcran:onDismiss() self.subviews.options.fermee = true; view = nil end

function ouvrir()
    view = view and view:raise() or OptionsEcran{}:show()
end

if not dfhack_flags.module then ouvrir() end
