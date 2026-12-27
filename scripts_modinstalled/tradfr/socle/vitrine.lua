-- TradFr — les fenêtres PGM : cadres, boutons, icônes, barres et listes dans le style d'Earthen UI.
-- Une fenêtre se dessine elle-même à chaque image avec un « peintre » ; ce qui se clique est déclaré au même endroit.
-- Les images viennent de art/fenetres.py. Les cadres vont sur la couche du dessous, textes et icônes sur celle du dessus.
--@module = true

local planches = reqscript('tradfr/socle/planches')
local textures = reqscript('tradfr/socle/textures')
local reglages = reqscript('tradfr/socle/reglages')
local dessins = reqscript('tradfr/socle/dessins')

-- ---------- crayons ----------
local crayons = {}   -- planche -> { premier, [case] = crayon }
_peindre = _peindre or function(crayon, x, y) dfhack.screen.paintTile(crayon, x, y) end
_remplir = _remplir or function(crayon, x1, y1, x2, y2) dfhack.screen.fillRect(crayon, x1, y1, x2, y2) end   -- bien plus rapide que case par case
local sans_dessins   -- une version du jeu qui refuse : nos icônes pour toute la partie, jamais une fenêtre coupée
local function essayer(f, ...)
    if sans_dessins then return false end
    local ok, r = pcall(f, ...)
    if not ok then sans_dessins = true; dfhack.printerr('[TradFr] dessins du jeu indisponibles : ' .. tostring(r)) end
    return ok and r
end
_poser = _poser or function(x, y, n) return essayer(dessins.poser, x, y, n) end   -- un dessin du jeu, en taille réelle
_degager = _degager or function(x, y, w, h) essayer(dessins.degager, x, y, w, h) end
local SECOURS = { creme = 15, gris = 7, ['or'] = 14, vert = 10, rouge = 12, sombre = 8, orange = 6, bleu = 11 }
function oublier() crayons = {} end
-- Le jeu peut redonner d'autres numéros à ses images : on le vérifie une fois par image affichée, pas à chaque case.
function verifier()
    for nom, l in pairs(crayons) do
        local f = textures.feuille(nom, 8, 12)
        if f and dfhack.textures.getTexposByHandle(f[1]) ~= l.premier then crayons[nom] = nil end
    end
end
local function crayon(nom, i, dessous, ch, fg)
    local l = crayons[nom]
    local f = textures.feuille(nom, 8, 12)
    if not l then
        l = { premier = f and dfhack.textures.getTexposByHandle(f[1]) or 0 }
        crayons[nom] = l
    end
    local c = l[i]
    if not c then
        local k = i % 10000 + 1
        local tuile = f and f[k] and dfhack.textures.getTexposByHandle(f[k])
        c = dfhack.pen.parse{ tile = tuile, ch = ch or 32, fg = fg or 7, bg = 0, write_to_lower = dessous or nil, keep_lower = not dessous or nil }
        l[i] = c
    end
    return c
end

function voie(i)   -- image pour la carte du monde : 1 route, 2 chantier, 3 muraille
    local f = textures.feuille('pgm-fenetres', 8, 12)
    local h = f and f[planches.CASES.voie + i]
    return h and dfhack.textures.getTexposByHandle(h) or nil
end

-- ---------- petits calculs, sans affichage ----------
function texte(t)   -- { fr, en } -> texte dans la langue choisie, en police du jeu
    if type(t) ~= 'table' then return tostring(t or '') end
    return dfhack.utf2df(t[reglages.langue()] or t.en or t.fr or '')
