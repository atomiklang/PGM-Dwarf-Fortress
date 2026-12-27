-- TradFr — écran « Royaume », ouvert depuis la carte du monde : les peuples voisins, vos villes, le commerce, l'attaque.
-- Ici les données et les actions ; le dessin est dans tradfr/modules/interface/royaume-vues.lua.
-- Les conséquences d'un acte sont montrées avant d'envoyer qui que ce soit.
--@module = true

local gui = require('gui')
local R = reqscript('tradfr/modules/contenu/royaume')
local V = reqscript('tradfr/modules/contenu/villes')
local VL = reqscript('tradfr/modules/contenu/villes-logique')
local C = reqscript('tradfr/modules/contenu/commerce')
local CL = reqscript('tradfr/modules/contenu/commerce-logique')
local RL = reqscript('tradfr/modules/contenu/reserves-logique')
local vitrine = reqscript('tradfr/socle/vitrine')
local P = reqscript('tradfr/modules/contenu/prets')
local Rt = reqscript('tradfr/modules/contenu/routes')
local Mi = reqscript('tradfr/modules/contenu/missions')
local vues = reqscript('tradfr/modules/interface/royaume-vues')
local Po = reqscript('tradfr/modules/contenu/postes')
local PL = reqscript('tradfr/modules/contenu/postes-logique')
local SERVICE = { 'voisins', nil, 'commerce', 'travaux', 'missions' }   -- une ville prise a son gouverneur ; l'attaque appartient au jeu

local T, texte, signe, nom = vues.T, vitrine.texte, vues.signe, vues.nom
onglet = onglet or 1
local VOISINS, VILLES, COMMERCE, ROUTES, MISSIONS, ATTAQUER = 1, 2, 3, 4, 5, 6
local VUES = { vues.voisins, vues.villes, vues.commerce, reqscript('tradfr/modules/interface/routes-vues').routes, reqscript('tradfr/modules/interface/missions-vues').missions, vues.attaquer }

Royaume = defclass(Royaume, vitrine.Fenetre)
Royaume.ATTRS{ titre = T('ROYAUME', 'REALM'), frame = { w = 112, h = 46 } }

function Royaume:init()
    self.im, self.n, self.occupe, self.apercu, self.choix = 1, 1, false, {}, VL.CHOIX
    self:calculer()
end

function Royaume:rang(liste, id, champ)
    for i, x in ipairs(liste) do if (champ and x[champ] or x) == id then return i end end
end
function Royaume:ecu(id) return vitrine.ecu(self.blasons[id] or id) end
function Royaume:dire(m, couleur) self.message = m and { texte = texte(m), couleur = couleur or 'or' } or nil end

