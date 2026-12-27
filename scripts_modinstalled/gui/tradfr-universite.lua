-- TradFr — fenêtre « Gérer les cours », ouverte depuis la fiche d'une université : cinq places, et pour chacune
-- l'élève et son métier. Ici les données et les actions ; le dessin est dans tradfr/modules/interface/universite-vues.lua.
--@module = true

local gui = require('gui')
local U = reqscript('tradfr/modules/contenu/universite')
local L = reqscript('tradfr/modules/contenu/universite-logique')
local vitrine = reqscript('tradfr/socle/vitrine')
local vues = reqscript('tradfr/modules/interface/universite-vues')

local function T(fr, en) return { fr = fr, en = en } end
local texte = vitrine.texte
local function nom_metier(m) return texte(L.NOMS[m]) end

Universite = defclass(Universite, vitrine.Fenetre)
Universite.ATTRS{ titre = T('UNIVERSITÉ', 'UNIVERSITY'), frame = { w = 108, h = 45 }, batiment = DEFAULT_NIL }

function Universite:init()
    self.place = 1
    self:calculer_places()
    self:calculer_eleves()
end

-- ---------- données ----------
function Universite:calculer_places()
    self.places = {}
    local l = U.places(self.batiment)
    for i = 1, #L.PLACES do
        local p = l[i]
        if p then
            local niveau, exp = U.acces.competence(p.u, p.m)
            self.places[i] = { u = p.u, nom = dfhack.utf2df(p.nom or (U.acces.eleve(p.u) or {}).nom or '?'), metier = p.m, niveau = niveau, part = L.progression(niveau, exp), etat = U.etat(self.batiment, i) }
        end
    end
    self.jour = L.jour_de_cours(math.floor(U.acces.instant() / 1200))
end
function Universite:calculer_eleves()
    self.eleves = {}
    local garde
    for _, c in ipairs(U.acces.candidats()) do
        if not U.ou_est(c.id) then
            local fin = c.metier and nom_metier(c.metier) .. ' ' .. c.niveau or texte(T('débutant', 'beginner'))
            local e = { id = c.id, nom = dfhack.utf2df(c.nom), fin = fin }
            e.cherche = e.nom .. ' ' .. fin
            self.eleves[#self.eleves + 1] = e
            if self.eleve and self.eleve.id == c.id then garde = e end
        end
    end
    self.eleve = garde
    self:calculer_metiers()
end
-- Le niveau montré est celui de l'élève choisi à gauche, sinon de celui qui occupe la place.
function Universite:calculer_metiers()
    local occupee = self.places[self.place]
    local id = self.eleve and self.eleve.id or occupee and occupee.u
    self.metiers = {}
    for _, fam in ipairs(L.FAMILLES) do
        local famille = texte(fam.nom)
        self.metiers[#self.metiers + 1] = { titre = true, nom = famille, cherche = '' }
        for _, m in ipairs(fam.metiers) do
            local niveau = id and U.acces.competence(id, m) or 0
            self.metiers[#self.metiers + 1] = { metier = m, nom = nom_metier(m), niveau = niveau, plein = niveau >= L.MAX, cherche = nom_metier(m) .. ' ' .. famille }
        end
    end
    self.niveau_choisi = id and self.metier and U.acces.competence(id, self.metier) or 0
    self.plein = self.niveau_choisi >= L.MAX
end
-- Recherche sans tenir compte des majuscules ; les titres de famille disparaissent quand on cherche.
function Universite:filtrer(liste, cle)
    local s = (self.etat[cle] or ''):lower()
    if s == '' then return liste end
    local l = {}
    for _, x in ipairs(liste) do if not x.titre and x.cherche:lower():find(s, 1, true) then l[#l + 1] = x end end
    return l
end
function Universite:rang(liste, x, champ)
    for i, y in ipairs(liste) do if x and (champ and y[champ] or y) == x then return i end end
end

-- ---------- actions ----------
function Universite:choisir_place(i) self.place, self.message = i, nil; self:calculer_metiers() end
function Universite:choisir_eleve(e) self.eleve, self.message = e, nil; self:calculer_metiers() end
function Universite:choisir_metier(m) self.metier, self.message = m, nil; self:calculer_metiers() end
function Universite:dire(m, couleur) self.message = { m, couleur or 'orange' } end

function Universite:inscrire()
    if not self.eleve or not self.metier or self.plein then return end
    U.retirer(self.batiment, self.place)
    local ok = U.placer(self.batiment, self.place, self.eleve.id, self.metier)
    if ok then
        self.eleve = nil
        local l = U.places(self.batiment)
        for i = #L.PLACES, 1, -1 do if not l[i] then self.place = i end end   -- la première place encore libre
    end
    self:calculer_places()
    self:calculer_eleves()
    if ok then self:dire(T('Élève inscrit. Il viendra un jour de cours, son travail fini.', 'Student enrolled. They will come on a class day, once their job is done.'), 'vert')
    else self:dire(T('Inscription impossible.', 'Cannot enrol.')) end
end
function Universite:changer_metier()
    if not self.metier then return end
    local ok = U.changer(self.batiment, self.place, self.metier)
    self:calculer_places()
    self:calculer_metiers()
    if ok then self:dire(T('Métier changé.', 'Trade changed.'), 'vert')
    else self:dire(T('Il connaît déjà ce métier au niveau 5.', 'Already level 5 in this trade.')) end
end
function Universite:liberer()
    U.retirer(self.batiment, self.place)
    self:calculer_places()
    self:calculer_eleves()
    self:dire(T("Place libérée. Ce qu'il a appris est gardé.", 'Place freed. What they learned is kept.'), 'vert')
end

function Universite:dessiner(p) vues.universite(self, p) end

UniversiteEcran = defclass(UniversiteEcran, gui.ZScreen)
UniversiteEcran.ATTRS{ focus_path = 'tradfr/universite', batiment = DEFAULT_NIL }
function UniversiteEcran:init() self:addviews{ Universite{ view_id = 'universite', batiment = self.batiment } } end
-- Le jeu continue derrière la fenêtre : on rafraîchit les places toutes les demi-secondes, et on ferme si le bâtiment disparaît.
function UniversiteEcran:onRenderFrame(dc, rect)
    UniversiteEcran.super.onRenderFrame(self, dc, rect)
    local t = dfhack.getTickCount()
    if not self.vu or t - self.vu > 500 then
        self.vu = t
        if not U.acces.pret() or not U.acces.universites()[self.batiment] then return self:dismiss() end
        self.subviews.universite:calculer_places()
    end
end
function UniversiteEcran:onDismiss() view = nil end

function ouvrir(id)
    if not id or not U.acces.universites()[id] then qerror('Sélectionnez une université.') end
    if view then view:dismiss() end
    view = UniversiteEcran{ batiment = id }:show()
end

if not dfhack_flags.module then ouvrir(tonumber(({ ... })[1])) end