end
function plier(s, large)   -- texte -> lignes d'au plus `large` cases
    local lignes, l = {}, ''
    -- « guillemets » et ponctuation double restent collés à leur mot
    s = tostring(s):gsub('\174 ', '\174\1'):gsub(' ([\175:;?!])', '\1%1')
    for bloc in (s .. '\n'):gmatch('(.-)\n') do
        l = ''
        for mot in bloc:gmatch('%S+') do
            while #mot > large do
                if l ~= '' then lignes[#lignes + 1] = l; l = '' end
                lignes[#lignes + 1] = mot:sub(1, large); mot = mot:sub(large + 1)
            end
            if l == '' then l = mot
            elseif #l + 1 + #mot <= large then l = l .. ' ' .. mot
            else lignes[#lignes + 1] = l; l = mot end
        end
        lignes[#lignes + 1] = l
    end
    for i, x in ipairs(lignes) do lignes[i] = x:gsub('\1', ' ') end
    return lignes
end
function couper(s, large) s = tostring(s); return #s > large and s:sub(1, math.max(0, large - 1)) .. '.' or s end
-- Remplissage de chaque case d'une barre, en huitièmes.
function remplissage(large, part)
    local n, l = math.floor(math.max(0, math.min(1, part)) * large * 8 + 0.5), {}
    for i = 1, large do l[i] = math.max(0, math.min(8, n - (i - 1) * 8)) end
    return l
end
function defiler(etat, cle, pas, total, visibles)
    local v = math.max(0, math.min(math.max(0, total - visibles), (etat[cle] or 0) + pas))
    etat[cle] = v
    return v
end

-- ---------- peintre ----------
Peintre = {}
Peintre.__index = Peintre
-- ox, oy : coin de la fenêtre à l'écran ; sx, sy : souris dans la fenêtre (nil si dehors) ; etat : gardé d'une image à l'autre.
function peintre(ox, oy, w, h, sx, sy, etat)
    return setmetatable({ ox = ox, oy = oy, w = w, h = h, sx = sx, sy = sy, etat = etat or {}, zones = {}, molettes = {}, sols = {} }, Peintre)
end
function Peintre:case(x, y, c)
    if x >= 0 and y >= 0 and x < self.w and y < self.h then _peindre(c, self.ox + x, self.oy + y) end
end
function Peintre:plaque(x, y, w, h, i)   -- la même image de fond partout
    local x2, y2 = math.min(self.w, x + w) - 1, math.min(self.h, y + h) - 1
    x, y = math.max(0, x), math.max(0, y)
    if x <= x2 and y <= y2 then _remplir(crayon('pgm-fenetres', i, true), self.ox + x, self.oy + y, self.ox + x2, self.oy + y2) end
end
function Peintre:dessous(x, y, i) self:case(x, y, crayon('pgm-fenetres', i, true)) end
local FIN = 10000   -- les mêmes images, posées sur le dessus : elles laissent voir le fond
function Peintre:dessus(x, y, i) self:case(x, y, crayon('pgm-fenetres', i + FIN)) end
-- Le fond sous chaque endroit : les boutons laissent voir un peu d'air de la même couleur. Rien = posé sur le jeu, bouton plein.
local SOLS = { fenetre = 'fond', comptoir = 'comptoir', fiche = 'carte', fiche_vive = 'carte', fiche_survol = 'survol', fiche_choisie = 'choisi', carte = 'carte', survol = 'survol', choisi = 'choisi' }
function Peintre:sol(x, y, w, h, nom) if nom then self.sols[#self.sols + 1] = { x, y, x + w, y + h, nom } end end
function Peintre:quel_sol(x, y)
    for i = #self.sols, 1, -1 do
        local s = self.sols[i]
        if x >= s[1] and y >= s[2] and x < s[3] and y < s[4] then return s[5] end
    end
end
function Peintre:aplat(x, y, w, h, nom)
    self:sol(x, y, w, h, SOLS[nom])
    self:plaque(x, y, w, h, planches.CASES['aplat:' .. nom])
end
function Peintre:cadre(x, y, w, h, style)
    if style == 'fenetre' then _degager(self.ox + x, self.oy + y, w, h) end
    self:sol(x, y, w, h, SOLS[style])
    self:neuf(x, y, w, h, planches.CASES['cadre:' .. style])
end
function Peintre:neuf(x, y, w, h, b)   -- coins, bords et milieu à partir de la case b
    local rangs = { { y, 1, 0 }, { y + 1, h - 2, 3 }, { y + h - 1, 1, 6 } }   -- haut, milieu, bas
    for _, l in ipairs(rangs) do
        self:plaque(x, l[1], 1, l[2], b + l[3])
        self:plaque(x + 1, l[1], w - 2, l[2], b + l[3] + 1)
        self:plaque(x + w - 1, l[1], 1, l[2], b + l[3] + 2)
    end
end
function Peintre:txt(x, y, s, couleur, max)
    s = tostring(s)
    if max then s = couper(s, max) end
    couleur = couleur or 'creme'
    for i = 1, #s do
        local b = s:byte(i)
        if b ~= 32 then self:case(x + i - 1, y, crayon('pgm-police-' .. couleur, b, false, b, SECOURS[couleur])) end
    end
    return x + #s
end
function Peintre:lettres_jeu(x, y, s, n)   -- dans une des 16 couleurs du jeu
    for i = 1, #s do self:case(x + i - 1, y, dfhack.pen.parse{ ch = s:byte(i), fg = n, bg = 0, keep_lower = true }) end
end
function Peintre:droite(x, y, s, couleur) s = tostring(s); return self:txt(x - #s, y, s, couleur) end   -- finit juste avant x
function Peintre:centre(x, y, w, s, couleur) s = couper(s, w); return self:txt(x + math.floor((w - #s) / 2), y, s, couleur) end
function Peintre:para(x, y, w, s, couleur, max)
    local l = plier(s, w)
    for i = 1, math.min(#l, max or #l) do self:txt(x, y + i - 1, l[i], couleur) end
    return math.min(#l, max or #l)
end
function Peintre:grand(x, y, s, couleur)   -- lettres de 2 x 2 cases
    s = tostring(s); couleur = couleur or 'creme'
    local nom = 'pgm-police-grande-' .. couleur
    for i = 1, #s do
        local b = s:byte(i)
        local base = math.floor(b / 16) * 2 * 32 + (b % 16) * 2
        if b ~= 32 then for r = 0, 1 do for c = 0, 1 do
            self:case(x + (i - 1) * 2 + c, y + r, crayon(nom, base + r * 32 + c, false, r == 0 and c == 0 and b or 32, 15))
        end end end
    end
    return x + #s * 2
end
local function image(p, x, y, nom, feuille, l, h, par)
    local k = planches.ICONES[nom]
    if not k then return end
    local coin = math.floor(k / 8) * h * par + (k % 8) * l
    for r = 0, h - 1 do for c = 0, l - 1 do p:case(x + c, y + r, crayon(feuille, coin + r * par + c)) end end
end
function Peintre:icone(x, y, nom) image(self, x, y, nom, 'pgm-icones', 4, 3, 32) end           -- 4 x 3 cases
function Peintre:grande_icone(x, y, nom) image(self, x, y, nom, 'pgm-icones-grandes', 8, 6, 64) end   -- 8 x 6 cases
-- Le dessin du jeu (numéro d'image) sur 4 x 3 cases, à poser après son fond ; sinon notre icône.
function Peintre:dessin(x, y, n, secours)
    if n and x >= 0 and y >= 0 and x + 4 <= self.w and y + 3 <= self.h and _poser(self.ox + x, self.oy + y, n) then return end
    self:icone(x, y, secours)
end
function ecu(id) return 'ecu' .. (id or 0) % planches.ECUS end   -- le blason d'un peuple, toujours le même
function Peintre:barre(x, y, w, part, couleur)
    local b = planches.CASES['barre:' .. couleur]
    for i, n in ipairs(remplissage(w, part)) do self:dessus(x + i - 1, y, b + n) end
end
function Peintre:route(x, y, w, part)   -- le chemin parcouru est clair, le reste sombre
    for i = 0, w - 1 do self:dessus(x + i, y, planches.CASES.route + (i < w * part and 0 or 1)) end
end
function Peintre:interrupteur(x, y, allume)   -- 5 x 2 cases
    local b = planches.CASES.inter + (allume and 10 or 0)
    for r = 0, 1 do for c = 0, 4 do self:dessus(x + c, y + r, b + r * 5 + c) end end
end
function Peintre:mini_interrupteur(x, y, allume)   -- 3 cases sur une ligne
    for c = 0, 2 do self:dessus(x + c, y, planches.CASES.inter_mini + (allume and 3 or 0) + c) end
end
function Peintre:ligne(x, y, w) for i = 0, w - 1 do self:dessus(x + i, y, planches.CASES.ligne) end end

-- ---------- ce qui réagit ----------
function Peintre:dedans(x, y, w, h) return self.sx ~= nil and self.sx >= x and self.sx < x + w and self.sy >= y and self.sy < y + h end
-- Déclare une zone cliquable ; renvoie vrai si la souris est dessus. `aide` : phrase montrée en bas de la fenêtre.
function Peintre:zone(x, y, w, h, agir, aide)
    if agir then self.zones[#self.zones + 1] = { x = x, y = y, w = w, h = h, agir = agir } end
    local d = self:dedans(x, y, w, h)
    if d and aide then self.aide = aide end
    return d
end
-- { x, y, w, h = 3, texte, style = 'bouton' | 'vert' | 'rouge', actif, agir, grand, aide, icone }
function Peintre:bouton(b)
    local h, actif = b.h or 3, b.actif ~= false
    local d = self:zone(b.x, b.y, b.w, h, actif and b.agir or nil, b.aide)
    local style = b.style or 'bouton'
    if not actif then style = 'eteint' elseif d then style = style .. '_survol' end
    local decale = not b.icone and (b.w - #b.texte * (b.grand and 2 or 1)) % 2 or 0
    local sol = self:quel_sol(b.x, b.y)
    if sol and h > 1 then self:neuf(b.x, b.y, b.w, h, planches.CASES[('pose:%s:%s:%d'):format(style, sol, decale)])
    elseif h == 1 then
        local i = planches.CASES[sol and ('pose1:%s:%s:%d'):format(style, sol, decale) or 'mince:' .. style]
        self:plaque(b.x, b.y, 1, 1, i); self:plaque(b.x + 1, b.y, b.w - 2, 1, i + 1); self:plaque(b.x + b.w - 1, b.y, 1, 1, i + 2)
    else self:cadre(b.x, b.y, b.w, h, style) end
    local couleur = actif and 'creme' or 'sombre'
    local x, w = b.x + 1, b.w - 2
    if b.icone then self:icone(b.x + 1, b.y + math.floor((h - 3) / 2), b.icone); x, w = x + 4, w - 4 end
    if b.grand and #b.texte * 2 <= w then self:grand(x + math.floor((w - #b.texte * 2) / 2), b.y + math.floor((h - 2) / 2), b.texte, not actif and 'gris' or b.style == 'vert' and 'vert' or 'creme')
    else self:centre(x, b.y + math.floor((h - 1) / 2), w, b.texte, couleur) end
    return d
end
-- Croix, moins, question : 4 x 2 cases, fond uni sans contour.
function Peintre:signe(x, y, nom, agir)
    local d = self:zone(x, y, 4, 2, agir)
    local b = planches.CASES['signe:' .. nom .. (d and '_survol' or '')]
    for r = 0, 1 do for c = 0, 3 do self:dessous(x + c, y + r, b + r * 4 + c) end end
    return d
end
-- Fiche encadrée qui se choisit d'un clic. Renvoie vrai si la souris est dessus.
function Peintre:fiche(x, y, w, h, choisie, agir, aide)
    local d = self:zone(x, y, w, h, agir, aide)
    self:cadre(x, y, w, h, choisie and 'fiche_choisie' or d and agir and 'fiche_survol' or 'fiche')
    return d
end
-- Liste qui défile à la molette : { cle, x, y, w, h, n, haut (cases par ligne), ecart = 1, choisi, agir(i), nu(i) : ligne sans fond ni clic, dessin(i, x, y, w, choisi, survol) }
function Peintre:liste(l)
    local pas = l.haut + (l.ecart or 1)
    local visibles = math.max(1, math.floor((l.h + (l.ecart or 1)) / pas))
    local debut = defiler(self.etat, l.cle, 0, l.n, visibles)
    local barre = l.n > visibles
    local w = barre and l.w - 2 or l.w
    self.molettes[#self.molettes + 1] = { x = l.x, y = l.y, w = l.w, h = l.h, cle = l.cle, n = l.n, visibles = visibles }
    for k = 1, math.min(visibles, l.n - debut) do
        local i, y = debut + k, l.y + (k - 1) * pas
        local nu = l.nu and l.nu(i)
        local d = self:zone(l.x, y, w, l.haut, l.agir and not nu and function() l.agir(i) end or nil)
        local choisi = l.choisi == i or type(l.choisi) == 'function' and l.choisi(i)
        if not nu then self:aplat(l.x, y, w, l.haut, choisi and 'choisi' or d and l.agir and 'survol' or 'carte') end
        if choisi then for r = 0, l.haut - 1 do self:dessous(l.x, y + r, planches.CASES.marque) end end
        l.dessin(i, l.x + 1, y, w - 1, choisi, d)
    end
    if barre then
        local x, long = l.x + l.w - 1, visibles * pas - (l.ecart or 1)
        local pouce = math.max(1, math.floor(long * visibles / l.n))
        local haut = math.floor((long - pouce) * debut / math.max(1, l.n - visibles) + 0.5)
        for r = 0, long - 1 do self:dessous(x, l.y + r, planches.CASES.ascenseur + (r >= haut and r < haut + pouce and 1 or 0)) end
        self:zone(x - 1, l.y, 2, long, function() defiler(self.etat, l.cle, self.sy < l.y + haut and -visibles or visibles, l.n, visibles) end)
    end
end
-- Case de recherche : un clic la choisit, on tape dedans. Le texte est dans etat[cle].
function Peintre:saisie(x, y, w, cle, invite)
    local actif, s = self.etat.saisie == cle, self.etat[cle] or ''
    local d = self:zone(x, y, w, 3, function() self.etat.saisie = cle end)
    self:cadre(x, y, w, 3, actif and 'fiche_vive' or d and 'fiche_survol' or 'creux')
    if s == '' and not actif then self:txt(x + 2, y + 1, invite, 'sombre', w - 4)
    else self:txt(x + 2, y + 1, (s .. (actif and '_' or '')):sub(-(w - 4)), 'creme') end
end

-- Le fond, la planche du titre et la croix.
function Peintre:habiller(titre, fermer)
    self:cadre(0, 0, self.w, self.h, 'fenetre')
    local t = texte(titre)
    local w = math.max(27, #t + 8)
    if (w - #t) % 2 == 1 then w = w + 1 end   -- le titre tombe pile au milieu de sa planche
    self:cadre(math.floor((self.w - w) / 2), 0, w, 3, 'planche')
    self:centre(math.floor((self.w - w) / 2), 1, w, t, 'or')
    self:signe(self.w - 6, 1, 'croix', fermer)
end
-- Onglets hauts : liste de { nom, detail, icone } ; choisi, agir(i). Occupe les lignes 3 à 6.
function Peintre:onglets(l, choisi, agir)
    local w = math.floor((self.w - 4 - (#l - 1) * 2) / #l)
    for i, o in ipairs(l) do
        local x = 2 + (i - 1) * (w + 2)
        local d = self:zone(x, 3, w, 4, function() agir(i) end)
        self:cadre(x, 3, w, 4, i == choisi and 'fiche_choisie' or d and 'onglet_survol' or 'onglet')
        self:icone(x + 1, 3, o.icone)
        self:txt(x + 6, 4, texte(o.nom), i == choisi and 'or' or 'creme', w - 7)
        if o.detail then self:txt(x + 6, 5, texte(o.detail), o.vif and 'orange' or 'gris', w - 7) end
    end
end

-- Peintre pour un élément posé directement sur l'écran du jeu (bouton, encart).
function sur_jeu(x, y, w, h)
    local mx, my = dfhack.screen.getMousePos()
    verifier()
    return peintre(x, y, w, h, mx and mx - x, my and my - y)
end

function cliquer(p, x, y)   -- la dernière zone déclarée est au-dessus
    for i = #p.zones, 1, -1 do
        local z = p.zones[i]
        if x >= z.x and x < z.x + z.w and y >= z.y and y < z.y + z.h then z.agir(); return true end
    end
    return false
end
function rouler(p, x, y, pas)
    for i = #p.molettes, 1, -1 do
        local m = p.molettes[i]
        if x >= m.x and x < m.x + m.w and y >= m.y and y < m.y + m.h then defiler(p.etat, m.cle, pas, m.n, m.visibles); return true end
    end
    return false
end
function taper(etat, code)   -- 0 = effacer ; renvoie vrai si la case de recherche a pris la touche
    if not etat.saisie then return false end
    local s = etat[etat.saisie] or ''
    etat[etat.saisie] = code == 0 and s:sub(1, -2) or #s < 30 and s .. string.char(code) or s
    return true
end

-- ---------- la fenêtre ----------
-- À hériter : dessiner(p) est appelée à chaque image, sous le titre. ATTRS : titre { fr, en }, frame { w, h }.
local ok, widgets = pcall(require, 'gui.widgets')
if ok and defclass then
    Fenetre = defclass(Fenetre, widgets.Panel)
    Fenetre.ATTRS{ titre = {}, draggable = true, drag_anchors = { title = false, frame = false, body = true } }
    function Fenetre:init() self.etat = {} end
    function Fenetre:fermer() if self.parent_view then self.parent_view:dismiss() end end
    function Fenetre:onRenderBody()
        local r = self.frame_body
        local sx, sy = self:getMousePos()
        verifier()
        local p = peintre(r.x1, r.y1, r.width, r.height, sx, sy, self.etat)
        p:habiller(self.titre, function() self:fermer() end)
        self:dessiner(p)
        self.peinte = p
    end
    function Fenetre:onInput(touches)
        local p = self.peinte
        local x, y = self:getMousePos()
        if touches._STRING and taper(self.etat, touches._STRING) then return true end
        if self.etat.saisie and (touches.SELECT or touches.LEAVESCREEN) then self.etat.saisie = nil; return true end
        if p and x then
            if touches._MOUSE_L then
                self.etat.saisie = nil
                if cliquer(p, x, y) then return true end
            end
            if touches.CONTEXT_SCROLL_UP or touches.CONTEXT_SCROLL_DOWN then rouler(p, x, y, touches.CONTEXT_SCROLL_UP and -1 or 1); return true end
        end
        if Fenetre.super.onInput(self, touches) then return true end
        return touches._MOUSE_L ~= nil and x ~= nil   -- un clic dans la fenêtre ne va jamais au jeu
    end
end

-- Petit bouton d'une ligne à poser parmi des éléments DFHack. actif : fonction, vrai = bouton vert.
if ok and defclass then
    Bouton = defclass(Bouton, widgets.Widget)
    Bouton.ATTRS{ label = '', on_click = DEFAULT_NIL, actif = DEFAULT_NIL }
    function Bouton:onRenderBody()
        local r = self.frame_body
        sur_jeu(r.x1, r.y1, r.width, 1):bouton{ x = 0, y = 0, w = r.width, h = 1, texte = self.label, style = self.actif and self.actif() and 'vert' or 'bouton' }
    end
    function Bouton:onInput(touches)
        if touches._MOUSE_L and self:getMousePos() and self.on_click then self.on_click(); return true end
    end
end
