--@module = true
-- TradFr — hôte de widgets : fait tourner dans la couche commune un widget écrit comme un overlay
-- DFHack (alertes, quêtes, préparation…), sans overlay à lui. Le widget garde son code de dessin
-- et d'entrée ; l'hôte calcule sa place, le dessine, lui passe les clics et appelle overlay_onupdate.
--
-- heberger{ id, nom, volet, classe, focus = { 'dwarfmode', … }, intervalle?, sous_fenetres?, demarrer?, arreter?, evenement? }
-- -> enregistre un module ; instance(id) renvoie le widget vivant (nil si le module est coupé).

local registre = reqscript('tradfr/socle/registre')

instances = instances or {}

-- Place d'un overlay d'après default_pos (même règle que le plugin overlay) : x > 0 depuis la gauche,
-- x < 0 depuis la droite ; pareil pour y. Les widgets plein écran prennent tout.
function cadre(classe)
    local a = classe.ATTRS or {}
    if a.fullscreen or a.full_interface then return { l = 0, t = 0, r = 0, b = 0 } end
    local f, p = a.frame or {}, a.default_pos or { x = 1, y = 1 }
    local c = { w = f.w, h = f.h }
    if (p.x or 1) >= 0 then c.l = math.max(0, (p.x or 1) - 1) else c.r = -p.x - 1 end
    if (p.y or 1) >= 0 then c.t = math.max(0, (p.y or 1) - 1) else c.b = -p.y - 1 end
    return c
end

local function au_bon_endroit(focus, sous_fenetres)
    if not focus then return true end
    local ecran = sous_fenetres and dfhack.gui.getDFViewscreen(true) or nil   -- reste affiché derrière une fenêtre PGM
    for _, f in ipairs(focus) do
        if ecran and dfhack.gui.matchFocusString(f, ecran) or not ecran and dfhack.gui.matchFocusString(f) then return true end
    end
    return false
end

function instance(id) return instances[id] end

function heberger(o)
    local gui = require('gui')
    local function creer()
        local w = o.classe{ frame = cadre(o.classe) }
        instances[o.id] = w
        return w
    end
    local function ecran()
        return gui.ViewRect{ rect = gui.mkdims_wh(0, 0, df.global.gps.dimx, df.global.gps.dimy) }
    end
    registre.enregistrer({
        id = o.id, volet = o.volet or 'interface', nom = o.nom,
        remplace = o.remplace,
        intervalle = o.intervalle or 30,
        demarrer = function()
            creer()
            if o.demarrer then o.demarrer(instances[o.id]) end
        end,
        arreter = function()
            local w = instances[o.id]
            instances[o.id] = nil
            if o.arreter then o.arreter(w) end
        end,
        evenement = o.evenement,
        tick = function()
            local w = instances[o.id]
            if w and w.overlay_onupdate and au_bon_endroit(o.focus, o.sous_fenetres) then w:overlay_onupdate() end
        end,
        dessiner = function()
            local w = instances[o.id]
            if not w or not au_bon_endroit(o.focus, o.sous_fenetres) then return end
            -- mise en page seulement au premier affichage ou si l'écran change de taille
            -- (comme le plugin overlay) ; le widget se replace lui-même quand il bouge
            local dims = df.global.gps.dimx .. 'x' .. df.global.gps.dimy
            if w.__tradfr_dims ~= dims then
                local premier = w.__tradfr_dims == nil
                w.__tradfr_dims = dims
                w:updateLayout(ecran())
                if premier and w.overlay_onupdate then w:overlay_onupdate() end   -- rempli dès le premier affichage
            end
            w:render(gui.Painter.new())
        end,
        clic = function(touches)
            local w = instances[o.id]
            if not w or not au_bon_endroit(o.focus, o.sous_fenetres) then return false end
            return w:onInput(touches) == true
        end,
    })
end
