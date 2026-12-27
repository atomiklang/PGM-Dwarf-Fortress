--@module = true
-- TradFr — Préparer le voyage : notre écran complet (nains, objets, animaux) posé sur la « préparation soigneuse » du jeu.
-- Données et changements : embarquement-objets ; règles : embarquement-logique ; dessin : embarquement-vues.
-- La commande tradfr-preparation ouvre la fenêtre des préparations enregistrées.

local overlay = require('plugins.overlay')
local gui = require('gui')
local json = require('json')

local hote = reqscript('tradfr/socle/hote')
local V = reqscript('tradfr/socle/vitrine')
local O = reqscript('tradfr/modules/interface/embarquement-objets')
local onglets = reqscript('tradfr/modules/interface/embarquement-onglets')
local L = reqscript('tradfr/modules/interface/embarquement-logique')
local D = reqscript('tradfr/modules/interface/embarquement-talents')
local T, anglais = O.T, O.anglais
local FOCUS = { 'setupdwarfgame/Items', 'setupdwarfgame/Animals', 'setupdwarfgame/Dwarves' }

-- ---------- fenêtre des préparations enregistrées ----------
Fenetre = defclass(Fenetre, V.Fenetre)
Fenetre.ATTRS{ titre = { fr = 'PRÉPARATIONS', en = 'LOADOUTS' }, frame = { w = 78, h = 38 } }
function Fenetre:init() self:relire() end
function Fenetre:relire(garder)
    self.liste, self.choisi = {}, nil
    for i, n in ipairs(O.liste_presets()) do
        local ok, p = pcall(json.decode_file, O.nom_preset(n))
        p = ok and type(p) == 'table' and p or {}
        local betes = 0
        for _, b in ipairs(type(p.betes) == 'table' and p.betes or {}) do betes = betes + (tonumber(b.qte) or 0) end
        self.liste[i] = { fichier = n, nom = n, sortes = type(p.objets) == 'table' and #p.objets or 0, betes = betes }
        if n == garder then self.choisi = i end
    end
end
function Fenetre:existe(nom)
    local f = nom:gsub('[^%w%-_ ]', '_')
    for _, l in ipairs(self.liste) do if l.fichier == f then return true end end
    return false
end
function Fenetre:choisir(i) self.choisi = i end
function Fenetre:sauver()
    local v, nom = O.ecran(), (self.etat.nom or ''):match('^%s*(.-)%s*$')
    if not v or nom == '' then return end
    local n = O.sauver_preset(v, nom)
    self:relire((nom:gsub('[^%w%-_ ]', '_')))
    self.etat.nom, self.etat.saisie = '', nil
    self.message = { T('Enregistré : ', 'Saved: ') .. nom .. ' (' .. n .. T(" sortes d'objets, vos nains et vos bêtes).", ' kinds of items, your dwarves and animals).'), 'vert' }
end
function Fenetre:charger()
    local v, l = O.ecran(), self.liste[self.choisi or 0]
    if not v or not l then return end
    local mis, manques = O.charger_preset(v, l.fichier, self.voyage and self.voyage.tous, self.voyage and self.voyage.betail)
    self.message = { T('Chargé : ', 'Loaded: ') .. mis .. T(" sortes d'objets et de bêtes.", ' kinds of items and animals.') .. (manques > 0 and T(' Introuvables ou trop chères : ', ' Not found or too expensive: ') .. manques .. '.' or ''), manques > 0 and 'orange' or 'vert' }
    if self.apres then self.apres() end
end
function Fenetre:dessiner(p) reqscript('tradfr/modules/interface/preparation-vues').preparations(self, p) end

EcranPrep = defclass(EcranPrep, gui.ZScreen)
EcranPrep.ATTRS{ focus_path = 'pgm-preparation', apres = DEFAULT_NIL, voyage = DEFAULT_NIL }
function EcranPrep:init() local f = Fenetre{}; f.apres, f.voyage = self.apres, self.voyage; self:addviews{ f } end
function EcranPrep:onDismiss() vue = nil end
function ouvrir(apres, voyage)   -- apres : appelée après un chargement ; voyage : l'écran, qui a déjà lu tous les objets
    if not O.ecran() then dfhack.printerr('pgm-preparation : ouvrez la préparation soigneuse'); return end
    if vue then vue:dismiss() end
    vue = EcranPrep{ apres = apres, voyage = voyage }:show()
end

-- ---------- l'écran entier ----------
local LANGUE = { [true] = 'en', [false] = 'fr' }
local function dit(o) return dfhack.utf2df(o[LANGUE[anglais()]]) end

EcranVoyage = defclass(EcranVoyage, overlay.OverlayWidget)
EcranVoyage.ATTRS{
    desc = 'PGM : préparation du voyage.',
    titre = { fr = 'PRÉPARER LE VOYAGE', en = 'PREPARE FOR THE JOURNEY' },
    default_pos = { x = 1, y = 1 }, default_enabled = true, fullscreen = true,
    viewscreens = FOCUS, frame = { w = 1, h = 1 }, overlay_onupdate_max_freq_seconds = 0,
}
function EcranVoyage:init() self.etat = {} end

-- Les confirmations du jeu passent devant : notre écran s'efface.
local function jeu_devant(v) return v.embark_confirmation or v.saving_profile ~= 0 or v.viewing_objections ~= 0 or v.preparing_map_timer > 0 end

function EcranVoyage:ouvrir(v)   -- une nouvelle préparation : tout relire
    self.vu, self.natif, self.message, self.corbeille, self.demande, self.refaire = v, false, nil, nil, false, false
    self.etat = {}
    self.page, self.nain, self.sorte = v.mode + 1, 1, 1
    self.famille, self.par_prix = { 1, 2, 1 }, false   -- les objets s'ouvrent sur les outils
    self.tous, self.betail = O.catalogue(v), O.betes(v)
    self.numeros = O.numeros_talents(v)
    local ok, ennemis = pcall(reqscript, 'tradfr/modules/contenu/ennemis')
    self.pack = ok and ennemis.pack_full() and 'overhaul' or 'vanilla'
    local pris = 0
    for _, x in ipairs(O.compter(v, self.tous)) do pris = pris + x.qte * x.prix() end
    for _, b in ipairs(O.compter_betes(v, self.betail)) do pris = pris + b.qte * b.prix() end
    self.points_depart = math.max(1, v.points_remaining + pris)
    self.sale = true
end
function EcranVoyage:lire()   -- remet à jour tout ce qui s'affiche ; seulement après un changement
    local v, en = self.vu, anglais()
    self.sale, self.en, self.cherche = false, en, self.etat.recherche or ''
    self.points = v.points_remaining
    local chariot, betail = O.compter(v, self.tous), O.compter_betes(v, self.betail)
    -- nains
    local vides, noms = 0, {}
    self.nains = {}
    for i, n in ipairs(v.dwarf_info) do
        local u = i < #v.s_unit and v.s_unit[i]
        local t = O.noms_talents(n)
        local role = L.metier(t, en)
        if not role then vides = vides + 1 end
        local nom = u and dfhack.translation.translateName(u.name) or tostring(i + 1)
        noms[i + 1] = t
        self.nains[i + 1] = { nom = nom, court = nom:match('^%S+') or nom, noms = t, reste = n.skill_picks_left, role = role and dfhack.utf2df(role) or T('sans métier', 'no trade'), role_vide = not role }
    end
    self.noms = noms
    self.sortes = { T('Essentiel', 'Essential'), T('Travail', 'Work'), T('Combat', 'Fight'), T('Autres', 'Other') }
    self.talents = {}
    local lui = v.dwarf_info[self.nain - 1]
    if self.page == 1 and lui then for _, s in ipairs(v.embark_skills[self.sorte - 1]) do
        local d, n = D.TALENTS[df.job_skill[s]], lui.skilllevel[s]
        self.talents[#self.talents + 1] = { s = s, nom = d and dfhack.utf2df(d[en and 2 or 1]) or tostring(df.job_skill.attrs[s].caption_noun), sert = d and dfhack.utf2df(d[en and 4 or 3]) or '',
            niveau = n, rang = dfhack.utf2df(D.RANGS[LANGUE[en]][n] or tostring(n)) }
    end end
    self.metiers = L.metiers(self.nains, en)
    for _, m in ipairs(self.metiers) do m.nom = dfhack.utf2df(m.nom) end
    self.roles = {}
    for i, r in ipairs(D.ROLES) do self.roles[i] = { nom = dit(r), icone = r.icone } end
    -- objets ou bêtes
    local b = self.page == 3
    local liste, familles = b and self.betail or self.tous, b and L.FAMILLES_BETES or L.FAMILLES
    local fam, cherche = self.famille[self.page], O.simplifier(self.cherche)
    self.objets, self.familles = {}, {}
    local function dedans(x, i) return i == 1 or (b and x[familles[i].cle]) or (not b and x.famille == i) end
    for i, f in ipairs(familles) do
        local x = b and L.exemple(f, liste)
        self.familles[i] = { nom = dit(f), icone = f.icone, pris = 0, dessin = x and x.dessin or nil }
    end
    for _, x in ipairs(b and betail or chariot) do for i in ipairs(familles) do if dedans(x, i) then self.familles[i].pris = self.familles[i].pris + x.qte end end end
    if self.page > 1 then for _, x in ipairs(liste) do
        if dedans(x, fam) and (cherche == '' or x.tri:find(cherche, 1, true) or x.nom_brut:lower():find(cherche, 1, true)) then self.objets[#self.objets + 1] = x end
    end end
    if self.par_prix then
        local rang = {}
        for i, x in ipairs(self.objets) do rang[x] = i end
        table.sort(self.objets, function(x, y) local p, q = x.prix(), y.prix(); if p ~= q then return p < q end return rang[x] < rang[y] end)
    end
    self.conseils = {}
    if self.page > 1 then for i, c in ipairs(L.conseils(b and L.BETES_CONSEILLEES or L.DEPARTS[self.pack], liste)) do
        self.conseils[i] = { nom = dit(c.conseil) .. (c.ok and '' or ' ' .. c.pris .. '/' .. c.conseil.voulu), ok = c.ok, detail = c.pris, source = c }
    end end
    -- ce qu'on emporte
    self.chariot = {}
    if b then for _, x in ipairs(betail) do self.chariot[#self.chariot + 1] = { nom = x.nom, qte = x.qte, total = x.qte * x.prix(), objet = x } end
    elseif self.page == 2 then
        table.sort(chariot, function(x, y) if x.famille ~= y.famille then return x.famille < y.famille end return x.nom < y.nom end)
        local f
        for _, x in ipairs(chariot) do
            if x.famille ~= f then f = x.famille; self.chariot[#self.chariot + 1] = { titre = dit(L.FAMILLES[f]) } end
            self.chariot[#self.chariot + 1] = { nom = x.nom, qte = x.qte, total = x.qte * x.prix(), objet = x }
        end
    end
    self.famille_choisie = fam
    local tetes = 0
    for _, x in ipairs(betail) do tetes = tetes + x.qte end
    self.details = { vides > 0 and vides .. T(' sans métier', ' without a trade') or T('équipe prête', 'team ready'), #chariot .. T(' sortes', ' kinds'), tetes .. (tetes > 1 and T(' bêtes', ' animals') or T(' bête', ' animal')) }
    self.vifs = { vides > 0, false, false }
end

-- actions de la vue
local function pas() return dfhack.internal.getModifiers().shift and 10 or 1 end
function EcranVoyage:onglet(i) self.page, self.vu.mode, self.message, self.corbeille, self.refaire = i, i - 1, nil, nil, false; self.etat = {}; self.sale = true end
function EcranVoyage:choisir_nain(i) self.nain, self.sale = i, true end
function EcranVoyage:choisir_sorte(i) self.sorte, self.etat.talents, self.sale = i, 0, true end
function EcranVoyage:choisir_famille(i) self.famille[self.page], self.etat.objets, self.sale = i, 0, true end
function EcranVoyage:trier() self.par_prix, self.etat.objets, self.sale = not self.par_prix, 0, true end
function EcranVoyage:talent(s, sens)
    L.talent(self.vu.dwarf_info[self.nain - 1], s.s, sens * pas())
    self.repete, self.sale = true, true
end
function EcranVoyage:role(i) L.donner_role(self.vu.dwarf_info[self.nain - 1], D.ROLES[i], self.numeros, function(k) return df.job_skill[k] end); self.sale = true end
function EcranVoyage:equipe()
    for i, r in pairs(L.equipe(self.noms, L.EQUIPES[self.pack])) do L.donner_role(self.vu.dwarf_info[i - 1], D.ROLES[r], self.numeros, function(k) return df.job_skill[k] end) end
    self.sale = true
end
function EcranVoyage:regler(x, n)   -- renvoie vrai si on a eu tout ce qu'on voulait
    self.sale = true
    if x.bete then
        local voulu = n - x.qte
        local eu = L.changer_bete(self.vu, x.i, voulu, x.prix())
        x.qte = x.qte + eu
        if eu ~= voulu then self.message = { T('Plus assez de points.', 'Not enough points.'), 'orange' } end
        return eu == voulu
    end
    local err = O.changer(self.vu, x, n)
    if err or x.qte ~= math.max(0, n) then self.message = { err or T('Plus assez de points.', 'Not enough points.'), 'orange' } end
    return not err and x.qte == math.max(0, n)
end
function EcranVoyage:changer(o, sens)
    local x = o.objet or o
    self.message, self.corbeille, self.repete = nil, nil, true
    self:regler(x, math.max(0, x.qte + sens * pas()))
end
function EcranVoyage:conseil(i)
    self.message, self.corbeille = nil, nil
    local c = self.conseils[i].source
    local liste = self.page == 3 and self.betail or self.tous
    local x = L.meilleur(c.conseil, liste)
    if not x then return true end
    if c.conseil.couple and c.pris == 0 then   -- un mâle et une femelle
        for _, y in ipairs(liste) do
            if y.race == x.race and y.metier == x.metier and y.sexe ~= x.sexe then return self:regler(x, x.qte + 1) and self:regler(y, y.qte + 1) end
        end
    end
    return self:regler(x, x.qte + c.manque)
end
function EcranVoyage:completer()
    self.refaire = false
    for i, c in ipairs(self.conseils) do
        if not c.ok and self:conseil(i) == false then   -- le jeu remplit parfois le chariot de matériel cher : on propose de repartir du départ conseillé
            self.refaire = self.page == 2
            return
        end
    end
end
function EcranVoyage:vider_chariot()   -- renvoie ce qu'il contenait
    local garde = {}
    for _, o in ipairs(self.chariot) do if o.objet then garde[#garde + 1] = { o.objet, o.qte } end end
    for _, r in ipairs(garde) do self:regler(r[1], 0) end
    return garde
end
function EcranVoyage:repartir()   -- le chariot devient le départ conseillé ; « Remettre » rend l'ancien
    local garde = self:vider_chariot()
    self:lire()
    for i in ipairs(self.conseils) do self:conseil(i) end
    self.corbeille, self.refaire, self.sale = garde, false, true
end
function EcranVoyage:vider()   -- le même bouton remet tout en place
    local v = self.vu
    self.message = nil
    if self.corbeille then
        local rendre = self.corbeille
        self:lire()
        self:vider_chariot()
        for _, r in ipairs(rendre) do self:regler(r[1], r[2]) end
        self.corbeille = nil
    else
        self.corbeille = self:vider_chariot()
    end
    self.sale = true
end
function EcranVoyage:preparations() ouvrir(function() self.sale = true end, self) end
function EcranVoyage:nommer(quoi) O.clic_bouton(self.vu, quoi) end
function EcranVoyage:partir() self.demande, self.message = true, nil end
function EcranVoyage:rester() self.demande = false end
function EcranVoyage:partir_vraiment()   -- le bouton du jeu, puis sa confirmation ; si elle change un jour, elle s'affiche simplement
    self.demande = false
    O.clic_bouton(self.vu, 'partir')
    if self.vu.embark_confirmation then O.clic_bouton(self.vu, 'pret') end
end
function EcranVoyage:fermer() self.natif = true end

function EcranVoyage:visible_ici()
    local v = O.ecran()
    if not v or O.rejoue or jeu_devant(v) then return nil end
    if self.vu ~= v then self:ouvrir(v) end
    return v
end
-- Le logo du menu DFHack se dessine par-dessus notre cadre : il s'efface tant que l'écran est peint, et revient seul après.
local logo_couvert = 0
local function couvrir_logo()
    logo_couvert = dfhack.getTickCount()
    local e = require('plugins.overlay').get_state().db['hotkeys.menu']
    local w = e and e.widget
    if not w or w.pgm_couvert then return end
    local avant = w.visible
    w.pgm_couvert = true
    w.visible = function()
        if dfhack.getTickCount() - logo_couvert < 500 then return false end
        if type(avant) == 'function' then return avant() end
        return avant
    end
end
function EcranVoyage:render()
    self.peinte = nil
    if not self:visible_ici() then return end
    local w, h = dfhack.screen.getWindowSize()
    if self.natif then   -- l'écran du jeu, avec de quoi revenir
        pcall(onglets.nommer)
        local p = V.sur_jeu(w - 20, 1, 18, 1)
        p:bouton{ x = 0, y = 0, w = 18, h = 1, texte = T('Écran PGM', 'PGM screen'), style = 'vert', agir = function() self.natif, self.page, self.sale = false, self.vu.mode + 1, true end }
        self.peinte = p
        return
    end
    if (self.etat.recherche or '') ~= self.cherche then self.etat.objets, self.sale = 0, true end
    if self.sale then self:lire() end
    pcall(couvrir_logo)
    local p = V.sur_jeu(0, 0, w, h)
    p.etat = self.etat
    p:habiller(self.titre, function() self:fermer() end)
    reqscript('tradfr/modules/interface/embarquement-vues').ecran(self, p)
    self.peinte = p
end
function EcranVoyage:clic(x, y)
    local p = self.peinte
    return p and V.cliquer(p, x - p.ox, y - p.oy) or false
end
function EcranVoyage:onInput(touches)
    if not self:visible_ici() then return false end
    local x, y = dfhack.screen.getMousePos()
    if self.natif then return touches._MOUSE_L and x and self:clic(x, y) or false end
    local e = self.etat
    if touches.CUSTOM_CTRL_F and self.page > 1 then e.saisie = 'recherche'; return true end
    if self.demande and touches.LEAVESCREEN then self:rester(); return true end
    if touches._STRING and V.taper(e, touches._STRING) then return true end
    if e.saisie and (touches.SELECT or touches.LEAVESCREEN) then e.saisie = nil; return true end
    if touches._MOUSE_L then
        if touches._MOUSE_L_DOWN or not self.maintien then
            e.saisie, self.repete = nil, false
            if x then self:clic(x, y) end
            self.maintien = self.repete and { x = x, y = y, quand = dfhack.getTickCount() + 450 } or nil
        end
        return true
    end
    if touches.CONTEXT_SCROLL_UP or touches.CONTEXT_SCROLL_DOWN then
        if self.peinte and x then V.rouler(self.peinte, x, y, touches.CONTEXT_SCROLL_UP and -1 or 1) end
        return true
    end
    if touches.CUSTOM_TAB or touches.CUSTOM_SHIFT_TAB or touches.STRING_A009 then
        local arriere = touches.CUSTOM_SHIFT_TAB or dfhack.internal.getModifiers().shift
        self:onglet((self.page - 1 + (arriere and 2 or 1)) % 3 + 1)
        return true
    end
    return not (touches.LEAVESCREEN and not touches._MOUSE_R)   -- Échap garde le menu du jeu ; le reste ne passe pas dessous
end
function EcranVoyage:overlay_onupdate()   -- bouton gardé enfoncé sur + ou - : ça continue
    local m = self.maintien
    if not m then return end
    local x, y = dfhack.screen.getMousePos()
    if df.global.enabler.mouse_lbut ~= 1 or x ~= m.x or y ~= m.y or self.natif or not self.peinte then self.maintien = nil; return end
    local t = dfhack.getTickCount()
    if t >= m.quand then self:clic(x, y); m.quand = t + 125 end
end

hote.heberger({
    id = 'preparation', volet = 'interface', remplace = { 'pgm-preparation.natif', 'pgm-preparation.bouton' },
    nom = { fr = 'Préparer le voyage (nains, objets, animaux)', en = 'Prepare for the journey (dwarves, items, animals)' },
    classe = EcranVoyage, intervalle = 1, focus = FOCUS, sous_fenetres = true,
    arreter = function() if vue and vue.dismiss then pcall(function() vue:dismiss() end) end; vue = nil end,
})

function commande(args)
    if args[1] == 'presets' then for _, n in ipairs(O.liste_presets()) do print(n) end
    else ouvrir() end
end
