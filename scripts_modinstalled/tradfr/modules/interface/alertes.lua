--@module = true
-- TradFr — Alertes : alertes du fort refaites façon Earthen UI (idée du joueur, novembre 2026).
-- Quatre boutons à gauche : Combat (clignote quand un combat commence), Prioritaires (types choisis),
-- Normales, Silencieuses (types rendus muets, regroupés et lisibles). Chaque fenêtre a, en haut à droite,
-- les boutons « Prioritaire » et « Silencieux » pour le type choisi. Le journal de combat liste les
-- combattants avec un bouton « Suivre » (la caméra suit l'unité).
-- Le jeu crée toujours ses alertes ; on les reprend dans nos listes et on vide sa colonne.
-- Commande : tradfr-alertes [ouvrir combat|prio|normal|muet] [etat]
local overlay = require('plugins.overlay')
local gui = require('gui')
local json = require('json')

local CLE = 'pgm-alertes'
local AT = df.announcement_alert_type
local FICHIER = dfhack.getDFPath() .. '/dfhack-config/pgm-alertes.json'
local MAX_PAR_TYPE = 150

local RG = reqscript('tradfr/socle/reglages')
local N = reqscript('tradfr/modules/contenu/nouvelles')   -- nos nouvelles du monde (page « Monde »)
local hote = reqscript('tradfr/socle/hote')
local function anglais() return RG.langue() ~= 'fr' end
local function T(fr, en) return dfhack.utf2df(anglais() and en or fr) end

local NOMS = {   -- types d'alertes du jeu (announcement_alert_type)
    GENERAL = { 'Général', 'General' }, ERA_CHANGE = { 'Ère', 'Era' }, UNDERGROUND = { 'Sous-sol', 'Underground' },
    MIGRANT = { 'Migrants', 'Migrants' }, MONSTER = { 'Monstres', 'Monsters' }, AMBUSH = { 'Embuscades', 'Ambushes' },
    TRADE = { 'Commerce', 'Trade' }, NOBLE = { 'Nobles', 'Nobles' }, ANIMAL = { 'Animaux', 'Animals' },
    BIRTH = { 'Naissances', 'Births' }, MOOD = { 'Humeurs étranges', 'Strange moods' }, LABOR_CHANGE = { 'Travaux', 'Labors' },
    MILITARY = { 'Armée', 'Military' }, MARRIAGE = { 'Mariages', 'Marriages' }, BERSERK = { 'Folie furieuse', 'Berserk' },
    MARTIAL_TRANCE = { 'Transe martiale', 'Martial trance' }, LOSE_EMOTION = { 'Émotions', 'Emotions' },
    STRESS = { 'Stress', 'Stress' }, ART_DEFACEMENT = { 'Art dégradé', 'Art defacement' }, MASTERPIECE = { "Chefs-d'œuvre", 'Masterpieces' },
    JOB_FAILED = { 'Tâches annulées', 'Cancelled jobs' }, DEATH = { 'Morts', 'Deaths' }, GHOST = { 'Fantômes', 'Ghosts' },
    UNDEAD_ATTACK = { 'Morts-vivants', 'Undead' }, WEATHER = { 'Météo', 'Weather' }, VERMIN = { 'Vermine', 'Vermin' },
    CURIOUS_GUZZLER = { 'Buveurs curieux', 'Curious guzzlers' }, RESEARCH_BREAKTHROUGH = { 'Découvertes', 'Research' },
    GUEST_ARRIVAL = { 'Visiteurs', 'Guests' }, HOLDINGS = { 'Terres', 'Holdings' }, RUMOR = { 'Rumeurs', 'Rumors' },
    AGREEMENT = { 'Accords', 'Agreements' }, CRIME = { 'Crimes', 'Crimes' }, DEITY_CURSE = { 'Malédictions', 'Curses' },
    COMBAT = { 'Combat', 'Combat' }, SPARRING = { 'Entraînement', 'Sparring' }, HUNTING = { 'Chasse', 'Hunting' },
}
local function nom_type(t)
    local n = NOMS[AT[t] or ''] or { tostring(AT[t]), tostring(AT[t]) }
    return T(n[1], n[2])
end

-- ---------- réglages du joueur (tous les forts) ----------
local reglages
local function charger()
    if reglages then return reglages end
    reglages = { prio = {}, muet = { JOB_FAILED = true }, origine = {} }
    local ok, r = pcall(json.decode_file, FICHIER)
    if ok and type(r) == 'table' then
        reglages.prio = r.prio or {}; reglages.muet = r.muet or {}; reglages.origine = r.origine or {}; reglages.sons = r.sons or {}
    end
    return reglages
end
local function sauver() pcall(json.encode_file, charger(), FICHIER) end

-- sons : un type prioritaire sonne avec PGM_ALERTE_PRIO (cloche ; à défaut un son d'alerte déjà chargé),
-- un type silencieux ne sonne plus. On note d'où venait chaque annonce pour la remettre ensuite.
local SON_PRIO = { 'PGM_ALERTE_PRIO', 'MAJOR_ALERT', 'SIEGE' }
local function appliquer_sons(r)
    local sons = df.global.world.raws.sound.sound
    local par_token, prio = {}, nil
    for _, snd in ipairs(sons) do par_token[snd.token] = snd end
    for _, t in ipairs(SON_PRIO) do if par_token[t] then prio = par_token[t]; break end end
    r.sons = r.sons or {}
    local function retirer(at)
        local d = {}
        for _, snd in ipairs(sons) do
            for i = #snd.announcement - 1, 0, -1 do
                if snd.announcement[i] == at then snd.announcement:erase(i); table.insert(d, snd.token) end
            end
        end
        return d
    end
    for at = 0, df.announcement_type._last_item do
        local attr = df.announcement_type.attrs[at]
        local nom_alerte = attr and AT[attr.alert_type]
        local nom = df.announcement_type[at]
        if nom_alerte and nom and attr.alert_type ~= AT.COMBAT then
            local voulu = r.muet[nom_alerte] and 'muet' or (r.prio[nom_alerte] and prio and 'prio') or nil
            local note = r.sons[nom]
            if voulu then
                local avant = retirer(at)
                if not note then
                    local orig = {}
                    for _, tk in ipairs(avant) do if tk ~= (prio and prio.token) then table.insert(orig, tk) end end
                    r.sons[nom] = { origine = orig }
                end
                if voulu == 'prio' then prio.announcement:insert('#', at) end
            elseif note then
                retirer(at)
                for _, tk in ipairs(note.origine or {}) do
                    if par_token[tk] then par_token[tk].announcement:insert('#', at) end
                end
                r.sons[nom] = nil
            end
        end
    end
end

-- un type muet ne met plus le jeu en pause et ne recentre plus la vue (on garde l'état d'origine)
local function appliquer_muet()
    local r = charger()
    local flags = df.global.d_init.announcements.flags
    for at = 0, df.announcement_type._last_item do
        local attr = df.announcement_type.attrs[at]
        local nom_alerte = attr and AT[attr.alert_type]
        local nom = df.announcement_type[at]
        if nom_alerte and nom then
            local f = flags[at]
            if r.muet[nom_alerte] then
                if not r.origine[nom] then r.origine[nom] = { f.PAUSE and 1 or 0, f.RECENTER and 1 or 0 } end
                f.PAUSE = false; f.RECENTER = false
            elseif r.origine[nom] then
                f.PAUSE = r.origine[nom][1] == 1; f.RECENTER = r.origine[nom][2] == 1
                r.origine[nom] = nil
            end
        end
    end
    pcall(appliquer_sons, r)
    sauver()
end

-- Types du jeu qui parlent du monde : rangés d'office dans la page « Monde ».
MONDE = { RUMOR = true, HOLDINGS = true, AGREEMENT = true }
local function categorie(t)
    local nom = AT[t]
    if t == AT.COMBAT then return 'combat' end
    local r = charger()
    if r.muet[nom] then return 'muet' end
    if r.prio[nom] then return 'prio' end
    if MONDE[nom] then return 'monde' end
    return 'normal'
end

-- ---------- nos listes (pour le fort chargé) ----------
-- recu[type] = { ids = {id de rapport, plus récent à la fin}, unites = {unit_id = true}, nonlu = n }
recu = recu or {}
dernier_combat = dernier_combat or -1
local function tick_abs() return df.global.cur_year * 403200 + df.global.cur_year_tick end

local function cle_evenement(id)
    local r = df.report.find(id)
    while r and r.flags.continuation do
        local precedent = df.report.find(r.id - 1)
        if not precedent or precedent.year ~= r.year or precedent.time ~= r.time or precedent.type ~= r.type then break end
        r = precedent
    end
    return r and r.id or id
end
local function nb_evenements(ids)
    local n, vu = 0, {}
    for _, id in ipairs(ids) do local k = cle_evenement(id); if not vu[k] then vu[k] = true; n = n + 1 end end
    return n
end

local function ajouter(t, a)
    local g = recu[t]
    if not g then g = { ids = {}, unites = {}, nonlu = 0 }; recu[t] = g end
    local vus, evenements = {}, {}
    for _, id in ipairs(g.ids) do
        vus[id], evenements[cle_evenement(id)] = true, true
    end
    for _, id in ipairs(a.announcement_id) do
        if not vus[id] then
            table.insert(g.ids, id)
            vus[id] = true
            local cle = cle_evenement(id)
            if not evenements[cle] then g.nonlu = g.nonlu + 1; evenements[cle] = true end
        end
    end
    for _, u in ipairs(a.report_unid) do g.unites[u] = true end
    while #g.ids > MAX_PAR_TYPE do table.remove(g.ids, 1) end
    if t == AT.COMBAT then dernier_combat = tick_abs(); son_combat = true end
end

-- Defer collection while the player is using the native alert or dialogue.
local function dialogue_natif()
    local mi = df.global.game.main_interface
    return mi.announcement_alert.open or mi.diplomacy.open or #df.global.world.status.popups > 0
end

local function absorber()
    if dialogue_natif() then return end
    local mi = df.global.game.main_interface
    local v = df.global.world.status.announcement_alert
    for i = #v - 1, 0, -1 do
        local a = v[i]
        if a ~= mi.current_hover_alert and a ~= mi.hover_announcement_alert then
            ajouter(a.type, a)
            v:erase(i)
            a:delete()
        end
    end
end

local function compte(cat)
    local n, nonlu = 0, 0
    if cat == 'monde' then n, nonlu = N.compte(), N.non_lues() end
    for t, g in pairs(recu) do
        if categorie(t) == cat and #g.ids > 0 then n = n + nb_evenements(g.ids); nonlu = nonlu + g.nonlu end
    end
    return n, nonlu
end

-- ---------- tuiles Earthen ----------
local ART
local function dossier_art()
    if ART ~= nil then return ART end
    ART = false
    local ok, sm = pcall(require, 'script-manager')
    local chemin = ok and sm.getModSourcePath and sm.getModSourcePath('tradfr')
    local dossiers = { dfhack.getDFPath() .. '/tradfr' }
    if chemin then table.insert(dossiers, chemin .. '/art') end   -- en second : la copie gardée par un monde peut être plus vieille que nos scripts
    for _, d in ipairs(dossiers) do
        if d and dfhack.filesystem.isfile(d .. '/pgm-alertes.png') then ART = d; break end
    end
    return ART
end
local FEUILLES = {}
local function feuille(nom, n)
    if FEUILLES[nom] == nil then
        FEUILLES[nom] = false
        local d = dossier_art()
        if d then
            local ok, t = pcall(dfhack.textures.loadTileset, d .. '/' .. nom .. '.png', 8, 12, true)
            if ok and type(t) == 'table' and #t >= n then FEUILLES[nom] = t end
        end
    end
    return FEUILLES[nom] or nil
end
local CRAYONS = {}
local function pen_tex(h)
    local tp = dfhack.textures.getTexposByHandle(h)
    local p = CRAYONS[tp]
    if not p then p = dfhack.pen.parse{ tile = tp, ch = 32 }; CRAYONS[tp] = p end
    return p
end
-- bouton k de la feuille pgm-alertes (4x3 tuiles) : 0 combat, 1 combat vif, 2 prio, 3 normal, 4 muet, 5 survol
local function dessiner_bouton(dc, x, y, k)
    local f = feuille('pgm-alertes', 144)
    if not f then return false end
    for r = 0, 2 do for c = 0, 3 do
        local i = (math.floor(k / 4) * 3 + r) * 16 + (k % 4) * 4 + c + 1
        dc:seek(x + c, y + r):char(nil, pen_tex(f[i]))
    end end
    return true
end
-- texte dans la police du jeu recolorée (comme le panneau de quêtes)
local function ecrire(dc, x, y, texte, nom)
    local f = feuille('police-' .. nom, 256)
    if not f then dc:seek(x, y):string(texte, COLOR_WHITE); return end
    for i = 1, #texte do dc:seek(x + i - 1, y):char(nil, pen_tex(f[texte:byte(i) + 1])) end
end

-- ---------- fenêtres ----------
local function lignes_rapports(ids)
    local out = {}
    local bloc
    for _, id in ipairs(ids) do
        local r = df.report.find(id)
        if r then
            local txt = r.text:gsub('%[C:%d+:%d+:%d+%]', ''):gsub('%[B%]', ' '):gsub('%[R%]', ' '):gsub('  +', ' ')
            if r.repeat_count > 0 then txt = txt .. ' x' .. (r.repeat_count + 1) end
            local cle = cle_evenement(id)
            if not bloc or bloc.cle ~= cle then
                bloc = { rapport = r.id, cle = cle, lignes = {} }
                table.insert(out, bloc)
            end
            table.insert(bloc.lignes, { text = txt, pen = r.color + (r.bright and 8 or 0) })
        end
    end
    local inverses = {}
    for i = #out, 1, -1 do inverses[#inverses + 1] = out[i] end
    return inverses
end
local function nom_unite(u)
    local ok, n = pcall(dfhack.units.getReadableName, u)
    return ok and n or ('#' .. u.id)
end

local vitrine = reqscript('tradfr/socle/vitrine')
local vues = reqscript('tradfr/modules/interface/alertes-vues')
Fenetre = defclass(Fenetre, vitrine.Fenetre)
Fenetre.ATTRS{ titre = { fr = 'ALERTES', en = 'ALERTS' }, frame = { w = 110, h = 43 }, cat = 'normal', choix = DEFAULT_NIL }
function Fenetre:init() self:remplir(self.choix) end

-- Relit tout : pages, types à gauche, évènements à droite. garder : type ou sujet à choisir.
function Fenetre:remplir(garder)
    self.comptes = {}
    for i, o in ipairs(vues.PAGES) do
        if o.cat == self.cat then self.page = i end
        self.comptes[o.cat] = { compte(o.cat) }
    end
    self.gauche = {}
    local function mettre(x) self.gauche[#self.gauche + 1] = x end
    if self.cat == 'combat' then
        local vus = {}
        local function prendre(uid)
            local u = not vus[uid] and df.unit.find(uid)
            if not u then return end
            vus[uid] = true
            local mort, citoyen = dfhack.units.isDead(u), dfhack.units.isCitizen(u)
            mettre({ unite = uid, nom = nom_unite(u), couleur = mort and 'gris' or citoyen and 'creme' or 'rouge',
                detail = mort and T('mort', 'dead') or citoyen and T('de votre fort', 'of your fort') or T('étranger', 'outsider') })
        end
        local g = recu[AT.COMBAT]
        if g then for uid in pairs(g.unites) do prendre(uid) end end
        for _, u in ipairs(df.global.world.units.active) do   -- et tous ceux qui ont un journal de combat récent
            local ok, log = pcall(function() return u.reports.log.Combat end)
            if ok and log and #log > 0 and u.reports.last_year.Combat == df.global.cur_year
               and df.global.cur_year_tick - u.reports.last_year_tick.Combat < 33600 then prendre(u.id) end
        end
        if g then g.nonlu = 0 end
        self.comptes.combat[1] = #self.gauche
    else
        local function detail(n) return n .. ' ' .. (n > 1 and T('alertes', 'alerts') or T('alerte', 'alert')) end
        if self.cat == 'monde' then
            for _, theme in ipairs(N.THEMES) do
                local n = N.compte(theme)
                if n > 0 then mettre({ theme = theme, nom = T(N.NOMS[theme][1], N.NOMS[theme][2]), detail = n .. ' ' .. (n > 1 and T('nouvelles', 'news') or T('nouvelle', 'news')) }) end
            end
            N.lire_tout()
        end
        local types = {}
        for t, g in pairs(recu) do if categorie(t) == self.cat and #g.ids > 0 then table.insert(types, t) end end
        table.sort(types, function(a, b) return nb_evenements(recu[a].ids) > nb_evenements(recu[b].ids) end)
        for _, t in ipairs(types) do
            mettre({ type = t, nom = nom_type(t), detail = detail(nb_evenements(recu[t].ids)) })
            recu[t].nonlu = 0
        end
    end
    self.comptes[self.cat][2] = 0
    local rang = #self.gauche > 0 and 1 or nil
    for i, g in ipairs(self.gauche) do if garder and (g.type == garder or g.theme == garder or g.unite == garder) then rang = i end end
    self:choisir(rang)
end

local MOIS = { fr = { 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre', 'janvier', 'février' },
    en = { 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December', 'January', 'February' } }
function quand(n)   -- « 12 mai, an 150 » : les mois affichés près du bouton pause
    local mois, jour = math.floor(n.jour / 28) % 12 + 1, n.jour % 28 + 1
    return T(('%d %s, an %d'):format(jour, MOIS.fr[mois], n.annee), ('%s %d, year %d'):format(MOIS.en[mois], jour, n.annee))
end

function Fenetre:choisir(i)
    self.choisi, self.etat.droite = i, 0
    local g = self.gauche[i or 0]
    self.evenements, self.type, self.sujet = {}, g and g.type, g and g.nom or ''
    if not g then self.lignes = {}; return self:choisir_evenement() end
    if g.unite then
        local u, ids = df.unit.find(g.unite), {}
        if u then for _, id in ipairs(u.reports.log.Combat) do table.insert(ids, id) end end
        self.evenements = lignes_rapports(ids)
    elseif g.theme then
        for rang, n in ipairs(N.liste(g.theme)) do
            self.evenements[rang] = { rang = rang, lignes = { { text = quand(n), pen = COLOR_GREY }, { text = dfhack.utf2df(n.texte), pen = n.couleur } } }
        end
    else self.evenements = lignes_rapports(recu[g.type].ids) end
    self.lignes = vues.mettre_en_lignes(self.evenements, self.frame.w - 46)
    self:choisir_evenement(#self.evenements > 0 and 1 or nil)
end
local function rapport(e) return e and e.rapport and df.report.find(e.rapport) or nil end
function Fenetre:choisir_evenement(k)
    self.evenement = k
    local r = rapport(self.evenements[k or 0])
    self.localisable = r ~= nil and r.pos.x >= 0
end
function Fenetre:etat_type(quoi) return self.type ~= nil and charger()[quoi][AT[self.type]] == true end
function Fenetre:changer_page(cat)
    self.cat, self.message = cat, nil
    self.etat.gauche = 0
    self:remplir()
end

function Fenetre:localiser()
    local r = rapport(self.evenements[self.evenement or 0])
    if r and r.pos.x >= 0 then
        dfhack.gui.revealInDwarfmodeMap(xyz2pos(r.pos.x, r.pos.y, r.pos.z), true, true)
        self:fermer()
    end
end

function Fenetre:suivre()
    local g = self.gauche[self.choisi or 0]
    local u = g and g.unite and df.unit.find(g.unite)
    if not u then return end
    dfhack.gui.revealInDwarfmodeMap(xyz2pos(dfhack.units.getPosition(u)), true, true)
    df.global.plotinfo.follow_item = -1
    df.global.plotinfo.follow_unit = u.id
    self:fermer()
end

-- effacer : une alerte (celle choisie à droite), un type entier, ou toute la page
function Fenetre:effacer(quoi)
    local g, e = self.gauche[self.choisi or 0], self.evenements[self.evenement or 0]
    if quoi == 'tout' then
        for t in pairs(recu) do if categorie(t) == self.cat then recu[t] = nil end end
        if self.cat == 'combat' then recu[AT.COMBAT] = nil; dernier_combat = -1 end
        if self.cat == 'monde' then N.effacer() end
    elseif not g then return
    elseif g.theme then
        if quoi == 'type' then N.effacer(g.theme) elseif e then N.effacer(g.theme, e.rang) end
    elseif quoi == 'type' then
        recu[g.type or AT.COMBAT] = nil
        if self.cat == 'combat' then dernier_combat = -1 end
    else
        local r, t = rapport(e), g.type or AT.COMBAT
        if r and recu[t] then
            local cle, garde = cle_evenement(r.id), {}
            for _, id in ipairs(recu[t].ids) do if cle_evenement(id) ~= cle then garde[#garde + 1] = id end end
            recu[t].ids = garde
            if #garde == 0 then recu[t] = nil end
        end
    end
    self:remplir(g and (g.type or g.theme or g.unite))
    self.message = T('Effacé.', 'Cleared.')
end

function Fenetre:basculer(quoi)
    local t = self.type
    if not t then return end
    local r, nom = charger(), AT[t]
    local autre = quoi == 'muet' and 'prio' or 'muet'
    r[quoi][nom] = not r[quoi][nom] or nil
    if r[quoi][nom] then r[autre][nom] = nil end
    appliquer_muet()
    -- le type change de page : on le suit, avec un message clair
    self.cat = categorie(t)
    self.etat.gauche = 0
    self:remplir(t)
    local etat = self.cat == 'prio' and T('prioritaire', 'priority') or self.cat == 'muet' and T('silencieux', 'silent') or T('normal', 'normal')
    self.message = nom_type(t) .. T(' : type ', ' is now ') .. etat .. '.'
end
function Fenetre:dessiner(p) vues.alertes(self, p) end

EcranAlertes = defclass(EcranAlertes, gui.ZScreen)
EcranAlertes.ATTRS{ focus_path = 'pgm-alertes', cat = 'normal', choisir = DEFAULT_NIL }
function EcranAlertes:init() self:addviews{ Fenetre{ view_id = 'alertes', cat = self.cat, choix = self.choisir } } end
function EcranAlertes:onDismiss() vue = nil end

function ouvrir(cat, choisir)
    if vue then vue:dismiss() end
    vue = EcranAlertes{ cat = cat, choisir = choisir }:show()
end

-- ---------- colonne de boutons ----------
local ORDRE = { 'combat', 'prio', 'normal', 'monde', 'muet' }
local BOUTON = { combat = 0, prio = 2, normal = 3, muet = 4, monde = 10 }
local SURVOL = { diplo = 7, petitions = 9, monde = 11 }
local REPLI = { combat = { 'X', COLOR_LIGHTRED }, prio = { '!', COLOR_YELLOW }, normal = { '\7', COLOR_BROWN }, muet = { 'z', COLOR_GREY }, monde = { 'M', COLOR_LIGHTBLUE } }

ColonneAlertes = defclass(ColonneAlertes, overlay.OverlayWidget)
ColonneAlertes.ATTRS{
    desc = 'PGM : alertes Earthen (combat, prioritaires, normales, silencieuses).',
    default_pos = { x = 1, y = 6 },   -- même coin que le panneau de quêtes : la colonne se place juste dessous
    default_enabled = true,
    viewscreens = 'dwarfmode',
    frame = { w = 4, h = 28 },
    overlay_onupdate_max_freq_seconds = 0,
}
-- Boutons natifs Diplomatie et Pétitions : le jeu les peint dans la couche d'écran ordinaire, en haut
-- de la colonne de gauche (cadre = textures « texpos_diplomacy* » / « texpos_petitions* » en couche
-- basse, texte en caractères), donc sous le panneau de quêtes. Après le rendu du jeu, on relève leur
-- position puis on efface ces cases (la carte réapparaît) ; PGM affiche les siens en tête de colonne
-- et, au clic, clique le bouton natif à l'endroit relevé. Les cases déjà peintes par DFHack
-- (texpos haut ≠ 0) sont gardées. « siege » = bouton d'alerte natif résiduel, déjà repris par PGM.
local FAMILLES = { diplo = '^texpos_diplomacy', petitions = '^texpos_petitions', siege = '^texpos_siege' }
local REPLI_XY = { diplo = { 9, 4 } }   -- mesuré au banc (1920 et 1280) si le bouton est entièrement caché
local RECTS = {}
local function diplo_en_attente()
    local ok, n = pcall(function() return #df.global.plotinfo.dipscript_popups end)
    return ok and n > 0 and not df.global.game.main_interface.diplomacy.open
end
local function petitions_en_attente()
    local ok, n = pcall(function() return #df.global.plotinfo.petitions end)
    return ok and n > 0 and not df.global.game.main_interface.petitions.open
end
local function cliquer_natif(fam)
    local view = dfhack.gui.getDFViewscreen(true)
    if not df.viewscreen_dwarfmodest:is_instance(view) then return end
    local r = RECTS[fam]
    local x, y
    if r then x, y = math.floor((r[1] + r[3]) / 2), math.floor((r[2] + r[4]) / 2)
    elseif REPLI_XY[fam] then x, y = REPLI_XY[fam][1], REPLI_XY[fam][2]
    else dfhack.printerr('pgm-alertes : bouton natif ' .. fam .. ' introuvable'); return end
    local g, e = df.global.gps, df.global.enabler
    local sv = { g.mouse_x, g.mouse_y, g.precise_mouse_x, g.precise_mouse_y }
    g.precise_mouse_x = x * g.tile_pixel_x + math.floor(g.tile_pixel_x / 2)
    g.precise_mouse_y = y * g.tile_pixel_y + math.floor(g.tile_pixel_y / 2)
    g.mouse_x, g.mouse_y = x, y
    e.mouse_lbut, e.mouse_lbut_down = 1, 1
    local ok, err = pcall(function()
        gui.simulateInput(view, { _MOUSE_L = true, _MOUSE_L_DOWN = true })
        view:logic()
    end)
    e.mouse_lbut, e.mouse_lbut_down = 0, 0
    g.mouse_x, g.mouse_y, g.precise_mouse_x, g.precise_mouse_y = sv[1], sv[2], sv[3], sv[4]
    if not ok then dfhack.printerr('pgm-alertes ' .. fam .. ' : ' .. tostring(err)) end
end
local CADRE
local function textures_cadre()
    if CADRE then return CADRE end
    CADRE = {}
    local function tout(o, d, fam)
        if d > 3 then return end
        pcall(function()
            for _, v in pairs(o) do
                if type(v) == 'number' then if v > 0 then CADRE[v] = fam end
                elseif type(v) == 'userdata' then tout(v, d + 1, fam) end
            end
        end)
    end
    pcall(function()
        for nom, v in pairs(df.global.gps.graphical_interface) do
            if type(nom) == 'string' and type(v) == 'userdata' then
                for fam, motif in pairs(FAMILLES) do if nom:find(motif) then tout(v, 0, fam) end end
            end
        end
    end)
    return CADRE
end
local function effacer_bouton_natif()
    local cadre = textures_cadre()
    RECTS = {}
    if not next(cadre) then return end
    local g = df.global.gps
    local h = g.dimy
    for x = 0, math.min(24, g.dimx - 1) do
        for y = 1, math.min(20, h - 1) do
            local i = x * h + y
            local fam = g.screentexpos[i] == 0 and cadre[g.screentexpos_lower[i]]
            if fam then
                local r = RECTS[fam]
                if r then r[1] = math.min(r[1], x); r[2] = math.min(r[2], y); r[3] = math.max(r[3], x); r[4] = math.max(r[4], y)
                else RECTS[fam] = { x, y, x, y } end
                local o = i * 8
                g.screen[o] = 0; g.screen[o + 1] = 255; g.screen[o + 2] = 255; g.screen[o + 3] = 255
                g.screen[o + 4] = 0; g.screen[o + 5] = 0; g.screen[o + 6] = 0; g.screen[o + 7] = 0
                g.screentexpos_lower[i] = 0; g.screentexpos_anchored[i] = 0; g.screentexpos_flag[i] = 0
            end
        end
    end
end
function ColonneAlertes:presents()
    local out = {}
    if diplo_en_attente() then table.insert(out, { cat = 'diplo', n = 1, nonlu = 0 }) end
    if petitions_en_attente() then table.insert(out, { cat = 'petitions', n = 1, nonlu = 0 }) end
    for _, cat in ipairs(ORDRE) do
        local n, nonlu = compte(cat)
        if cat == 'combat' and n == 0 and dernier_combat >= 0 then n = 1 end
        if n > 0 then table.insert(out, { cat = cat, n = n, nonlu = nonlu }) end
    end
    return out
end
function ColonneAlertes:overlay_onupdate()
    if not dfhack.isMapLoaded() then return end
    absorber()
end
-- décalage vertical : sous le bas du panneau de quêtes (réduit ou déroulé), s'il est là
-- la colonne suit le panneau de quêtes : toujours collée juste dessous, même s'il est déplacé, réduit ou déroulé
function ColonneAlertes:decalage() return 0 end
function ColonneAlertes:suivre_quetes()
    local ok, l, t = pcall(function()
        local w = hote.instance('quetes')
        if not (w and w.frame_rect) then return end
        return w.frame_rect.x1, w.frame_rect.y2 + 2   -- une ligne vide sous les quêtes
    end)
    if not (ok and l) or not self.frame_rect then return end
    if self.frame_rect.x1 ~= l or self.frame_rect.y1 ~= t then
        self.frame = { l = l, t = t, w = 4, h = 28 }
        self:updateLayout(self.frame_parent_rect)
    end
end
local function masque_colonne()
    local mi = df.global.game.main_interface
    return dialogue_natif() or mi.stocks.open or mi.trade.open
end

function ColonneAlertes:render(dc)
    pcall(effacer_bouton_natif)
    if masque_colonne() then return end
    ColonneAlertes.super.render(self, dc)
end

function ColonneAlertes:onRenderFrame(dc, rect)
    self:suivre_quetes()
    ColonneAlertes.super.onRenderFrame(self, dc, rect)
end
function ColonneAlertes:onRenderBody(dc)
    local sx, sy = self:getMousePos()
    local y0 = self:decalage()
    for i, b in ipairs(self:presents()) do
        local y = y0 + (i - 1) * 4
        local k = b.cat == 'diplo' and 6 or b.cat == 'petitions' and 8 or BOUTON[b.cat]
        if b.cat == 'combat' and b.nonlu > 0 and tick_abs() - dernier_combat < 2400 then
            if math.floor(dfhack.getTickCount() / 400) % 2 == 0 then k = 1 end
        end
        if sy and sy >= y and sy < y + 3 and sx < 4 and b.cat ~= 'combat' then k = SURVOL[b.cat] or 5 end
        if not dessiner_bouton(dc, 0, y, k) then
            local r = REPLI[b.cat] or (b.cat == 'petitions' and { 'P', COLOR_LIGHTGREEN }) or { 'D', COLOR_LIGHTCYAN }
            dc:seek(0, y + 1):string('[' .. r[1] .. ']', r[2])
        end
        if b.nonlu > 0 then   -- pastille : nombre de non lues, en bas à droite
            local s = b.nonlu > 9 and '+' or tostring(b.nonlu)
            ecrire(dc, 3, y + 2, s, b.cat == 'combat' and 'bouton' or 'bandeau_titre')
        end
    end
end
function ColonneAlertes:onInput(keys)
    if not keys._MOUSE_L or masque_colonne() then return end
    local _, my = self:getMousePos()
    if not my then return end
    local py = my - self:decalage()
    if py < 0 then return end
    local i = math.floor(py / 4) + 1
    local b = self:presents()[i]
    if b and py % 4 < 3 then
        if b.cat == 'diplo' or b.cat == 'petitions' then dfhack.timeout(1, 'frames', function() if hote.instance('alertes') then cliquer_natif(b.cat) end end) else ouvrir(b.cat) end
        return true
    end
end

hote.heberger({
    id = 'alertes', volet = 'interface', remplace = { 'pgm-alertes.colonne' },
    nom = { fr = 'Alertes du fort (Earthen)', en = 'Fort alerts (Earthen)' },
    classe = ColonneAlertes, focus = { 'dwarfmode' }, intervalle = 1,   -- comme l'overlay d'origine (chaque image)
    demarrer = function() if dfhack.isMapLoaded() then pcall(appliquer_muet) end end,
    arreter = function() if vue and vue.dismiss then pcall(function() vue:dismiss() end) end; vue = nil end,
    evenement = function(sc)
        if sc == SC_MAP_UNLOADED then recu = {}; dernier_combat = -1; N.oublier()
        elseif sc == SC_MAP_LOADED then
            pcall(appliquer_muet)
            -- Improved Water (mod du pack) : ses vagues sont coupées, Flowing Waves les dessine déjà (sinon double tracé)
            pcall(function() reqscript('improved-water').WAVES = false end)
        end
    end,
})

function commande(args)
if args[1] == 'diag' then
    local n = 0 for _ in pairs(textures_cadre()) do n = n + 1 end
    local t = {} for f, r in pairs(RECTS) do t[#t + 1] = f .. '=' .. table.concat(r, ',') end
    print('textures', n, 'boutons natifs', table.concat(t, ' '), 'diplo', diplo_en_attente(), 'petitions', petitions_en_attente())
elseif args[1] == 'diplo' or args[1] == 'petitions' then cliquer_natif(args[1])
elseif args[1] == 'ouvrir' then ouvrir(args[2] or 'normal')
elseif (args[1] == 'prio' or args[1] == 'muet') and args[2] and AT[args[2]] then
    local r = charger()
    local autre = args[1] == 'prio' and 'muet' or 'prio'
    r[args[1]][args[2]] = not r[args[1]][args[2]] or nil
    if r[args[1]][args[2]] then r[autre][args[2]] = nil end
    appliquer_muet()
    print(args[2] .. ' : ' .. (r[args[1]][args[2]] and args[1] or 'normal'))
elseif args[1] == 'sons' then
    for _, snd in ipairs(df.global.world.raws.sound.sound) do print(snd.token, #snd.announcement) end
elseif args[1] == 'etat' then
    for _, cat in ipairs(ORDRE) do print(cat, compte(cat)) end
    print('prio :', json.encode(charger().prio)); print('muet :', json.encode(charger().muet))
else
    print('tradfr-alertes ouvrir combat|prio|normal|monde|muet -> ouvre une fenêtre')
    print('tradfr-alertes etat                             -> nombre d\'alertes et réglages')
    print('tradfr-alertes prio|muet TYPE                   -> bascule un type (ex. MIGRANT)')
    print('tradfr-alertes sons                             -> sons chargés et nombre d\'annonces')
end
end