-- ---------- données : refaites à l'ouverture, au changement d'onglet et après chaque action ----------
function Royaume:calculer()
    self.monde, self.notes, self.ids = R.acces.monde(), {}, {}
    for id in pairs(self.monde.civs) do self.ids[#self.ids + 1] = id; self.notes[id] = R.note(id) end
    table.sort(self.ids)
    self.blasons = {}
    for i, id in ipairs(self.ids) do self.blasons[id] = i - 1 end   -- des couleurs différentes, toujours les mêmes
    table.sort(self.ids, function(a, b)
        if self.notes[a] ~= self.notes[b] then return self.notes[a] > self.notes[b] end
        return a < b
    end)
    if not self.monde.civs[self.id or -1] then self.id = self.ids[1] end
    local m = R.menace()
    self.menace = m and m.id
    self.messagers, self.poste_messager = R.messagers()
    self.im = math.min(self.im, math.max(1, #self.messagers))
    self:calculer_responsable()
    self:calculer_villes()
    self:calculer_affaires()
    self:calculer_peuple()
    self:calculer_missions()
    if onglet == COMMERCE then self:calculer_marchands() elseif onglet == ROUTES then self:calculer_routes() elseif onglet == ATTAQUER then self:calculer_cibles() end
end

function Royaume:calculer_responsable()
    local s = SERVICE[onglet]
    if s == 'commerce' and self.voir_pret then s = 'prets' end
    self.service = s and PL.SERVICES[s] or nil
    if not s then return end
    self.responsable = Po.de(s)
    local k = self.responsable and self.responsable.rang or 0
    self.ouvre = { maintenant = k > 0 and PL.OUVRE[s][k] or nil, ensuite = PL.OUVRE[s][k + 1], seuil = texte(T('niveau ', 'level ')) .. (PL.SEUILS[k + 1] or '') }
end
function Royaume:calculer_peuple()
    local c = self.monde.civs[self.id or -1]
    self.actes, self.liens, self.histoire, self.race, self.apercu = {}, {}, {}, '', {}
    if not c then self.acte = nil return end
    local r = c.race and df.creature_raw.find(c.race)
    self.race = r and vues.maj(dfhack.utf2df(self:traduire(dfhack.df2utf(r.name[1])))) or ''
    local garde = false   -- on garde l'action choisie d'un peuple à l'autre
    for _, a in ipairs(vues.ACTES) do
        if a.si[c.etat] then self.actes[#self.actes + 1] = a; garde = garde or a.id == self.acte end
    end
    if not garde then self.acte = self.actes[1] and self.actes[1].id end
    local function lien(s, couleur) self.liens[#self.liens + 1] = { s, couleur } end
    local function groupe(l, titre, couleur)
        local q = {}
        for id in pairs(l) do if self.monde.civs[id] then q[#q + 1] = nom(self.monde.civs[id].nom, 19) end end
        table.sort(q)
        if #q > 0 then lien(texte(titre) .. q[1] .. (#q > 1 and ' +' .. #q - 1 or ''), couleur) end
    end
    groupe(c.ennemis, T('En guerre avec ', 'At war with '), 'rouge')
    groupe(c.allies, T('Allié de ', 'Allied with '), 'vert')
    if c.guerres_passees > 0 then lien(texte(T('Guerres passées entre vous : ', 'Past wars between you: ')) .. c.guerres_passees, 'gris') end
    local rep = R.reponse(self.id)
    if rep and vues.NOM_ACTE[rep.sujet] then
        lien(texte(rep.oui and T('Dernier émissaire : accepté', 'Last envoy: accepted') or T('Dernier émissaire : sans accord', 'Last envoy: no agreement')), rep.oui and 'vert' or 'rouge')
    end
    for _, h in ipairs(R.historique(self.id)) do
        local m = vues.MOTIFS[h.motif]
        if m then
            local avec = h.avec and self.monde.civs[h.avec] and nom(self.monde.civs[h.avec].nom, 24) or '?'
            self.histoire[#self.histoire + 1] = { de = h.de, texte = (texte(m):gsub('%%s', function() return avec end)) }
        end
    end
    self:calculer_apercu()
end
function Royaume:calculer_apercu()
    local c, acte = self.monde.civs[self.id or -1], onglet == ATTAQUER and 'guerre' or self.acte
    self.apercu = c and acte and not (onglet == ATTAQUER and c.etat == 'guerre') and R.apercu(acte, self.id) or {}
end

function Royaume:calculer_villes()
    self.prises = {}
    for id, v in pairs(V.acces.villes()) do
        self.prises[#self.prises + 1] = { id = id, nom = v.nom, distance = v.distance, habitants = v.habitants, dirigeant = v.dirigeant, loyaute = V.loyaute(id), gronde = V.gronde(id), revoltee = V.revoltee(id) }
    end
    table.sort(self.prises, function(a, b) return a.id < b.id end)
    local v = self.prises[self:rang(self.prises, self.ville, 'id') or 1]
    self.ville, self.fiche_ville = v and v.id, v
    if not v then return end
    v.reserves, v.choix, v.garnison = VL.resume(V.acces.reserves(v.id) or {}), V.choix(v.id), V.garnison(v.id)
    v.effets, v.apres = V.prevision(v.id)
    local r = V.en_route(v.id)
    if r then
        local n, reste = 0, math.max(0, r.arrive - (V.acces.date()))
        for _, x in ipairs(r.charge) do n = n + x.objets end
        v.route = { objets = n, reste = reste, part = math.max(0.02, math.min(1, 1 - reste / math.max(1, r.trajet or VL.trajet(v.distance)))) }
    end
    v.conseil = v.revoltee and { T('Pour la calmer : aucun convoi, ou la paix.', 'To calm it: no convoy, or peace.'), 'orange' }
        or v.apres < VL.GRONDE and { v.gronde and T('Révolte possible à la saison prochaine !', 'Revolt possible next season!') or T('La ville va gronder.', 'The town will grow restless.'), 'rouge' }
        or v.apres >= VL.FIDELE and { T('Ville fidèle : convois plus gros.', 'Loyal town: larger convoys.'), 'vert' } or nil
end

local function francais() return reqscript('tradfr/socle/reglages').langue() == 'fr' end
function Royaume:traduire(anglais)   -- UTF-8 -> UTF-8
    if not francais() then return anglais end
    local ok, fr = pcall(function() return reqscript('tradfr/traduction/moteur').traduire(anglais) end)
    return ok and type(fr) == 'string' and dfhack.df2utf(fr) or anglais
end
function Royaume:sorte(cle, v)   -- nom de cette sorte précise, dans la langue choisie
    local m = dfhack.matinfo.decode(v[3], v[4])
    if not m then return '' end
    local d, objet = v[2] >= 0 and dfhack.items.getSubtypeDef(v[1], v[2])
    if d then objet = d.name elseif cle == 'crafts' then objet = df.item_type[v[1]]:lower() end
    return vues.maj(dfhack.utf2df(reqscript('tradfr/modules/contenu/commerce-noms').nom({
        cle = cle, matiere = dfhack.df2utf(m:toString()), creature = m.creature and dfhack.df2utf(m.creature.name[0]), objet = objet and dfhack.df2utf(objet),
    }, francais(), function(s) return self:traduire(s) end)))
end

function Royaume:calculer_affaires()
    self.affaires, self.a_repondre = {}, 0
    local jour = C.acces.date()
    self.aide_contrat = texte(T('Tenu : relation ', 'Fulfilled: relation ')) .. signe(CL.TENU) .. texte(T('. Accepté puis manqué : ', '. Accepted then missed: ')) .. signe(CL.MANQUE) .. '.'
    local function lot(l) return l.objets * RL.BIENS[l.cle].pile .. ' ' .. texte(C.NOMS[l.cle]) end
    for _, c in ipairs(C.contrats()) do
        local n, ids = C.au_depot(c)
        if not c.accepte then self.a_repondre = self.a_repondre + 1 end
        self.affaires[#self.affaires + 1] = { contrat = c, nom = C.acces.nom(c.civ), demande = C.NOMS[c.cle], paie = lot(c.paie), depot = n, pret = ids ~= nil, reste = c.avant - jour }
    end
    for _, c in ipairs(C.commandes()) do
        local reste = math.max(0, c.arrive - jour)
        self.affaires[#self.affaires + 1] = { civ = c.civ, nom = C.acces.nom(c.civ), lot = lot(c.lot), reste = reste, part = math.max(0.02, math.min(1, 1 - reste / math.max(1, c.trajet or 14))) }
    end
end
function Royaume:calculer_marchands()
    self.marchands = C.acces.voisins()
    for _, v in ipairs(self.marchands) do local x = Rt.de(v.ville); v.jours, v.risque = x and x.jours or VL.trajet(v.distance), x and x.risque or 0 end
    self.im_marchand = self:rang(self.marchands, self.marchand, 'civ') or 1
    local v = self.marchands[self.im_marchand]
    self.marchand, self.offres = v and v.civ, v and C.offres(v) or {}
    for _, o in ipairs(self.offres) do o.sorte, o.pile = self:sorte(o.cle, o.variete), RL.BIENS[o.cle].pile end
    self.offre = self.offres[self:rang(self.offres, self.bien, 'cle') or 1]
    self.bien = self.offre and self.offre.cle
    self.non_commande = Po.pourquoi('commerce', 1)
    self:calculer_pret(v)
    self:calculer_prix()
end
function Royaume:calculer_pret(v)
    local c, a = P.en_cours(), { nom = v and v.nom or '?', sommes = {} }
    if c then c.nom, c.duree = C.acces.nom(c.civ), P.DUREE; a.en_cours = c
    else
        a.refus = P.refus(v)
        for _, s in ipairs(a.refus and {} or P.proposees()) do
            a.sommes[#a.sommes + 1] = { somme = s, an = P.a_rendre(s, 336) }
            if s == self.somme then a.choisie = s end
        end
        a.choisie = a.choisie or a.sommes[1] and a.sommes[1].somme
    end
    self.pret = a
end
function Royaume:calculer_routes()
    self.trajets, self.pierres, self.mur = {}, Rt.acces.pierres(), Rt.muraille()
    self.non_mur = Rt.empeche()
    local vus = {}
    local function ajouter(id, civ, a_nous)
        local x = not vus[id] and Rt.de(id)
        vus[id] = true
        if not x then return end
        x.non = x.etat == 'aucune' and Rt.empeche(x.distance) or nil
        x.civ, x.a_nous, x.avance = civ, a_nous, x.reste and math.max(0.02, 1 - x.reste / x.chantier) or 0
        self.trajets[#self.trajets + 1] = x
    end
    for _, v in ipairs(self.prises) do ajouter(v.id, nil, true) end
    for _, v in ipairs(C.acces.voisins()) do ajouter(v.ville, v.civ, false) end
    self.trajet = self.trajets[self:rang(self.trajets, self.id_trajet, 'id') or 1]
end
function Royaume:calculer_missions()
    self.missions, self.nb_offres = Mi.liste(), 0
    for _, m in ipairs(self.missions) do if m.etat == 'offre' then self.nb_offres = self.nb_offres + 1 end end
    self.mission = self.missions[self:rang(self.missions, self.id_mission, 'id') or 1]
    self.libre, self.non_libre = Mi.libre(), Mi.pourquoi_pas_libre()
    self.contre = reqscript('tradfr/modules/contenu/missions-logique').CONTRE
    local m = self.mission
    if m and m.etat == 'offre' and not Mi.permise(m) then m.non = Mi.acces.pourquoi(reqscript('tradfr/modules/contenu/missions-logique').rang(m)) end
    if self.mission and self.mission.bete then self.mission.nom_bete = vues.maj(dfhack.utf2df(self:traduire(self.mission.bete))) end
end
function Royaume:calculer_prix()
    local o, c = self.offre, self.pret and self.pret.en_cours
    self.don = nil
    if self.voir_pret and c then self:calculer_don(c.du); return end
    if not o then return end
    self.n = math.max(1, math.min(o.max, self.n))
    self.prix = o.prix * self.n
    self:calculer_don(self.prix)
end
function Royaume:calculer_don(prix)
    local total, ids, somme = C.payer_avec(prix)
    self.total = total
    if not ids then return end
    local cles = {}
    for _, x in ipairs(C.acces.depot()) do cles[x.id] = x.piece and 'piece' or x.cle end
    local plus = #ids > 1 and ' +' .. #ids - 1 or ''
    self.don = { ids = ids, somme = somme, icone = cles[ids[1]] or 'crafts', texte = vitrine.couper(C.acces.decrire(ids[1]), 25 - #plus) .. plus }
end
function Royaume:calculer_cibles()
    self.cibles = self.monde.civs[self.id or -1] and V.cibles(self.id) or {}
    local v = self.cibles[self:rang(self.cibles, self.cible, 'id') or 1]
    self.cible, self.fiche_cible = v and v.id, v
    if v then v.reserves = VL.resume(V.acces.reserves(v.id) or {}) end
end

-- ---------- actions ----------
function Royaume:montrer(i)
    onglet = i or onglet
    self:dire()
    self:calculer()
end
function Royaume:choisir_peuple(id)
    self.id = id
    self:dire()
    self:calculer_peuple()
    if onglet == ATTAQUER then self:calculer_cibles() end
end
function Royaume:peuple_suivant(pas)
    local i = (self:rang(self.ids, self.id) or 1) + pas
    self.etat.cibles, self.cible = 0, nil
    self:choisir_peuple(self.ids[(i - 1) % #self.ids + 1])
end
function Royaume:choisir_acte(a) self.acte = a; self:calculer_apercu() end
function Royaume:autre_messager() self.im = self.im % #self.messagers + 1 end
function Royaume:envoyer()
    local m = self.messagers[self.im]
    if not m or self.occupe or not self.acte then return end
    self.occupe = true
    R.envoyer(self.acte, self.id, m.id, function(_, message) self.occupe = false; self:calculer(); self:dire(message) end)
end
function Royaume:choisir_ville(id) self.ville, self.etat.garnison = id, 0; self:calculer_villes() end
function Royaume:nommer(id) V.nommer(self.ville, id); self:calculer_villes() end
function Royaume:regler_convoi(id) V.choisir(self.ville, id); self:calculer_villes() end
function Royaume:choisir_marchand(i) self.marchand, self.n = self.marchands[i].civ, 1; self:dire(); self:calculer_marchands() end
function Royaume:choisir_offre(o)
    if self.offre ~= o then self.n = 1 end
    self.offre, self.bien = o, o.cle
    self:calculer_prix()
end
function Royaume:quantite(d) self.n = self.n + d; self:calculer_prix() end
function Royaume:commander()
    if not self.offre or not self.marchand then return end
    local ok, m = C.commander(self.marchand, self.offre.cle, self.n)
    self:calculer()
    self:dire(m, ok and 'vert' or 'rouge')
end
function Royaume:repondre(c, oui)
    local ok, m = true
    if not oui then C.refuser(c); m = T('Contrat refusé.', 'Contract declined.')
    elseif c.accepte then ok, m = C.livrer(c)
    else ok, m = C.accepter(c) end
    self:calculer()
    self:dire(m, ok and 'vert' or 'rouge')
end
function Royaume:montrer_pret(oui) self.voir_pret = oui; self:dire(); self:calculer_responsable(); self:calculer_prix() end
function Royaume:choisir_pret(s) self.somme = s; self.pret.choisie = s end
function Royaume:fait(ok, m) self:calculer(); self:dire(m, ok and 'vert' or 'rouge') end
function Royaume:emprunter() self:fait(P.emprunter(self.marchands[self.im_marchand], self.pret.choisie)) end
function Royaume:rendre_pret() self:fait(P.rembourser()) end
function Royaume:choisir_route(id) self.id_trajet, self.etat.dangers = id, 0; self:dire(); self:calculer_routes() end
function Royaume:construire() self:fait(Rt.construire(self.trajet.id)) end
function Royaume:murer(danger) self:fait(Rt.murer(self.trajet.id, danger)) end
function Royaume:choisir_mission(id) self.id_mission = id; self:dire(); self:calculer_missions() end
function Royaume:accepter_mission() self:fait(Mi.accepter(self.mission.id)) end
function Royaume:refuser_mission() self:fait(Mi.refuser(self.mission.id)) end
function Royaume:compagnie() self:fait(Mi.changer_libre(not self.libre)) end
function Royaume:partir()
    if self.occupe or not self.mission then return end
    self.occupe = true
    R.attaquer(self.mission.cible, function(ok, message)
        self.occupe = false
        if ok then
            dfhack.gui.showAnnouncement(texte(message), COLOR_YELLOW, true)
            self:fermer()
        else self:dire(message, 'rouge') end
    end, (self.mission.sorte == 'camp' or self.mission.sorte == 'taniere') and 'raser' or 'piller')
end
function Royaume:choisir_cible(id) self.cible = id; self:calculer_cibles() end
function Royaume:attaquer()
    if self.occupe or not self.cible then return end
    self.occupe = true
    R.attaquer(self.cible, function(ok, message)
        self.occupe = false
        if ok then
            dfhack.gui.showAnnouncement(texte(message), COLOR_YELLOW, true)
            self:fermer()   -- la page de mission du jeu est dessous
        else self:dire(message, 'rouge') end
    end)
end

-- ---------- affichage ----------
function Royaume:dessiner(p)
    vues.onglets(self, p, onglet)
    vues.responsable(self, p)
    VUES[onglet](self, p)
    if p.aide then p:centre(2, 44, p.w - 4, p.aide, 'gris')
    elseif self.message then p:centre(2, 44, p.w - 4, self.message.texte, self.message.couleur) end
end

RoyaumeEcran = defclass(RoyaumeEcran, gui.ZScreen)
RoyaumeEcran.ATTRS{ focus_path = 'tradfr/royaume' }
function RoyaumeEcran:init() self:addviews{ Royaume{ view_id = 'royaume' } } end
function RoyaumeEcran:onDismiss() view = nil end

function ouvrir()
    if not R.acces.pret() then qerror('Aucun fort en cours.') end
    if not view then onglet = 1 end
    view = view and view:raise() or RoyaumeEcran{}:show()
end

if not dfhack_flags.module then ouvrir() end
